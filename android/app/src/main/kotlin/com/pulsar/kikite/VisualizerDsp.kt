package com.pulsar.kikite

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Pure-Kotlin DSP core for Android's real-time audio visualizer.
 *
 * Designed to be **strictly output-volume invariant**:
 * - Android's [android.media.audiofx.Visualizer] taps audio *post-volume* in
 *   AudioFlinger, so `getMeasurementPeakRms()` (`mRms` / `mPeak`) shifts down
 *   by the device's media volume attenuation `V` (often `-20 .. -60 dB`).
 * - Because `V` is a pure additive offset in dB across all frequency bands,
 *   every envelope state variable (`emaRmsDb`, `floorDb`, `ceilDb`,
 *   `refCeilDb`) and every dynamic-range calculation here is **translation-
 *   invariant in dB**: adding any constant `V` cancels out identically.
 * - Silence gating uses either the normalized 8-bit waveform (`SCALING_MODE_NORMALIZED`)
 *   or the true 16-bit digital noise floor (`-90 / -86 dBFS`), never a
 *   mid-volume threshold that would flatline playback at low phone volume.
 * - Live `AudioManager.STREAM_MUSIC` volume button / slider changes shift the
 *   envelope in lockstep with the AudioFlinger gain ramp so bars do not dip or
 *   flash fake beat onsets when adjusting volume mid-song.
 */
internal class VisualizerDsp {

    companion object {
        const val BAND_COUNT = 64
        private const val RAW_BAND_COUNT = 16

        // Per-band silence gate evaluated in the *normalized* waveform dB
        // domain (0 dBFS full scale regardless of device volume).
        private const val WAVE_BAND_SILENCE_RMS_DB = -72.0
        private const val WAVE_BAND_SILENCE_PEAK_DB = -68.0

        // True 16-bit digital silence / mute floor for Visualizer Peak/RMS
        // readings (~1-2 LSB of 16-bit PCM). Never gates audible low-volume audio.
        private const val DIGITAL_SILENCE_RMS_MB = -9000
        private const val DIGITAL_SILENCE_PEAK_MB = -8600

        // Bridge brief Android AudioFlinger / deep-buffer Visualizer capture
        // dropouts (~50-250 ms) with a gentle natural decay instead of either
        // abruptly zeroing out or freezing motionless, while real silence
        // (>280 ms) and pauses still settle cleanly.
        const val DROPOUT_BRIDGE_MS = 280L

        // Maximum time we gently decay through repeated/stale identical
        // waveforms while AudioFlinger's deep-buffer thread sleeps between
        // refills before treating the stream as truly stalled/silent.
        const val STALE_BRIDGE_MS = 650L

        // Decay rates (1/sec) applied during brief silent dropouts and stale
        // deep-buffer holds so bars glide organically rather than freezing.
        private const val DROPOUT_DECAY_RATE = 4.2
        private const val STALE_DECAY_RATE = 3.6

        // Window after an AudioManager.STREAM_MUSIC step change during which
        // monotonic RMS shifts are attributed to the AudioFlinger volume ramp
        // and absorbed into the envelope immediately.
        private const val VOLUME_RAMP_WINDOW_MS = 450L

        private const val HANN_ENERGY_GAIN = 0.375 // mean(hann^2) = 3/8

        // 16 logarithmically-spaced band centers (Hz) matching Desktop's
        // libmpv multi-band filterbank in MediaKitPlayerService.
        private val BAND_CENTERS_HZ = doubleArrayOf(
            55.0, 80.0, 115.0, 165.0,
            240.0, 350.0, 510.0, 750.0,
            1100.0, 1600.0, 2350.0, 3450.0,
            5100.0, 7500.0, 11000.0, 14500.0,
        )

        // Perceptual high-frequency tilt (dB) matching Desktop's 16-band curve.
        private val BAND_TILT_DB = doubleArrayOf(
            0.0, 0.2, 0.4, 0.7,
            1.0, 1.3, 1.6, 1.9,
            2.2, 2.5, 2.8, 3.1,
            3.5, 3.8, 4.2, 4.5,
        )
    }

    private data class EnvelopeSample(
        val floorDb: Double,
        val ceilDb: Double,
        val refCeilDb: Double,
        val onset: Double,
    )

