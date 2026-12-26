package com.pulsar.kikite

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import java.nio.ByteBuffer
import java.util.concurrent.atomic.AtomicLong
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.tanh

/**
 * Immutable snapshot of native Android DSP parameters for [KikiteDspAudioProcessor].
 */
data class KikiteDspParams(
    val eqEnabled: Boolean = false,
    val bandGainsDb: FloatArray = FloatArray(BAND_COUNT),
    val preampDb: Float = 0f,
    val replayGainBoostDb: Float = 0f,
    val monoDownmix: Boolean = false,
    val stereoBalance: Float = 0f,
    val limiterEnabled: Boolean = true,
    val limiterCeilingDb: Float = DEFAULT_LIMITER_CEILING_DB,
    val nightModeEnabled: Boolean = false,
    val nightModeStrength: Float = DEFAULT_NIGHT_MODE_STRENGTH,
) {
    val isBypassed: Boolean
        get() {
            if (limiterEnabled || nightModeEnabled || monoDownmix) return false
            if (abs(stereoBalance) >= 0.005f) return false
            val totalGainDb = (if (eqEnabled) preampDb else 0f) + replayGainBoostDb
            if (abs(totalGainDb) >= 0.05f) return false
            if (eqEnabled) {
                for (g in bandGainsDb) {
                    if (abs(g) >= 0.05f) return false
                }
            }
            return true
        }

    fun sanitized(): KikiteDspParams {
        val cleanBands = FloatArray(BAND_COUNT) { i ->
            val v = if (i < bandGainsDb.size) bandGainsDb[i] else 0f
            if (v.isFinite()) v.coerceIn(MIN_EQ_GAIN_DB, MAX_EQ_GAIN_DB) else 0f
        }
        return KikiteDspParams(
            eqEnabled = eqEnabled,
            bandGainsDb = cleanBands,
            preampDb = if (preampDb.isFinite()) preampDb.coerceIn(MIN_EQ_GAIN_DB, MAX_EQ_GAIN_DB) else 0f,
            replayGainBoostDb = if (replayGainBoostDb.isFinite()) {
                replayGainBoostDb.coerceIn(0f, MAX_EQ_GAIN_DB)
            } else {
                0f
            },
            monoDownmix = monoDownmix,
            stereoBalance = if (stereoBalance.isFinite()) stereoBalance.coerceIn(-1f, 1f) else 0f,
            limiterEnabled = limiterEnabled,
            limiterCeilingDb = if (limiterCeilingDb.isFinite()) {
                limiterCeilingDb.coerceIn(MIN_LIMITER_CEILING_DB, MAX_LIMITER_CEILING_DB)
            } else {
                DEFAULT_LIMITER_CEILING_DB
            },
            nightModeEnabled = nightModeEnabled,
            nightModeStrength = if (nightModeStrength.isFinite()) {
                nightModeStrength.coerceIn(0f, 1f)
            } else {
                DEFAULT_NIGHT_MODE_STRENGTH
            },
        )
    }

    fun toMap(): Map<String, Any> = mapOf(
        "eqEnabled" to eqEnabled,
        "bandGainsDb" to bandGainsDb.map { it.toDouble() },
        "preampDb" to preampDb.toDouble(),
        "replayGainBoostDb" to replayGainBoostDb.toDouble(),
        "monoDownmix" to monoDownmix,
        "stereoBalance" to stereoBalance.toDouble(),
        "limiterEnabled" to limiterEnabled,
        "limiterCeilingDb" to limiterCeilingDb.toDouble(),
        "nightModeEnabled" to nightModeEnabled,
        "nightModeStrength" to nightModeStrength.toDouble(),
    )

    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is KikiteDspParams) return false
        return eqEnabled == other.eqEnabled &&
            bandGainsDb.contentEquals(other.bandGainsDb) &&
            preampDb == other.preampDb &&
            replayGainBoostDb == other.replayGainBoostDb &&
            monoDownmix == other.monoDownmix &&
            stereoBalance == other.stereoBalance &&
            limiterEnabled == other.limiterEnabled &&
            limiterCeilingDb == other.limiterCeilingDb &&
            nightModeEnabled == other.nightModeEnabled &&
            nightModeStrength == other.nightModeStrength
    }

    override fun hashCode(): Int {
        var result = eqEnabled.hashCode()
        result = 31 * result + bandGainsDb.contentHashCode()
        result = 31 * result + preampDb.hashCode()
        result = 31 * result + replayGainBoostDb.hashCode()
        result = 31 * result + monoDownmix.hashCode()
        result = 31 * result + stereoBalance.hashCode()
        result = 31 * result + limiterEnabled.hashCode()
        result = 31 * result + limiterCeilingDb.hashCode()
        result = 31 * result + nightModeEnabled.hashCode()
        result = 31 * result + nightModeStrength.hashCode()
        return result
    }

    companion object {
        const val BAND_COUNT = 10
        const val MIN_EQ_GAIN_DB = -12f
        const val MAX_EQ_GAIN_DB = 12f
        const val MIN_LIMITER_CEILING_DB = -6f
        const val MAX_LIMITER_CEILING_DB = 0f
        const val DEFAULT_LIMITER_CEILING_DB = -0.5f
        const val DEFAULT_NIGHT_MODE_STRENGTH = 0.6f

        val BAND_FREQUENCIES_HZ = doubleArrayOf(
            31.0,
            62.0,
            125.0,
            250.0,
            500.0,
            1000.0,
            2000.0,
            4000.0,
            8000.0,
            16000.0,
        )

        fun fromMap(args: Map<*, *>, base: KikiteDspParams = KikiteDspParams()): KikiteDspParams {
            val eqEnabled = (args["eqEnabled"] as? Boolean) ?: base.eqEnabled
            val gains = FloatArray(BAND_COUNT) { i ->
                if (i < base.bandGainsDb.size) base.bandGainsDb[i] else 0f
            }
            val rawBands = args["bandGainsDb"] as? List<*>
            if (rawBands != null) {
                for (i in 0 until min(BAND_COUNT, rawBands.size)) {
                    val v = (rawBands[i] as? Number)?.toFloat() ?: 0f
                    gains[i] = v
                }
            }
            val preampDb = (args["preampDb"] as? Number)?.toFloat() ?: base.preampDb
            val replayGainBoostDb =
                (args["replayGainBoostDb"] as? Number)?.toFloat() ?: base.replayGainBoostDb
            val monoDownmix = (args["monoDownmix"] as? Boolean) ?: base.monoDownmix
            val stereoBalance = (args["stereoBalance"] as? Number)?.toFloat() ?: base.stereoBalance
            val limiterEnabled = (args["limiterEnabled"] as? Boolean) ?: base.limiterEnabled
            val limiterCeilingDb =
                (args["limiterCeilingDb"] as? Number)?.toFloat() ?: base.limiterCeilingDb
            val nightModeEnabled = (args["nightModeEnabled"] as? Boolean) ?: base.nightModeEnabled
            val nightModeStrength =
                (args["nightModeStrength"] as? Number)?.toFloat() ?: base.nightModeStrength

            return KikiteDspParams(
                eqEnabled = eqEnabled,
                bandGainsDb = gains,
                preampDb = preampDb,
                replayGainBoostDb = replayGainBoostDb,
                monoDownmix = monoDownmix,
                stereoBalance = stereoBalance,
                limiterEnabled = limiterEnabled,
                limiterCeilingDb = limiterCeilingDb,
                nightModeEnabled = nightModeEnabled,
                nightModeStrength = nightModeStrength,
            ).sanitized()
        }
    }
}

