package com.pulsar.kikite

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.media.audiofx.Visualizer
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.PI

/**
 * Native Android real-time FFT audio visualizer backed by [Visualizer].
 *
 * Exposes:
 * - `MethodChannel("kikite/visualizer_ctrl")` with `start(sessionId)` / `stop()` /
 *   `hasPermission()` / `requestPermission()`
 * - `EventChannel("kikite/visualizer")` streaming 64 log-spaced bands (`0.0..1.0`)
 *
 * Android's [Visualizer] API requires [Manifest.permission.RECORD_AUDIO] at runtime
 * on API 23+. When not yet granted, `start()` requests the permission once and
 * returns `"needs_permission"` so playback is never interrupted and the visualizer
 * automatically attaches the moment the user grants permission.
 */
class VisualizerPlugin(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler {

    companion object {
        private const val TAG = "KikiteVisualizer"
        private const val CTRL_CHANNEL = "kikite/visualizer_ctrl"
        private const val EVENT_CHANNEL = "kikite/visualizer"
        private const val BAND_COUNT = 64
        private const val RAW_BAND_COUNT = 16
        private const val SILENCE_RMS_GATE_DB = -72.0
        private const val SILENCE_PEAK_GATE_DB = -68.0
        private const val FRAME_SILENCE_RMS_DB = -58.0
        private const val FRAME_SILENCE_PEAK_DB = -54.0
        private const val MIN_EMIT_INTERVAL_MS = 16L
        // Bridge brief Android AudioFlinger / deep-buffer Visualizer capture
        // dropouts (~50-250 ms) so bars do not momentarily settle to zero
        // mid-song while real silence (>280 ms) and pauses still settle cleanly.
        private const val DROPOUT_BRIDGE_MS = 280L
        private const val HANN_ENERGY_GAIN = 0.375 // mean(hann^2) = 3/8
        const val REQ_RECORD_AUDIO = 4104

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
        val onset: Double,
    )

    /**
     * Frame-rate-independent adaptive AGC + beat-onset envelope matching
     * Desktop's `VisualizerEnvelopeState` (~2.5 s rolling ceiling/floor).
     */
    private class EnvelopeState {
        private var floorDb: Double = -40.0
        private var ceilDb: Double = -4.0
        private var emaRmsDb: Double = -24.0
        private var initialized: Boolean = false

        fun reset() {
            floorDb = -40.0
            ceilDb = -4.0
            emaRmsDb = -24.0
            initialized = false
        }

        private fun scaleAlpha(alpha16ms: Double, dtSec: Double): Double {
            return 1.0 - (1.0 - alpha16ms).pow(dtSec / 0.016)
        }

        fun decayTowardsSilence(dtSec: Double) {
            val aSlow = scaleAlpha(0.08, dtSec)
            val aFast = scaleAlpha(0.15, dtSec)
            floorDb += (-45.0 - floorDb) * aSlow
            ceilDb += (-12.0 - ceilDb) * aSlow
            emaRmsDb += (-55.0 - emaRmsDb) * aFast
        }

        fun update(rmsDb: Double, peakDb: Double, dtSec: Double): EnvelopeSample {
            if (!initialized) {
                initialized = true
                emaRmsDb = rmsDb
                floorDb = max(-55.0, rmsDb - 14.0)
                ceilDb = min(0.0, max(peakDb, rmsDb + 6.0))
            }

            // Beat onset: positive jump above recent ~150 ms RMS average.
            val deltaDb = rmsDb - emaRmsDb
            val onset = (deltaDb / 4.5).coerceIn(0.0, 1.0)
            emaRmsDb += deltaDb * scaleAlpha(if (deltaDb > 0.0) 0.28 else 0.14, dtSec)

            // Dynamic floor: drops quickly on quiet passages, drifts up slowly
            // during sustained loud sections so beats stay punchy.
            val targetFloor = max(-55.0, rmsDb - 11.0)
            floorDb += (targetFloor - floorDb) *
                scaleAlpha(if (targetFloor < floorDb) 0.25 else 0.035, dtSec)

            // Dynamic ceiling: snaps up on loud peaks, relaxes slowly (~2.5 s).
            val targetCeil = min(0.0, max(peakDb, rmsDb + 4.0))
            ceilDb += (targetCeil - ceilDb) *
                scaleAlpha(if (targetCeil > ceilDb) 0.45 else 0.025, dtSec)

            if (ceilDb - floorDb < 10.0) {
                floorDb = max(-58.0, ceilDb - 10.0)
            }

            return EnvelopeSample(floorDb = floorDb, ceilDb = ceilDb, onset = onset)
        }
    }

    private val methodChannel = MethodChannel(messenger, CTRL_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val envelope = EnvelopeState()
    private val measurementBuf = Visualizer.MeasurementPeakRms()
    private var measurementSupported: Boolean = false

    // Reusable scratch buffers for zero-allocation 1024-pt Hann-windowed FFT.
    private var fftSizeCached: Int = 0
    private var hannWindow = DoubleArray(0)
    private var fftRe = DoubleArray(0)
    private var fftIm = DoubleArray(0)
    private var binPowers = DoubleArray(0)

    @Volatile
    private var eventSink: EventChannel.EventSink? = null
    @Volatile
    private var resetEnvelopePending: Boolean = false
    private var visualizer: Visualizer? = null
    private var activeSessionId: Int = -1
    private var pendingSessionId: Int = -1
    private var permissionRequestedOnce: Boolean = false
    private var pendingPermissionResult: MethodChannel.Result? = null
    @Volatile
    private var lastEmitMs: Long = 0L
    private var silentSinceMs: Long = 0L
    private var lastValidGainOffsetDb: Double = 0.0
    private var lastValidBands: List<Double>? = null

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    private fun hasAudioPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            activity,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQ_RECORD_AUDIO) return
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        val pending = pendingPermissionResult
        pendingPermissionResult = null
        pending?.success(granted)

        if (granted) {
            if (pendingSessionId > 0) {
                val sid = pendingSessionId
                pendingSessionId = -1
                startVisualizer(sid)
            } else {
                pendingSessionId = -1
            }
        } else {
            pendingSessionId = -1
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasPermission" -> result.success(hasAudioPermission())
            "requestPermission" -> {
                if (hasAudioPermission()) {
                    result.success(true)
                    return
                }
                pendingPermissionResult?.success(false)
                pendingPermissionResult = result
                permissionRequestedOnce = true
                try {
                    ActivityCompat.requestPermissions(
                        activity,
                        arrayOf(Manifest.permission.RECORD_AUDIO),
                        REQ_RECORD_AUDIO,
                    )
                } catch (e: Throwable) {
                    Log.w(TAG, "Failed to request RECORD_AUDIO permission: ${e.message}")
                    pendingPermissionResult = null
                    result.success(false)
                }
            }
            "start" -> {
                val sessionId = call.argument<Int>("sessionId") ?: 0
                if (sessionId <= 0) {
                    Log.w(TAG, "Ignoring visualizer start for invalid audio sessionId=$sessionId")
                    result.success("invalid_session")
                    return
                }
                if (!hasAudioPermission()) {
                    pendingSessionId = sessionId
                    if (!permissionRequestedOnce) {
                        permissionRequestedOnce = true
                        try {
                            ActivityCompat.requestPermissions(
                                activity,
                                arrayOf(Manifest.permission.RECORD_AUDIO),
                                REQ_RECORD_AUDIO,
                            )
                        } catch (e: Throwable) {
                            Log.w(TAG, "Failed to request RECORD_AUDIO permission: ${e.message}")
                        }
                    }
                    result.success("needs_permission")
                    return
                }
                pendingSessionId = -1
                result.success(startVisualizer(sessionId))
            }
            "pause" -> {
                pauseVisualizer()
                result.success(null)
            }
            "stop" -> {
                pendingSessionId = -1
                stopVisualizer()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    private fun attachVisualizerForSession(sessionId: Int): Visualizer {
        val v = Visualizer(sessionId)
        try {
            v.enabled = false
            val range = Visualizer.getCaptureSizeRange()
            val minSize = if (range.isNotEmpty()) range[0] else 128
            val maxSize = if (range.size >= 2) range[1] else 1024
            val captureSize = maxSize.coerceAtMost(1024).coerceAtLeast(minSize)
            v.captureSize = captureSize
            // Explicitly use SCALING_MODE_NORMALIZED so 8-bit PCM waveform keeps
            // full quantization SNR even at low phone volume, paired with
            // MEASUREMENT_MODE_PEAK_RMS to recover true pre-normalization dBFS.
            runCatching {
                v.scalingMode = Visualizer.SCALING_MODE_NORMALIZED
            }
            measurementSupported = runCatching {
                v.measurementMode = Visualizer.MEASUREMENT_MODE_PEAK_RMS
                v.measurementMode == Visualizer.MEASUREMENT_MODE_PEAK_RMS
            }.getOrDefault(false)

            val rate = Visualizer.getMaxCaptureRate()
            v.setDataCaptureListener(
                object : Visualizer.OnDataCaptureListener {
                    override fun onWaveFormDataCapture(
                        visualizer: Visualizer?,
                        waveform: ByteArray?,
                        samplingRate: Int,
                    ) {
                        if (waveform == null || waveform.size < 64) return
                        val sink = eventSink ?: return
                        val now = SystemClock.elapsedRealtime()
                        val elapsedMs = if (lastEmitMs > 0L) now - lastEmitMs else 50L
                        if (lastEmitMs > 0L && elapsedMs < MIN_EMIT_INTERVAL_MS) return
                        lastEmitMs = now
                        val dtSec = (elapsedMs / 1000.0).coerceIn(0.012, 0.12)

                        val bands = computeBandsFromWaveform(
                            visualizer = visualizer,
                            waveform = waveform,
                            samplingRateMilliHz = samplingRate,
                            dtSec = dtSec,
                            nowMs = now,
                        )
                        mainHandler.post {
                            eventSink?.let { currentSink ->
                                if (currentSink === sink) {
                                    currentSink.success(bands)
                                }
                            }
                        }
                    }

                    override fun onFftDataCapture(
                        visualizer: Visualizer?,
                        fft: ByteArray?,
                        samplingRate: Int,
                    ) {
                        // Waveform-driven Hann-windowed floating-point FFT is used
                        // instead of Android's rectangular-windowed 8-bit FFT.
                    }
                },
                rate,
                true,
                false,
            )
            v.enabled = true
            return v
        } catch (t: Throwable) {
            runCatching { v.enabled = false }
            runCatching { v.release() }
            throw t
        }
    }

    private fun startVisualizer(sessionId: Int): String {
        if (sessionId <= 0) {
            Log.w(TAG, "Refusing to attach Visualizer for invalid sessionId=$sessionId")
            return "invalid_session"
        }

        val current = visualizer
        if (current != null && activeSessionId == sessionId) {
            try {
                if (current.enabled) {
                    return "ok"
                }
                current.enabled = true
                return "ok"
            } catch (e: SecurityException) {
                Log.w(TAG, "Visualizer($sessionId) re-enable SecurityException: ${e.message}")
                stopVisualizer()
                return "denied"
            } catch (e: Throwable) {
                Log.w(TAG, "Failed to re-enable Visualizer($sessionId), recreating: ${e.message}")
                stopVisualizer()
            }
        }

        stopVisualizer()

        return try {
            val v = attachVisualizerForSession(sessionId)
            visualizer = v
            activeSessionId = sessionId
            "ok"
        } catch (e: SecurityException) {
            Log.w(TAG, "Visualizer($sessionId) SecurityException: ${e.message}")
            stopVisualizer()
            "denied"
        } catch (e: RuntimeException) {
            Log.w(TAG, "Visualizer($sessionId) failed: ${e.message}")
            stopVisualizer()
            "error"
        }
    }

    private fun pauseVisualizer() {
        resetEnvelopePending = true
        val v = visualizer ?: return
        try {
            if (v.enabled) {
                v.enabled = false
            }
        } catch (e: RuntimeException) {
            Log.w(TAG, "Failed to pause Visualizer($activeSessionId): ${e.message}")
            stopVisualizer()
        }
    }

    private fun stopVisualizer() {
        resetEnvelopePending = true
        lastEmitMs = 0L
        val v = visualizer
        visualizer = null
        activeSessionId = -1
        if (v != null) {
            try {
                v.enabled = false
            } catch (_: RuntimeException) {
                // Ignore teardown error from released AudioTrack/session.
            }
            try {
                v.release()
            } catch (_: RuntimeException) {
                // Ignore teardown error.
            }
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

    /**
     * Converts Android [Visualizer] 8-bit unsigned PCM waveform into 64 smooth
     * frequency band levels in `0.0..1.0` matching Desktop's 16-band constant-Q
     * `bandpass` + `astats` DSP pipeline:
     *
     * 1. Remove DC offset, apply a Hann window, and run a 64-bit floating-point
     *    Radix-2 FFT (eliminating Android's rectangular-window leakage and
     *    8-bit FFT output truncation that previously wiped out mids/highs).
     * 2. Recover true pre-normalization dBFS via [Visualizer.getMeasurementPeakRms]
     *    when supported so quiet intros stay calm while loud tracks stay punchy.
     * 3. Integrate 16 log-spaced bands (`55 Hz .. 14.5 kHz`) using Parseval
     *    band-integrated RMS energy (`meanBinPower * bandWidthBins`) rather than
     *    per-bin average, so broadband music has equal octave balance matching
     *    Desktop's constant-Q bandpass filterbank.
     * 4. Apply the same adaptive AGC + beat-onset envelope, high-frequency tilt
     *    (`0.0 .. +4.5 dB`), `^1.35` power curve, transient boost, and
     *    Catmull-Rom 16 -> 64 spline interpolation as Desktop.
     */
    private fun handleSilentFrame(nowMs: Long, dtSec: Double): List<Double> {
        val prev = lastValidBands
        if (prev != null) {
            if (silentSinceMs == 0L) {
                silentSinceMs = nowMs
            }
            if (nowMs - silentSinceMs < DROPOUT_BRIDGE_MS) {
                return prev
            }
            lastValidBands = null
        }
        envelope.decayTowardsSilence(dtSec)
        return List(BAND_COUNT) { 0.0 }
    }

    private fun computeBandsFromWaveform(
        visualizer: Visualizer?,
        waveform: ByteArray,
        samplingRateMilliHz: Int,
        dtSec: Double,
        nowMs: Long,
    ): List<Double> {
        if (resetEnvelopePending) {
            resetEnvelopePending = false
            envelope.reset()
            silentSinceMs = 0L
            lastValidGainOffsetDb = 0.0
            lastValidBands = null
        }

        val sampleRateHz = if (samplingRateMilliHz > 100_000) {
            samplingRateMilliHz / 1000.0
        } else if (samplingRateMilliHz > 0) {
            samplingRateMilliHz.toDouble()
        } else {
            44100.0
        }
        val nyquist = sampleRateHz * 0.5
        var n = Integer.highestOneBit(waveform.size.coerceAtMost(1024))
        if (n < 64 || nyquist <= 0.0) {
            envelope.decayTowardsSilence(dtSec)
            return List(BAND_COUNT) { 0.0 }
        }
        ensureFftBuffers(n)

        // Compute DC mean and waveform RMS / peak in [-1.0, 1.0].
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
        // Gate 1-LSB idle chatter when waveform itself is silent, bridging
        // brief deep-buffer HAL dropouts before settling to zero.
        if (waveRms < 0.006 && wavePeak < 0.015) {
            return handleSilentFrame(nowMs, dtSec)
        }

        val waveRmsDb = 20.0 * log10(max(waveRms, 1e-6))
        val wavePeakDb = 20.0 * log10(max(wavePeak, 1e-6))

        // Recover true pre-normalization dBFS when supported by the audio HAL.
        var trueRmsDb = waveRmsDb
        var truePeakDb = wavePeakDb
        var gainOffsetDb = 0.0
        var measurementReportedSilence = false
        if (measurementSupported && visualizer != null) {
            val status = runCatching {
                visualizer.getMeasurementPeakRms(measurementBuf)
            }.getOrDefault(Visualizer.ERROR)
            if (status == Visualizer.SUCCESS) {
                val mRms = measurementBuf.mRms
                val mPeak = measurementBuf.mPeak
                val hasValidReading =
                    (mRms in -9599..-1) || (mPeak in -9599..-1)
                if (mRms <= -9600 && mPeak <= -9600) {
                    measurementReportedSilence = true
                } else if (hasValidReading) {
                    trueRmsDb = (mRms / 100.0).coerceIn(-96.0, 0.0)
                    truePeakDb = (mPeak / 100.0).coerceIn(trueRmsDb, 0.0)
                    if (trueRmsDb <= FRAME_SILENCE_RMS_DB &&
                        truePeakDb <= FRAME_SILENCE_PEAK_DB
                    ) {
                        measurementReportedSilence = true
                    } else {
                        gainOffsetDb = (trueRmsDb - waveRmsDb).coerceIn(-48.0, 6.0)
                        lastValidGainOffsetDb = gainOffsetDb
                    }
                }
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
                } else {
                    return handleSilentFrame(nowMs, dtSec)
                }
            } else {
                return handleSilentFrame(nowMs, dtSec)
            }
        } else {
            silentSinceMs = 0L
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
        var maxBandDb = -120.0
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

            val rmsDb = 10.0 * log10(max(bandPower, 1e-12)) + gainOffsetDb
            val peakDb = 10.0 * log10(max(bandPeakPower, 1e-12)) + gainOffsetDb
            if (rmsDb <= SILENCE_RMS_GATE_DB && peakDb <= SILENCE_PEAK_GATE_DB) {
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
            return handleSilentFrame(nowMs, dtSec)
        }

        val avgBandDb = sumBandDb / activeBands
        val sample = envelope.update(avgBandDb, maxBandDb, dtSec)

        // Track the per-band ceiling (not full-band peak) so the loudest active
        // band scales cleanly to the top of the visualizer tile across volumes,
        // while keeping quiet intros calm below -28 dBFS.
        val ceilDb = max(-28.0, max(sample.ceilDb, maxBandDb + 0.5))
        val loudnessFactor = ((maxBandDb + 50.0) / 36.0).coerceIn(0.0, 1.0)
        val agcFloor = (ceilDb - 24.0).coerceIn(-62.0, -26.0)
        val floorDb = (-68.0 + (agcFloor - (-68.0)) * (0.35 + 0.65 * loudnessFactor))
            .coerceIn(-68.0, -26.0)
        val span = max(18.0, ceilDb - floorDb)

        val rawLevels = DoubleArray(RAW_BAND_COUNT)
        for (b in 0 until RAW_BAND_COUNT) {
            val db = rawBandDb[b] ?: continue
            val norm = ((db - floorDb) / span).coerceIn(0.0, 1.0)
            val curved = norm.pow(1.35)
            val transientBoost =
                rawBandCrest[b] * 0.08 + sample.onset * (if (b <= 3) 0.09 else 0.03)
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

    fun dispose(clearChannelHandlers: Boolean = true) {
        stopVisualizer()
        pendingSessionId = -1
        pendingPermissionResult?.success(false)
        pendingPermissionResult = null
        eventSink = null
        if (clearChannelHandlers) {
            methodChannel.setMethodCallHandler(null)
            eventChannel.setStreamHandler(null)
        }
    }
}