    /**
     * Translation-invariant adaptive AGC + beat-onset envelope.
     *
     * Every state variable floats freely in the signal's current dB domain
     * (song level + arbitrary constant output volume `V`) with no hardcoded
     * mid-scale clamps, so steady-state output is mathematically invariant to
     * output volume while still keeping quiet passages calmer than loud drops.
     */
    private class EnvelopeState {
        private var floorDb: Double = -40.0
        private var ceilDb: Double = -4.0
        private var refCeilDb: Double = -4.0
        private var emaRmsDb: Double = -24.0
        private var initialized: Boolean = false

        fun reset() {
            floorDb = -40.0
            ceilDb = -4.0
            refCeilDb = -4.0
            emaRmsDb = -24.0
            initialized = false
        }

        fun shiftBy(deltaDb: Double) {
            if (!initialized || deltaDb == 0.0) return
            floorDb += deltaDb
            ceilDb += deltaDb
            refCeilDb += deltaDb
            emaRmsDb += deltaDb
        }

        private fun scaleAlpha(alpha16ms: Double, dtSec: Double): Double {
            return 1.0 - (1.0 - alpha16ms).pow(dtSec / 0.016)
        }

        fun update(rmsDb: Double, peakDb: Double, dtSec: Double): EnvelopeSample {
            if (!initialized) {
                initialized = true
                emaRmsDb = rmsDb
                floorDb = rmsDb - 14.0
                ceilDb = max(peakDb, rmsDb + 6.0)
                refCeilDb = max(peakDb, rmsDb + 6.0)
            }

            // Beat onset: positive jump above recent ~150 ms RMS average.
            val deltaDb = rmsDb - emaRmsDb
            val onset = (deltaDb / 4.5).coerceIn(0.0, 1.0)
            emaRmsDb += deltaDb * scaleAlpha(if (deltaDb > 0.0) 0.28 else 0.14, dtSec)

            // Dynamic floor: drops quickly on quiet passages, drifts up slowly
            // during sustained loud sections so beats stay punchy.
            val targetFloor = rmsDb - 11.0
            floorDb += (targetFloor - floorDb) *
                scaleAlpha(if (targetFloor < floorDb) 0.25 else 0.035, dtSec)

            // Dynamic ceiling: snaps up on loud peaks, relaxes over ~2.5 s.
            val targetCeil = max(peakDb, rmsDb + 4.0)
            ceilDb += (targetCeil - ceilDb) *
                scaleAlpha(if (targetCeil > ceilDb) 0.45 else 0.025, dtSec)

            // Slow song-level reference peak (~12 s decay): keeps quiet verses
            // and breakdowns visibly calmer than loud choruses without tying
            // the visualizer to any absolute output volume.
            val targetRef = max(peakDb, rmsDb + 4.0)
            refCeilDb += (targetRef - refCeilDb) *
                scaleAlpha(if (targetRef > refCeilDb) 0.35 else 0.0014, dtSec)

            if (ceilDb - floorDb < 10.0) {
                floorDb = ceilDb - 10.0
            }

            return EnvelopeSample(
                floorDb = floorDb,
                ceilDb = ceilDb,
                refCeilDb = refCeilDb,
                onset = onset,
            )
        }
    }

    private val envelope = EnvelopeState()

    // Reusable scratch buffers for zero-allocation 1024-pt Hann-windowed FFT.
    private var fftSizeCached: Int = 0
    private var hannWindow = DoubleArray(0)
    private var fftRe = DoubleArray(0)
    private var fftIm = DoubleArray(0)
    private var binPowers = DoubleArray(0)

    private var silentSinceMs: Long = 0L
    private var staleSinceMs: Long = 0L
    private var lastValidGainOffsetDb: Double = 0.0
    private var lastValidBands: List<Double>? = null

    private var lastStreamVolumeIndex: Int = -1
    private var volumeChangeDirection: Int = 0
    private var volumeChangeUntilMs: Long = 0L
    private var lastFrameLevelDb: Double = 0.0
    private var hasLastFrameLevel: Boolean = false