/**
 * Lock-free process-wide store connecting `MethodChannel("kikite/audio_dsp")`
 * to all live [KikiteDspAudioProcessor] instances across ExoPlayer sinks.
 */
object KikiteDspStore {
    private val versionCounter = AtomicLong(1L)

    @Volatile
    private var params: KikiteDspParams = KikiteDspParams()

    val version: Long
        get() = versionCounter.get()

    val current: KikiteDspParams
        get() = params

    fun update(newParams: KikiteDspParams) {
        params = newParams.sanitized()
        versionCounter.incrementAndGet()
    }

    fun updateFromMap(args: Map<*, *>) {
        params = KikiteDspParams.fromMap(args, base = params)
        versionCounter.incrementAndGet()
    }

    fun reset() {
        params = KikiteDspParams()
        versionCounter.incrementAndGet()
    }
}

/**
 * Pure-Kotlin real-time floating-point DSP engine implementing:
 * 1. Preamp + ReplayGain boost with click-free gain smoothing
 * 2. 10-band Audio EQ Cookbook biquad peaking EQ (31 Hz .. 16 kHz) with
 *    smooth per-sub-block gain interpolation to eliminate zipper noise
 * 3. Night Mode soft-knee dynamic range compressor (DRC) that lifts quiet
 *    passages and tames loud peaks
 * 4. Mono downmix and stereo L/R balance (`-1.0..+1.0`)
 * 5. Soft-knee true-peak limiter (`-0.5 dBFS` default ceiling) with cubic
 *    inter-sample peak detection so boosted EQ/preamp never clips
 */
