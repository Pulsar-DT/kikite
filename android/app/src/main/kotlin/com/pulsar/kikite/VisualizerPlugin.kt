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
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sqrt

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
        private const val NOISE_FLOOR_MAG = 1.2
        private const val SILENCE_RMS_GATE_DB = -54.0
        private const val SILENCE_PEAK_GATE_DB = -52.0
        private const val MIN_EMIT_INTERVAL_MS = 16L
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
            // Explicitly use SCALING_MODE_NORMALIZED so FFT magnitudes don't
            // collapse to 0..2 LSBs at low device volume; our rolling AGC and
            // noise floor gate preserve natural loudness dynamics.
            runCatching {
                v.scalingMode = Visualizer.SCALING_MODE_NORMALIZED
            }

            val rate = Visualizer.getMaxCaptureRate()
            v.setDataCaptureListener(
                object : Visualizer.OnDataCaptureListener {
                    override fun onWaveFormDataCapture(
                        visualizer: Visualizer?,
                        waveform: ByteArray?,
                        samplingRate: Int,
                    ) {
                        // FFT-only capture.
                    }

                    override fun onFftDataCapture(
                        visualizer: Visualizer?,
                        fft: ByteArray?,
                        samplingRate: Int,
                    ) {
                        if (fft == null || fft.size < 4) return
                        val sink = eventSink ?: return
                        val now = SystemClock.elapsedRealtime()
                        val elapsedMs = if (lastEmitMs > 0L) now - lastEmitMs else 50L
                        if (lastEmitMs > 0L && elapsedMs < MIN_EMIT_INTERVAL_MS) return
                        lastEmitMs = now
                        val dtSec = (elapsedMs / 1000.0).coerceIn(0.012, 0.12)

                        val bands = computeBandsFromAndroidFft(fft, samplingRate, dtSec)
                        mainHandler.post {
                            eventSink?.let { currentSink ->
                                if (currentSink === sink) {
                                    currentSink.success(bands)
                                }
                            }
                        }
                    }
                },
                rate,
                false,
                true,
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

    /**
     * Converts Android [Visualizer] FFT byte pairs into 64 smooth frequency
     * band levels in `0.0..1.0` using the same 16-band DSP pipeline as Desktop:
     *
     * 1. Subtract 8-bit 1-LSB quantization noise floor before log conversion.
     * 2. Integrate 16 log-spaced bands (`55 Hz .. 14.5 kHz`) via triangular-
     *    weighted fractional-bin RMS energy blended with band peak (`0.78/0.22`).
     * 3. Apply frame-rate-independent adaptive AGC + beat-onset envelope,
     *    high-frequency tilt (`0.0 .. +4.5 dB`), `^1.35` power curve, and
     *    crest/onset transient boost.
     * 4. Catmull-Rom spline interpolate the 16 bands smoothly into 64 outputs.
     *
     * Note: [samplingRateMilliHz] is reported by Android in milliHertz
     * (e.g. `44100000` for 44.1 kHz).
     */
    private fun computeBandsFromAndroidFft(
        fft: ByteArray,
        samplingRateMilliHz: Int,
        dtSec: Double,
    ): List<Double> {
        if (resetEnvelopePending) {
            resetEnvelopePending = false
            envelope.reset()
        }

        val sampleRateHz = if (samplingRateMilliHz > 100_000) {
            samplingRateMilliHz / 1000.0
        } else if (samplingRateMilliHz > 0) {
            samplingRateMilliHz.toDouble()
        } else {
            44100.0
        }
        val nyquist = sampleRateHz * 0.5
        val binCount = fft.size / 2
        if (binCount <= 2 || nyquist <= 0.0) {
            envelope.decayTowardsSilence(dtSec)
            return List(BAND_COUNT) { 0.0 }
        }
        val binHz = nyquist / binCount

        // Suppress 8-bit 1-LSB quantization noise before RMS/log conversion.
        val cleanMags = DoubleArray(binCount)
        for (k in 1 until binCount) {
            val re = fft[2 * k].toDouble()
            val im = fft[2 * k + 1].toDouble()
            val mag = hypot(re, im)
            cleanMags[k] = max(0.0, mag - NOISE_FLOOR_MAG)
        }

        val rawBandDb = arrayOfNulls<Double>(RAW_BAND_COUNT)
        val rawBandCrest = DoubleArray(RAW_BAND_COUNT)
        var maxBandDb = -120.0
        var totalBandPower = 0.0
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

            // Guarantee >= 1.0 bin half-width so low-frequency bands (0..3)
            // smoothly interpolate across neighboring bins instead of forming
            // flat-topped integer-bin staircases.
            val leftSpan = max(binCenter - binLo, 1.0)
            val rightSpan = max(binHi - binCenter, 1.0)
            val kLo = floor(binCenter - leftSpan).toInt().coerceIn(1, binCount - 1)
            val kHi = ceil(binCenter + rightSpan).toInt().coerceIn(kLo, binCount - 1)

            val c0 = floor(binCenter).toInt().coerceIn(1, binCount - 1)
            val c1 = (c0 + 1).coerceIn(1, binCount - 1)
            val cFrac = (binCenter - c0).coerceIn(0.0, 1.0)
            val centerMag = cleanMags[c0] * (1.0 - cFrac) + cleanMags[c1] * cFrac

            var weightedSqSum = 0.0
            var weightSum = 0.0
            var peakMag = centerMag
            for (k in kLo..kHi) {
                val dist = k.toDouble() - binCenter
                val w = if (dist < 0.0) {
                    1.0 + dist / leftSpan
                } else {
                    1.0 - dist / rightSpan
                }
                if (w <= 0.0) continue
                val m = cleanMags[k]
                weightedSqSum += w * m * m
                weightSum += w
                val weightedPeak = m * sqrt(w)
                if (weightedPeak > peakMag) peakMag = weightedPeak
            }

            val rmsMag = if (weightSum > 0.0) sqrt(weightedSqSum / weightSum) else centerMag
            if (rmsMag > peakMag) peakMag = rmsMag

            val rmsDb = if (rmsMag > 1e-6) 20.0 * log10(rmsMag / 128.0) else -120.0
            val peakDb = if (peakMag > 1e-6) 20.0 * log10(peakMag / 128.0) else -120.0
            if (rmsDb <= SILENCE_RMS_GATE_DB && peakDb <= SILENCE_PEAK_GATE_DB) {
                continue
            }

            totalBandPower += rmsMag * rmsMag
            val blendedDb = rmsDb * 0.78 + peakDb * 0.22 + BAND_TILT_DB[b]
            rawBandDb[b] = blendedDb
            rawBandCrest[b] = ((peakDb - rmsDb - 2.5) / 12.0).coerceIn(0.0, 1.0)
            if (blendedDb > maxBandDb) maxBandDb = blendedDb
            activeBands++
        }

        if (activeBands == 0) {
            envelope.decayTowardsSilence(dtSec)
            return List(BAND_COUNT) { 0.0 }
        }

        val meanBandRms = sqrt(totalBandPower / RAW_BAND_COUNT)
        val refRms = if (meanBandRms > 1e-6) {
            20.0 * log10(meanBandRms / 128.0)
        } else {
            maxBandDb - 4.0
        }
        val refPeak = max(maxBandDb, refRms + 3.0)
        val sample = envelope.update(refRms, refPeak, dtSec)

        // Match Desktop's gentle AGC + fixed reference window so quiet intros
        // stay calm while loud mastered tracks punch cleanly from 0 -> 1.
        val ceilDb = max(-10.0, max(sample.ceilDb - 1.0, maxBandDb + 1.5))
        val loudnessFactor = ((maxBandDb + 48.0) / 36.0).coerceIn(0.0, 1.0)
        val agcFloor = (ceilDb - 26.0).coerceIn(-58.0, -26.0)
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