    fun reset() {
        envelope.reset()
        silentSinceMs = 0L
        staleSinceMs = 0L
        lastValidGainOffsetDb = 0.0
        lastValidBands = null
        volumeChangeDirection = 0
        volumeChangeUntilMs = 0L
        hasLastFrameLevel = false
    }

    fun seedStreamVolume(volumeIndex: Int) {
        if (volumeIndex >= 0) {
            lastStreamVolumeIndex = volumeIndex
        }
    }

    private fun ensureFftBuffers(n: Int) {
        if (fftSizeCached == n) return
        fftSizeCached = n
        hannWindow = DoubleArray(n) { i ->
            0.5 * (1.0 - cos(2.0 * PI * i / (n - 1)))
        }
        fftRe = DoubleArray(n)
        fftIm = DoubleArray(n)
        binPowers = DoubleArray(n / 2)
    }

    /**
     * In-place iterative Cooley-Tukey Radix-2 FFT on [re] / [im] of power-of-2
     * length [n]. Runs in ~0.05 ms for `n = 1024` with zero heap allocations.
     */
    private fun fftInPlace(re: DoubleArray, im: DoubleArray, n: Int) {
        var j = 0
        for (i in 1 until n) {
            var bit = n shr 1
            while ((j and bit) != 0) {
                j = j xor bit
                bit = bit shr 1
            }
            j = j xor bit
            if (i < j) {
                val tr = re[i]; re[i] = re[j]; re[j] = tr
                val ti = im[i]; im[i] = im[j]; im[j] = ti
            }
        }
        var len = 2
        while (len <= n) {
            val halfLen = len shr 1
            val ang = -2.0 * PI / len
            val wLenRe = cos(ang)
            val wLenIm = sin(ang)
            var i = 0
            while (i < n) {
                var wRe = 1.0
                var wIm = 0.0
                for (k in 0 until halfLen) {
                    val uRe = re[i + k]
                    val uIm = im[i + k]
                    val vRe = re[i + k + halfLen] * wRe - im[i + k + halfLen] * wIm
                    val vIm = re[i + k + halfLen] * wIm + im[i + k + halfLen] * wRe
                    re[i + k] = uRe + vRe
                    im[i + k] = uIm + vIm
                    re[i + k + halfLen] = uRe - vRe
                    im[i + k + halfLen] = uIm - vIm
                    val nextWRe = wRe * wLenRe - wIm * wLenIm
                    wIm = wRe * wLenIm + wIm * wLenRe
                    wRe = nextWRe
                }
                i += len
            }
            len = len shl 1
        }
    }

    private fun decayBands(bands: List<Double>, dtSec: Double, rate: Double): List<Double> {
        val factor = exp(-rate * dtSec.coerceIn(0.004, 0.12))
        val out = ArrayList<Double>(bands.size)
        for (i in bands.indices) {
            val v = bands[i] * factor
            out.add(if (v < 0.004) 0.0 else v)
        }
        return out
    }

    /**
     * Handles a poll tick where Android's `EffectVisualizer` returned the exact
     * same waveform bytes as the previous tick (e.g. while AudioFlinger's
     * deep-buffer mixer sleeps between refills and `deltaMs >= mLatency`).
     *
     * Instead of re-running FFT + AGC on identical bytes (which freezes bars
     * motionless and collapses beat onsets), smoothly glides the active bars
     * down until fresh audio arrives, or settles to silence past
     * [STALE_BRIDGE_MS].
     */
    fun processStaleFrame(dtSec: Double, nowMs: Long): List<Double> {
        val prev = lastValidBands
        if (prev != null) {
            if (staleSinceMs == 0L) {
                staleSinceMs = nowMs
            }
            if (nowMs - staleSinceMs < STALE_BRIDGE_MS) {
                val decayed = decayBands(prev, dtSec, STALE_DECAY_RATE)
                lastValidBands = decayed
                return decayed
            }
            lastValidBands = null
        }
        staleSinceMs = 0L
        silentSinceMs = 0L
        envelope.reset()
        hasLastFrameLevel = false
        return List(BAND_COUNT) { 0.0 }
    }