internal class KikiteDspEngine(
    private val store: KikiteDspStore? = KikiteDspStore,
) {
    private class BiquadBand {
        var active: Boolean = false
        var currentGainDb: Double = 0.0
        var targetGainDb: Double = 0.0
        var b0: Double = 1.0
        var b1: Double = 0.0
        var b2: Double = 0.0
        var a1: Double = 0.0
        var a2: Double = 0.0
        var z1L: Double = 0.0
        var z2L: Double = 0.0
        var z1R: Double = 0.0
        var z2R: Double = 0.0

        fun resetState() {
            z1L = 0.0
            z2L = 0.0
            z1R = 0.0
            z2R = 0.0
        }

        fun setIdentity() {
            active = false
            b0 = 1.0
            b1 = 0.0
            b2 = 0.0
            a1 = 0.0
            a2 = 0.0
        }

        fun computePeaking(freqHz: Double, sampleRateHz: Double, gainDb: Double) {
            if (abs(gainDb) < 0.02 || freqHz >= sampleRateHz * 0.49 || sampleRateHz <= 0.0) {
                setIdentity()
                return
            }
            val a = 10.0.pow(gainDb / 40.0)
            val w0 = 2.0 * PI * freqHz / sampleRateHz
            val cosW0 = cos(w0)
            val sinW0 = sin(w0)
            val alpha = sinW0 / (2.0 * BAND_Q)
            val rawB0 = 1.0 + alpha * a
            val rawB1 = -2.0 * cosW0
            val rawB2 = 1.0 - alpha * a
            val rawA0 = 1.0 + alpha / a
            val rawA1 = -2.0 * cosW0
            val rawA2 = 1.0 - alpha / a
            val invA0 = 1.0 / rawA0
            b0 = rawB0 * invA0
            b1 = rawB1 * invA0
            b2 = rawB2 * invA0
            a1 = rawA1 * invA0
            a2 = rawA2 * invA0
            active = true
        }
    }

    private val bands = Array(KikiteDspParams.BAND_COUNT) { BiquadBand() }

    private var appliedVersion: Long = -1L
    private var localParams: KikiteDspParams = KikiteDspParams()
    private var sampleRateHz: Double = 48_000.0

    // Smoothed linear gains.
    private var currentPreampLinear: Double = 1.0
    private var targetPreampLinear: Double = 1.0
    private var currentLeftGain: Double = 1.0
    private var targetLeftGain: Double = 1.0
    private var currentRightGain: Double = 1.0
    private var targetRightGain: Double = 1.0

    // Smoothing coefficients (recomputed on sample-rate change).
    private var sampleSmoothCoeff: Double = 0.002
    private var blockSmoothCoeff: Double = 0.1
    private var eqTransitioning: Boolean = false
    private var hasActiveEqBands: Boolean = false

    // Night Mode DRC envelope state.
    private var drcEnvPower: Double = 0.0
    private var drcAttackCoeff: Double = 0.01
    private var drcReleaseCoeff: Double = 0.0005

    // Soft-knee true-peak limiter state.
    private var limiterEnv: Double = 0.0
    private var limiterAttackCoeff: Double = 0.1
    private var limiterReleaseCoeff: Double = 0.001
    private var prevL1: Double = 0.0
    private var prevL2: Double = 0.0
    private var prevL3: Double = 0.0
    private var prevR1: Double = 0.0
    private var prevR2: Double = 0.0
    private var prevR3: Double = 0.0

    init {
        configureSampleRate(48_000)
    }

    fun setLocalParams(params: KikiteDspParams) {
        localParams = params.sanitized()
        applyTargetParams(localParams, snap = false)
    }

    fun configureSampleRate(sampleRate: Int) {
        val sr = if (sampleRate > 0) sampleRate.toDouble() else 48_000.0
        sampleRateHz = sr
        sampleSmoothCoeff = 1.0 - exp(-1.0 / (sr * GAIN_SMOOTH_SEC))
        blockSmoothCoeff = 1.0 - exp(-EQ_SUB_BLOCK_FRAMES.toDouble() / (sr * EQ_SMOOTH_SEC))
        drcAttackCoeff = 1.0 - exp(-1.0 / (sr * DRC_ATTACK_SEC))
        drcReleaseCoeff = 1.0 - exp(-1.0 / (sr * DRC_RELEASE_SEC))
        limiterAttackCoeff = 1.0 - exp(-1.0 / (sr * LIMITER_ATTACK_SEC))
        limiterReleaseCoeff = 1.0 - exp(-1.0 / (sr * LIMITER_RELEASE_SEC))
        recomputeAllBandCoefficients()
    }

    fun resetState() {
        for (band in bands) {
            band.resetState()
        }
        drcEnvPower = 0.0
        limiterEnv = 0.0
        prevL1 = 0.0
        prevL2 = 0.0
        prevL3 = 0.0
        prevR1 = 0.0
        prevR2 = 0.0
        prevR3 = 0.0
        snapToTargets()
    }

    fun syncParamsIfNeeded() {
        val s = store ?: return
        val ver = s.version
        if (ver != appliedVersion) {
            val firstSync = appliedVersion < 0L
            appliedVersion = ver
            localParams = s.current
            applyTargetParams(localParams, snap = firstSync)
        }
    }

    fun isBypassed(): Boolean {
        syncParamsIfNeeded()
        if (!localParams.isBypassed) return false
        if (eqTransitioning || hasActiveEqBands) return false
        if (abs(currentPreampLinear - 1.0) > 1e-4) return false
        if (abs(currentLeftGain - 1.0) > 1e-4 || abs(currentRightGain - 1.0) > 1e-4) return false
        return true
    }

    private fun applyTargetParams(params: KikiteDspParams, snap: Boolean) {
        val totalDb = (
            (if (params.eqEnabled) params.preampDb.toDouble() else 0.0) +
                params.replayGainBoostDb.toDouble()
            ).coerceIn(-12.0, 12.0)
        targetPreampLinear = 10.0.pow(totalDb / 20.0)

        val bal = params.stereoBalance.toDouble().coerceIn(-1.0, 1.0)
        targetLeftGain = if (bal > 0.0) 1.0 - bal else 1.0
        targetRightGain = if (bal < 0.0) 1.0 + bal else 1.0

        var anyTransition = false
        for (i in 0 until KikiteDspParams.BAND_COUNT) {
            val target = if (params.eqEnabled) params.bandGainsDb[i].toDouble() else 0.0
            bands[i].targetGainDb = target
            if (snap) {
                bands[i].currentGainDb = target
                bands[i].computePeaking(KikiteDspParams.BAND_FREQUENCIES_HZ[i], sampleRateHz, target)
            } else if (abs(bands[i].currentGainDb - target) >= 0.01) {
                anyTransition = true
            }
        }
        if (snap) {
            currentPreampLinear = targetPreampLinear
            currentLeftGain = targetLeftGain
            currentRightGain = targetRightGain
            eqTransitioning = false
        } else {
            eqTransitioning = anyTransition
        }
        refreshHasActiveEqBands()
    }

    private fun snapToTargets() {
        currentPreampLinear = targetPreampLinear
        currentLeftGain = targetLeftGain
        currentRightGain = targetRightGain
        for (i in 0 until KikiteDspParams.BAND_COUNT) {
            bands[i].currentGainDb = bands[i].targetGainDb
            bands[i].computePeaking(
                KikiteDspParams.BAND_FREQUENCIES_HZ[i],
                sampleRateHz,
                bands[i].currentGainDb,
            )
        }
        eqTransitioning = false
        refreshHasActiveEqBands()
    }

    private fun recomputeAllBandCoefficients() {
        for (i in 0 until KikiteDspParams.BAND_COUNT) {
            bands[i].computePeaking(
                KikiteDspParams.BAND_FREQUENCIES_HZ[i],
                sampleRateHz,
                bands[i].currentGainDb,
            )
        }
        refreshHasActiveEqBands()
    }

    private fun stepEqSmoothing() {
        if (!eqTransitioning) return
        var stillMoving = false
        for (i in 0 until KikiteDspParams.BAND_COUNT) {
            val band = bands[i]
            val diff = band.targetGainDb - band.currentGainDb
            if (abs(diff) <= 0.015) {
                if (band.currentGainDb != band.targetGainDb) {
                    band.currentGainDb = band.targetGainDb
                    band.computePeaking(
                        KikiteDspParams.BAND_FREQUENCIES_HZ[i],
                        sampleRateHz,
                        band.currentGainDb,
                    )
                }
            } else {
                band.currentGainDb += diff * blockSmoothCoeff
                band.computePeaking(
                    KikiteDspParams.BAND_FREQUENCIES_HZ[i],
                    sampleRateHz,
                    band.currentGainDb,
                )
                stillMoving = true
            }
        }
        eqTransitioning = stillMoving
        refreshHasActiveEqBands()
    }

    private fun refreshHasActiveEqBands() {
        var any = false
        for (band in bands) {
            if (band.active) {
                any = true
                break
            }
        }
        hasActiveEqBands = any
    }

    /**
     * Processes interleaved float samples in-place for [frameCount] frames
     * with [channelCount] channels (supports mono, stereo, and multichannel
     * where channels 0 & 1 are processed).
     */
    fun processInterleavedFloat(samples: FloatArray, frameCount: Int, channelCount: Int) {
        if (frameCount <= 0 || channelCount <= 0) return
        syncParamsIfNeeded()
        if (isBypassed()) return

        val p = localParams
        val monoDownmix = p.monoDownmix
        val nightMode = p.nightModeEnabled
        val nightStrength = p.nightModeStrength.toDouble()
        val drcThresholdDb = -16.0 - 14.0 * nightStrength
        val drcRatio = 2.0 + 4.0 * nightStrength
        val drcMakeupLinear = 10.0.pow((2.0 + 7.0 * nightStrength) / 20.0)
        val limiterEnabled = p.limiterEnabled
        val ceilingLinear = 10.0.pow(p.limiterCeilingDb.toDouble() / 20.0)
        val limiterKneeStart = ceilingLinear * 0.85

        var frame = 0
        while (frame < frameCount) {
            if (eqTransitioning && (frame % EQ_SUB_BLOCK_FRAMES == 0)) {
                stepEqSmoothing()
            }

            currentPreampLinear += (targetPreampLinear - currentPreampLinear) * sampleSmoothCoeff
            currentLeftGain += (targetLeftGain - currentLeftGain) * sampleSmoothCoeff
            currentRightGain += (targetRightGain - currentRightGain) * sampleSmoothCoeff

            val base = frame * channelCount
            var l = samples[base].toDouble() * currentPreampLinear
            var r = if (channelCount >= 2) {
                samples[base + 1].toDouble() * currentPreampLinear
            } else {
                l
            }

            if (hasActiveEqBands) {
                for (i in 0 until KikiteDspParams.BAND_COUNT) {
                    val b = bands[i]
                    if (!b.active) continue
                    val yL = b.b0 * l + b.z1L
                    b.z1L = b.b1 * l - b.a1 * yL + b.z2L
                    b.z2L = b.b2 * l - b.a2 * yL
                    l = yL

                    if (channelCount >= 2) {
                        val yR = b.b0 * r + b.z1R
                        b.z1R = b.b1 * r - b.a1 * yR + b.z2R
                        b.z2R = b.b2 * r - b.a2 * yR
                        r = yR
                    } else {
                        r = l
                    }
                }
            }

            if (nightMode) {
                val power = if (channelCount >= 2) 0.5 * (l * l + r * r) else (l * l)
                val envCoeff = if (power > drcEnvPower) drcAttackCoeff else drcReleaseCoeff
                drcEnvPower += (power - drcEnvPower) * envCoeff
                val rms = kotlin.math.sqrt(max(drcEnvPower, 1e-12))
                val inDb = 20.0 * log10(rms)
                val gainReductionDb = computeSoftKneeCompressionDb(
                    inputDb = inDb,
                    thresholdDb = drcThresholdDb,
                    ratio = drcRatio,
                    kneeDb = DRC_KNEE_DB,
                )
                val drcGain = 10.0.pow(gainReductionDb / 20.0) * drcMakeupLinear
                l *= drcGain
                r *= drcGain
            }

            if (channelCount >= 2) {
                if (monoDownmix) {
                    val m = 0.5 * (l + r)
                    l = m
                    r = m
                }
                l *= currentLeftGain
                r *= currentRightGain
            }

            if (limiterEnabled) {
                val tpL = estimateTruePeak(prevL3, prevL2, prevL1, l)
                prevL3 = prevL2
                prevL2 = prevL1
                prevL1 = l

                val tpR = if (channelCount >= 2) {
                    val peak = estimateTruePeak(prevR3, prevR2, prevR1, r)
                    prevR3 = prevR2
                    prevR2 = prevR1
                    prevR1 = r
                    peak
                } else {
                    tpL
                }

                val linkedPeak = max(tpL, tpR)
                val limCoeff = if (linkedPeak > limiterEnv) limiterAttackCoeff else limiterReleaseCoeff
                limiterEnv += (linkedPeak - limiterEnv) * limCoeff

                val limGain = if (limiterEnv > limiterKneeStart && limiterEnv > 1e-9) {
                    val over = limiterEnv - limiterKneeStart
                    val kneeRange = max(ceilingLinear - limiterKneeStart, 1e-6)
                    val targetEnv = limiterKneeStart + kneeRange * tanh(over / kneeRange)
                    min(1.0, targetEnv / limiterEnv)
                } else {
                    1.0
                }
                l = softClipToCeiling(l * limGain, ceilingLinear)
                r = softClipToCeiling(r * limGain, ceilingLinear)
            } else {
                l = l.coerceIn(-1.0, 1.0)
                r = r.coerceIn(-1.0, 1.0)
            }

            samples[base] = if (l.isFinite()) l.toFloat() else 0f
            if (channelCount >= 2) {
                samples[base + 1] = if (r.isFinite()) r.toFloat() else 0f
            }

            frame++
        }
    }

    companion object {
        private const val BAND_Q = 1.4142135623730951 // 1-octave Q
        private const val EQ_SUB_BLOCK_FRAMES = 64
        private const val EQ_SMOOTH_SEC = 0.015
        private const val GAIN_SMOOTH_SEC = 0.010
        private const val DRC_ATTACK_SEC = 0.010
        private const val DRC_RELEASE_SEC = 0.180
        private const val DRC_KNEE_DB = 12.0
        private const val LIMITER_ATTACK_SEC = 0.0005
        private const val LIMITER_RELEASE_SEC = 0.060

        /**
         * Soft-knee downward compressor gain computer (returns <= 0 dB).
         */
        internal fun computeSoftKneeCompressionDb(
            inputDb: Double,
            thresholdDb: Double,
            ratio: Double,
            kneeDb: Double,
        ): Double {
            val halfKnee = kneeDb * 0.5
            val over = inputDb - thresholdDb
            return when {
                over <= -halfKnee -> 0.0
                over >= halfKnee -> (1.0 / ratio - 1.0) * over
                else -> {
                    val x = over + halfKnee
                    (1.0 / ratio - 1.0) * (x * x) / (2.0 * kneeDb)
                }
            }
        }

        /**
         * Estimates the true peak around the current sample using 4-point
         * Catmull-Rom midpoint interpolation to catch inter-sample overs.
         */
        internal fun estimateTruePeak(s0: Double, s1: Double, s2: Double, s3: Double): Double {
            val mid = -0.0625 * s0 + 0.5625 * s1 + 0.5625 * s2 - 0.0625 * s3
            return max(max(abs(s2), abs(s3)), abs(mid))
        }

        /**
         * Soft-knee asymptotic limiter ceiling guaranteeing `|out| <= ceiling`.
         */
        internal fun softClipToCeiling(sample: Double, ceiling: Double): Double {
            val absSample = abs(sample)
            val kneeStart = ceiling * 0.92
            if (absSample <= kneeStart) return sample
            val headroom = max(ceiling - kneeStart, 1e-6)
            val shaped = kneeStart + headroom * tanh((absSample - kneeStart) / headroom)
            val clamped = min(shaped, ceiling)
            return if (sample >= 0.0) clamped else -clamped
        }
    }
}

