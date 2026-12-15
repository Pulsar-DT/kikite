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
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.ln
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow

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
        private const val MIN_HZ = 40.0
        private const val MAX_HZ = 16000.0
        private const val MIN_EMIT_INTERVAL_MS = 16L
        const val REQ_RECORD_AUDIO = 4103
    }

    private val methodChannel = MethodChannel(messenger, CTRL_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var eventSink: EventChannel.EventSink? = null
    private var visualizer: Visualizer? = null
    private var activeSessionId: Int = -1
    private var pendingSessionId: Int = -1
    private var permissionRequestedOnce: Boolean = false
    private var pendingPermissionResult: MethodChannel.Result? = null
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
                        if (now - lastEmitMs < MIN_EMIT_INTERVAL_MS) return
                        lastEmitMs = now

                        val bands = computeBandsFromAndroidFft(fft, samplingRate)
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
     * Converts Android [Visualizer] FFT byte pairs into 64 logarithmically
     * spaced frequency band levels in `0.0..1.0`.
     *
     * Note: [samplingRateMilliHz] is reported by Android in milliHertz
     * (e.g. `44100000` for 44.1 kHz).
     */
    private fun computeBandsFromAndroidFft(
        fft: ByteArray,
        samplingRateMilliHz: Int,
    ): List<Double> {
        val sampleRateHz = if (samplingRateMilliHz > 100_000) {
            samplingRateMilliHz / 1000.0
        } else if (samplingRateMilliHz > 0) {
            samplingRateMilliHz.toDouble()
        } else {
            44100.0
        }
        val nyquist = sampleRateHz * 0.5
        val binCount = fft.size / 2
        if (binCount <= 2) return List(BAND_COUNT) { 0.0 }

        val magnitudes = DoubleArray(binCount)
        magnitudes[0] = kotlin.math.abs(fft[0].toInt()).toDouble()
        for (k in 1 until binCount) {
            val re = fft[2 * k].toDouble()
            val im = fft[2 * k + 1].toDouble()
            magnitudes[k] = hypot(re, im)
        }

        val maxFreq = min(MAX_HZ, nyquist * 0.95)
        val logRatio = ln(maxFreq / MIN_HZ)
        val bands = ArrayList<Double>(BAND_COUNT)

        for (b in 0 until BAND_COUNT) {
            val f0 = MIN_HZ * exp(logRatio * (b.toDouble() / BAND_COUNT))
            val f1 = MIN_HZ * exp(logRatio * ((b + 1).toDouble() / BAND_COUNT))
            val lo = ((f0 / nyquist) * binCount).toInt().coerceIn(1, binCount - 1)
            val hi = max(lo, ((f1 / nyquist) * binCount).toInt().coerceIn(lo, binCount - 1))

            var peak = 0.0
            var sum = 0.0
            var count = 0
            for (k in lo..hi) {
                val m = magnitudes[k]
                if (m > peak) peak = m
                sum += m
                count++
            }
            val avg = if (count > 0) sum / count else 0.0
            val blended = peak * 0.65 + avg * 0.35

            // Android FFT magnitudes are signed-byte scaled (~0..181).
            // Convert to dB with subtle high-frequency tilt compensation.
            val level = if (blended <= 0.35) {
                0.0
            } else {
                val db = 20.0 * log10(blended / 128.0)
                val tiltDb = (b.toDouble() / (BAND_COUNT - 1)) * 6.5
                val norm = ((db + tiltDb + 46.0) / 42.0).coerceIn(0.0, 1.0)
                norm.pow(1.25)
            }
            bands.add(level.coerceIn(0.0, 1.0))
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