    private fun handleSilentFrame(dtSec: Double, nowMs: Long): List<Double> {
        staleSinceMs = 0L
        val prev = lastValidBands
        if (prev != null) {
            if (silentSinceMs == 0L) {
                silentSinceMs = nowMs
            }
            if (nowMs - silentSinceMs < DROPOUT_BRIDGE_MS) {
                val decayed = decayBands(prev, dtSec, DROPOUT_DECAY_RATE)
                lastValidBands = decayed
                return decayed
            }
            lastValidBands = null
        }
        // Reset the envelope on sustained silence so resumption at any output
        // volume initializes immediately at the live signal level.
        envelope.reset()
        hasLastFrameLevel = false
        return List(BAND_COUNT) { 0.0 }
    }

    fun processFrame(
        waveform: ByteArray,
        samplingRateMilliHz: Int,
        dtSec: Double,
        nowMs: Long,
        measurementRmsMb: Int?,
        measurementPeakMb: Int?,
        streamVolumeIndex: Int?,
    ): List<Double> {
        if (streamVolumeIndex != null && streamVolumeIndex >= 0) {
            if (lastStreamVolumeIndex >= 0 && streamVolumeIndex != lastStreamVolumeIndex) {
                if (streamVolumeIndex > 0) {
                    volumeChangeDirection =
                        if (streamVolumeIndex > lastStreamVolumeIndex) 1 else -1
                    volumeChangeUntilMs = nowMs + VOLUME_RAMP_WINDOW_MS
                }
            }
            lastStreamVolumeIndex = streamVolumeIndex
        }

        val sampleRateHz = if (samplingRateMilliHz > 100_000) {
            samplingRateMilliHz / 1000.0
        } else if (samplingRateMilliHz > 0) {
            samplingRateMilliHz.toDouble()
        } else {
            44100.0
        }
        val nyquist = sampleRateHz * 0.5
        val n = Integer.highestOneBit(waveform.size.coerceAtMost(1024))
        if (n < 64 || nyquist <= 0.0) {
            return handleSilentFrame(dtSec, nowMs)
        }
        ensureFftBuffers(n)

        // Compute DC mean and normalized waveform RMS / peak in [-1.0, 1.0].
        var rawSum = 0.0
        for (i in 0 until n) {
            rawSum += (waveform[i].toInt() and 0xFF).toDouble()
        }
        val dcMean = rawSum / n

        var waveSqSum = 0.0
        var wavePeak = 0.0
        for (i in 0 until n) {
            val s = ((waveform[i].toInt() and 0xFF) - dcMean) / 128.0
            waveSqSum += s * s
            val a = abs(s)
            if (a > wavePeak) wavePeak = a
            fftRe[i] = s * hannWindow[i]
            fftIm[i] = 0.0
        }

        val waveRms = sqrt(waveSqSum / n)
        // Gate 1-LSB idle chatter when the normalized waveform itself is flat,
        // bridging brief deep-buffer HAL dropouts before settling to zero.
        if (waveRms < 0.004 && wavePeak < 0.012) {
            return handleSilentFrame(dtSec, nowMs)
        }

        val waveRmsDb = 20.0 * log10(max(waveRms, 1e-6))

        // Recover true pre-normalization relative dynamics via Peak/RMS
        // measurement when supported. Because downstream AGC is strictly
        // translation-invariant, any constant output volume offset in mRms
        // cancels out completely.
        var gainOffsetDb = 0.0
        var frameLevelDb = waveRmsDb
        var measurementReportedSilence = false
        if (measurementRmsMb != null && measurementPeakMb != null) {
            val hasValidReading =
                (measurementRmsMb in -9599..-1) || (measurementPeakMb in -9599..-1)
            if (measurementRmsMb <= DIGITAL_SILENCE_RMS_MB &&
                measurementPeakMb <= DIGITAL_SILENCE_PEAK_MB
            ) {
                measurementReportedSilence = true
            } else if (hasValidReading) {
                val trueRmsDb = (measurementRmsMb / 100.0).coerceIn(-96.0, 0.0)
                frameLevelDb = trueRmsDb
                gainOffsetDb = (trueRmsDb - waveRmsDb).coerceIn(-84.0, 6.0)
                lastValidGainOffsetDb = gainOffsetDb
            }
        }

        if (measurementReportedSilence) {
            // Some Android HALs momentarily report -9600 mB on deep-buffer
            // tracks even while waveform audio is active. Bridge brief glitches
            // with the last valid gain offset, and only gate to silence once
            // sustained past DROPOUT_BRIDGE_MS.
            if (lastValidBands != null) {
                if (silentSinceMs == 0L) {
                    silentSinceMs = nowMs
                }
                if (nowMs - silentSinceMs < DROPOUT_BRIDGE_MS) {
                    gainOffsetDb = lastValidGainOffsetDb
                    frameLevelDb = waveRmsDb + gainOffsetDb
                } else {
                    return handleSilentFrame(dtSec, nowMs)
                }
            } else {
                return handleSilentFrame(dtSec, nowMs)
            }
        } else {
            silentSinceMs = 0L
        }
        staleSinceMs = 0L

        // If the user just changed Android's media volume, shift the envelope
        // directly with the observed monotonic AudioFlinger gain ramp so bars
        // neither dip on volume-down nor flash a fake beat on volume-up.
        var suppressOnset = false
        if (!measurementReportedSilence &&
            nowMs <= volumeChangeUntilMs &&
            hasLastFrameLevel
        ) {
            val stepDb = frameLevelDb - lastFrameLevelDb
            val matchesDirection =
                (volumeChangeDirection < 0 && stepDb <= -0.5) ||
                    (volumeChangeDirection > 0 && stepDb >= 0.5)
            if (matchesDirection) {
                envelope.shiftBy(stepDb)
                suppressOnset = true
            }
        }
        if (!measurementReportedSilence) {
            lastFrameLevelDb = frameLevelDb
            hasLastFrameLevel = true
        }

        fftInPlace(fftRe, fftIm, n)

        val binCount = n / 2
        val binHz = nyquist / binCount
        // One-sided Parseval power scale for a Hann-windowed N-point real FFT:
        // sum_{k=1..N/2-1} P_k == mean(x^2) == RMS^2.
        val powerScale = 2.0 / (n.toDouble() * n.toDouble() * HANN_ENERGY_GAIN)
        binPowers[0] = 0.0
        for (k in 1 until binCount) {
            val re = fftRe[k]
            val im = fftIm[k]
            binPowers[k] = (re * re + im * im) * powerScale
        }

        val rawBandDb = arrayOfNulls<Double>(RAW_BAND_COUNT)
        val rawBandCrest = DoubleArray(RAW_BAND_COUNT)
        var maxBandDb = -200.0
        var sumBandDb = 0.0
        var activeBands = 0
        val maxBinDouble = (binCount - 1).toDouble()

        for (b in 0 until RAW_BAND_COUNT) {
            val fCenter = min(BAND_CENTERS_HZ[b], nyquist * 0.96)
            val fLo = if (b == 0) {
                fCenter * 0.68
            } else {
                sqrt(BAND_CENTERS_HZ[b - 1] * BAND_CENTERS_HZ[b])
            }
            val fHi = if (b == RAW_BAND_COUNT - 1) {
                min(nyquist * 0.98, fCenter * 1.32)
            } else {
                sqrt(BAND_CENTERS_HZ[b] * BAND_CENTERS_HZ[b + 1])
            }

            val binCenter = (fCenter / binHz).coerceIn(1.0, maxBinDouble)
            val binLo = (fLo / binHz).coerceIn(1.0, binCenter)
            val binHi = (fHi / binHz).coerceIn(binCenter, maxBinDouble)

            // Guarantee >= 1.0 bin half-width so low-frequency bands smoothly
            // interpolate across neighboring bins without integer staircases.
            val leftSpan = max(binCenter - binLo, 1.0)
            val rightSpan = max(binHi - binCenter, 1.0)
            val kLo = floor(binCenter - leftSpan).toInt().coerceIn(1, binCount - 1)
            val kHi = ceil(binCenter + rightSpan).toInt().coerceIn(kLo, binCount - 1)

            var weightedPowerSum = 0.0
            var weightSum = 0.0
            var maxBinPower = 0.0
            for (k in kLo..kHi) {
                val dist = k.toDouble() - binCenter
                val w = if (dist < 0.0) {
                    1.0 + dist / leftSpan
                } else {
                    1.0 - dist / rightSpan
                }
                if (w <= 0.0) continue
                val p = binPowers[k]
                weightedPowerSum += w * p
                weightSum += w
                val wp = w * p
                if (wp > maxBinPower) maxBinPower = wp
            }

            if (weightSum <= 0.0) continue
            // Parseval band-integrated RMS energy:
            // (mean power per bin) * (true band width in bins).
            // Matches Desktop's constant-Q bandpass filterbank across all octaves.
            val bandWidthBins = max(0.5, binHi - binLo)
            val bandPower = (weightedPowerSum / weightSum) * bandWidthBins
            val bandPeakPower = max(bandPower, maxBinPower * 1.5)
            if (bandPower <= 1e-12 && bandPeakPower <= 1e-12) continue

            // Gate empty/noise bands in the normalized waveform domain before
            // applying gainOffsetDb so low phone volume never deletes real bands.
            val waveBandRmsDb = 10.0 * log10(max(bandPower, 1e-12))
            val waveBandPeakDb = 10.0 * log10(max(bandPeakPower, 1e-12))
            if (waveBandRmsDb <= WAVE_BAND_SILENCE_RMS_DB &&
                waveBandPeakDb <= WAVE_BAND_SILENCE_PEAK_DB
            ) {
                continue
            }

            val rmsDb = waveBandRmsDb + gainOffsetDb
            val peakDb = waveBandPeakDb + gainOffsetDb
            val blendedDb = rmsDb * 0.78 + peakDb * 0.22 + BAND_TILT_DB[b]
            rawBandDb[b] = blendedDb
            rawBandCrest[b] = ((peakDb - rmsDb - 3.0) / 14.0).coerceIn(0.0, 1.0)
            if (blendedDb > maxBandDb) maxBandDb = blendedDb
            sumBandDb += blendedDb
            activeBands++
        }

        if (activeBands == 0) {
            return handleSilentFrame(dtSec, nowMs)
        }

        val avgBandDb = sumBandDb / activeBands
        val sample = envelope.update(avgBandDb, maxBandDb, dtSec)

        // Purely relative ceiling/floor mapping: every quantity shifts by the
        // same constant output-volume offset V, which cancels out identically.
        val softMinCeil = sample.refCeilDb - 8.0
        val ceilDb = max(softMinCeil, max(sample.ceilDb, maxBandDb + 0.5))
        val relativeLoudness =
            ((maxBandDb - (sample.refCeilDb - 28.0)) / 28.0).coerceIn(0.0, 1.0)
        val span = (24.0 + (1.0 - relativeLoudness) * 8.0).coerceIn(18.0, 32.0)
        val floorDb = ceilDb - span

        val rawLevels = DoubleArray(RAW_BAND_COUNT)
        val onset = if (suppressOnset) 0.0 else sample.onset
        for (b in 0 until RAW_BAND_COUNT) {
            val db = rawBandDb[b] ?: continue
            val norm = ((db - floorDb) / span).coerceIn(0.0, 1.0)
            val curved = norm.pow(1.35)
            val transientBoost =
                rawBandCrest[b] * 0.08 + onset * (if (b <= 3) 0.09 else 0.03)
            rawLevels[b] = (curved + transientBoost * norm).coerceIn(0.0, 1.0)
        }

        // Smooth Catmull-Rom spline interpolation from 16 bands -> 64 outputs.
        val bands = ArrayList<Double>(BAND_COUNT)
        for (i in 0 until BAND_COUNT) {
            val norm = i.toDouble() / (BAND_COUNT - 1)
            val pos = norm * (RAW_BAND_COUNT - 1)
            val idx = pos.toInt().coerceIn(0, RAW_BAND_COUNT - 1)
            val t = pos - idx
            val p0 = rawLevels[(idx - 1).coerceIn(0, RAW_BAND_COUNT - 1)]
            val p1 = rawLevels[idx]
            val p2 = rawLevels[(idx + 1).coerceIn(0, RAW_BAND_COUNT - 1)]
            val p3 = rawLevels[(idx + 2).coerceIn(0, RAW_BAND_COUNT - 1)]
            val t2 = t * t
            val t3 = t2 * t
            val interp = 0.5 * (
                (2.0 * p1) +
                    (-p0 + p2) * t +
                    (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
                    (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
                )
            bands.add(interp.coerceIn(0.0, 1.0))
        }
        if (!measurementReportedSilence) {
            lastValidBands = bands
        }
        return bands
    }

    /**
     * Direct full-precision linear float PCM (`[-1.0, 1.0]`) FFT path driven by
     * ExoPlayer's [VisualizerAudioSink].
     *
     * Because samples are tapped pre-volume directly from ExoPlayer's decoded
     * PCM stream:
     * - Strictly output-volume invariant by construction (no `AudioFlinger` gain
     *   scaling, no 8-bit quantization noise, no `STREAM_MUSIC` ramp hacks)
     * - Zero `EffectVisualizer` / deep-buffer stalls or dropouts
     * - Exact same 1024-pt Hann-windowed Radix-2 FFT + 16-band Parseval
     *   filterbank + adaptive AGC + Catmull-Rom 64-band spline as Desktop/iOS
     */
    fun processPcmFrame(
        samples: FloatArray,
        sampleRateHz: Int,
        dtSec: Double,
        nowMs: Long,
        sampleCount: Int = samples.size,
    ): List<Double> {
        val nyquist = sampleRateHz * 0.5
        val n = Integer.highestOneBit(sampleCount.coerceAtMost(samples.size).coerceAtMost(1024))
        if (n < 64 || nyquist <= 0.0) {
            return handleSilentFrame(dtSec, nowMs)
        }
        ensureFftBuffers(n)

        var meanSum = 0.0
        for (i in 0 until n) {
            meanSum += samples[i].toDouble()
        }
        val dcMean = meanSum / n

        var waveSqSum = 0.0
        var wavePeak = 0.0
        for (i in 0 until n) {
            val s = samples[i].toDouble() - dcMean
            waveSqSum += s * s
            val a = abs(s)
            if (a > wavePeak) wavePeak = a
            fftRe[i] = s * hannWindow[i]
            fftIm[i] = 0.0
        }

        val waveRms = sqrt(waveSqSum / n)
        // True digital silence gate (~-80 dBFS RMS / -70 dBFS peak).
        if (waveRms < 1e-4 && wavePeak < 3e-4) {
            return handleSilentFrame(dtSec, nowMs)
        }

        silentSinceMs = 0L
        staleSinceMs = 0L

        fftInPlace(fftRe, fftIm, n)

        val binCount = n / 2
        val binHz = nyquist / binCount
        val powerScale = 2.0 / (n.toDouble() * n.toDouble() * HANN_ENERGY_GAIN)
        binPowers[0] = 0.0
        for (k in 1 until binCount) {
            val re = fftRe[k]
            val im = fftIm[k]
            binPowers[k] = (re * re + im * im) * powerScale
        }

        val rawBandDb = arrayOfNulls<Double>(RAW_BAND_COUNT)
        val rawBandCrest = DoubleArray(RAW_BAND_COUNT)
        var maxBandDb = -200.0
        var sumBandDb = 0.0
        var activeBands = 0
        val maxBinDouble = (binCount - 1).toDouble()

        for (b in 0 until RAW_BAND_COUNT) {
            val fCenter = min(BAND_CENTERS_HZ[b], nyquist * 0.96)
            val fLo = if (b == 0) {
                fCenter * 0.68
            } else {
                sqrt(BAND_CENTERS_HZ[b - 1] * BAND_CENTERS_HZ[b])
            }
            val fHi = if (b == RAW_BAND_COUNT - 1) {
                min(nyquist * 0.98, fCenter * 1.32)
            } else {
                sqrt(BAND_CENTERS_HZ[b] * BAND_CENTERS_HZ[b + 1])
            }

            val binCenter = (fCenter / binHz).coerceIn(1.0, maxBinDouble)
            val binLo = (fLo / binHz).coerceIn(1.0, binCenter)
            val binHi = (fHi / binHz).coerceIn(binCenter, maxBinDouble)

            val leftSpan = max(binCenter - binLo, 1.0)
            val rightSpan = max(binHi - binCenter, 1.0)
            val kLo = floor(binCenter - leftSpan).toInt().coerceIn(1, binCount - 1)
            val kHi = ceil(binCenter + rightSpan).toInt().coerceIn(kLo, binCount - 1)

            var weightedPowerSum = 0.0
            var weightSum = 0.0
            var maxBinPower = 0.0
            for (k in kLo..kHi) {
                val dist = k.toDouble() - binCenter
                val w = if (dist < 0.0) {
                    1.0 + dist / leftSpan
                } else {
                    1.0 - dist / rightSpan
                }
                if (w <= 0.0) continue
                val p = binPowers[k]
                weightedPowerSum += w * p
                weightSum += w
                val wp = w * p
                if (wp > maxBinPower) maxBinPower = wp
            }

            if (weightSum <= 0.0) continue
            val bandWidthBins = max(0.5, binHi - binLo)
            val bandPower = (weightedPowerSum / weightSum) * bandWidthBins
            val bandPeakPower = max(bandPower, maxBinPower * 1.5)
            if (bandPower <= 1e-12 && bandPeakPower <= 1e-12) continue

            val rmsDb = 10.0 * log10(max(bandPower, 1e-12))
            val peakDb = 10.0 * log10(max(bandPeakPower, 1e-12))
            if (rmsDb <= WAVE_BAND_SILENCE_RMS_DB && peakDb <= WAVE_BAND_SILENCE_PEAK_DB) {
                continue
            }

            val blendedDb = rmsDb * 0.78 + peakDb * 0.22 + BAND_TILT_DB[b]
            rawBandDb[b] = blendedDb
            rawBandCrest[b] = ((peakDb - rmsDb - 3.0) / 14.0).coerceIn(0.0, 1.0)
            if (blendedDb > maxBandDb) maxBandDb = blendedDb
            sumBandDb += blendedDb
            activeBands++
        }

        if (activeBands == 0) {
            return handleSilentFrame(dtSec, nowMs)
        }

        val avgBandDb = sumBandDb / activeBands
        val sample = envelope.update(avgBandDb, maxBandDb, dtSec)

        val softMinCeil = sample.refCeilDb - 8.0
        val ceilDb = max(softMinCeil, max(sample.ceilDb, maxBandDb + 0.5))
        val relativeLoudness =
            ((maxBandDb - (sample.refCeilDb - 28.0)) / 28.0).coerceIn(0.0, 1.0)
        val span = (24.0 + (1.0 - relativeLoudness) * 8.0).coerceIn(18.0, 32.0)
        val floorDb = ceilDb - span

        val rawLevels = DoubleArray(RAW_BAND_COUNT)
        val onset = sample.onset
        for (b in 0 until RAW_BAND_COUNT) {
            val db = rawBandDb[b] ?: continue
            val norm = ((db - floorDb) / span).coerceIn(0.0, 1.0)
            val curved = norm.pow(1.35)
            val transientBoost =
                rawBandCrest[b] * 0.08 + onset * (if (b <= 3) 0.09 else 0.03)
            rawLevels[b] = (curved + transientBoost * norm).coerceIn(0.0, 1.0)
        }

        val bands = ArrayList<Double>(BAND_COUNT)
        for (i in 0 until BAND_COUNT) {
            val norm = i.toDouble() / (BAND_COUNT - 1)
            val pos = norm * (RAW_BAND_COUNT - 1)
            val idx = pos.toInt().coerceIn(0, RAW_BAND_COUNT - 1)
            val t = pos - idx
            val p0 = rawLevels[(idx - 1).coerceIn(0, RAW_BAND_COUNT - 1)]
            val p1 = rawLevels[idx]
            val p2 = rawLevels[(idx + 1).coerceIn(0, RAW_BAND_COUNT - 1)]
            val p3 = rawLevels[(idx + 2).coerceIn(0, RAW_BAND_COUNT - 1)]
            val t2 = t * t
            val t3 = t2 * t
            val interp = 0.5 * (
                (2.0 * p1) +
                    (-p0 + p2) * t +
                    (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
                    (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
                )
            bands.add(interp.coerceIn(0.0, 1.0))
        }
        lastValidBands = bands
        return bands
    }
}