/**
 * Pure-Kotlin Media3 / ExoPlayer [BaseAudioProcessor] providing Kikite's
 * native Android software DSP chain:
 * - 10-band biquad peaking EQ (31 Hz .. 16 kHz) with smooth gain transitions
 * - Mono downmix & stereo L/R balance (`-1.0..+1.0`)
 * - Night Mode soft-knee dynamic range compressor (DRC)
 * - Soft-knee true-peak limiter (`-0.5 dBFS` ceiling)
 *
 * Supports `PCM_16BIT` and `PCM_FLOAT` formats with zero heap allocations on
 * the steady-state audio thread.
 */
class KikiteDspAudioProcessor(
    store: KikiteDspStore? = KikiteDspStore,
) : BaseAudioProcessor() {

    internal val engine = KikiteDspEngine(store)
    private var scratchFloat = FloatArray(0)

    fun setLocalParams(params: KikiteDspParams) {
        engine.setLocalParams(params)
    }

    fun isBypassed(): Boolean = engine.isBypassed()

    override fun onConfigure(
        inputAudioFormat: AudioProcessor.AudioFormat,
    ): AudioProcessor.AudioFormat {
        val encoding = inputAudioFormat.encoding
        if (encoding != C.ENCODING_PCM_16BIT && encoding != C.ENCODING_PCM_FLOAT) {
            return AudioProcessor.AudioFormat.NOT_SET
        }
        if (inputAudioFormat.channelCount <= 0 || inputAudioFormat.sampleRate <= 0) {
            return AudioProcessor.AudioFormat.NOT_SET
        }
        engine.configureSampleRate(inputAudioFormat.sampleRate)
        return inputAudioFormat
    }

    override fun queueInput(inputBuffer: ByteBuffer) {
        val remaining = inputBuffer.remaining()
        if (remaining <= 0) return

        val outputBuffer = replaceOutputBuffer(remaining)
        if (engine.isBypassed()) {
            outputBuffer.put(inputBuffer)
            outputBuffer.flip()
            return
        }

        val channels = inputAudioFormat.channelCount
        when (inputAudioFormat.encoding) {
            C.ENCODING_PCM_16BIT -> {
                val sampleCount = remaining / 2
                val frameCount = sampleCount / channels
                if (frameCount <= 0) {
                    outputBuffer.put(inputBuffer)
                    outputBuffer.flip()
                    return
                }
                ensureScratchCapacity(sampleCount)
                val pos = inputBuffer.position()
                for (i in 0 until sampleCount) {
                    val s = inputBuffer.getShort(pos + i * 2).toInt()
                    scratchFloat[i] = s * PCM16_TO_FLOAT
                }
                inputBuffer.position(pos + sampleCount * 2)

                engine.processInterleavedFloat(scratchFloat, frameCount, channels)

                for (i in 0 until sampleCount) {
                    val v = (scratchFloat[i] * 32767f).coerceIn(-32768f, 32767f)
                    outputBuffer.putShort(v.toInt().toShort())
                }
                val leftover = remaining - sampleCount * 2
                for (i in 0 until leftover) {
                    outputBuffer.put(inputBuffer.get())
                }
                outputBuffer.flip()
            }

            C.ENCODING_PCM_FLOAT -> {
                val sampleCount = remaining / 4
                val frameCount = sampleCount / channels
                if (frameCount <= 0) {
                    outputBuffer.put(inputBuffer)
                    outputBuffer.flip()
                    return
                }
                ensureScratchCapacity(sampleCount)
                val pos = inputBuffer.position()
                for (i in 0 until sampleCount) {
                    scratchFloat[i] = inputBuffer.getFloat(pos + i * 4)
                }
                inputBuffer.position(pos + sampleCount * 4)

                engine.processInterleavedFloat(scratchFloat, frameCount, channels)

                for (i in 0 until sampleCount) {
                    outputBuffer.putFloat(scratchFloat[i])
                }
                val leftover = remaining - sampleCount * 4
                for (i in 0 until leftover) {
                    outputBuffer.put(inputBuffer.get())
                }
                outputBuffer.flip()
            }

            else -> {
                outputBuffer.put(inputBuffer)
                outputBuffer.flip()
            }
        }
    }

    override fun onFlush() {
        engine.resetState()
    }

    override fun onReset() {
        engine.resetState()
        scratchFloat = FloatArray(0)
    }

    private fun ensureScratchCapacity(needed: Int) {
        if (scratchFloat.size < needed) {
            scratchFloat = FloatArray(needed)
        }
    }

    companion object {
        private const val PCM16_TO_FLOAT = 1.0f / 32768.0f
    }
}
