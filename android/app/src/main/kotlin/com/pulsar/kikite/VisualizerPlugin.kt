package com.pulsar.kikite

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioManager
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

/**
 * Native Android real-time FFT audio visualizer backed by [Visualizer] and
 * [VisualizerDsp].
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
        private const val MIN_EMIT_INTERVAL_MS = 16L
        const val REQ_RECORD_AUDIO = 4104
    }

    private val methodChannel = MethodChannel(messenger, CTRL_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val audioManager =
        activity.applicationContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val dsp = VisualizerDsp()
    private val measurementBuf = Visualizer.MeasurementPeakRms()
    private var measurementSupported: Boolean = false

    @Volatile
    private var eventSink: EventChannel.EventSink? = null
    @Volatile
    private var resetDspPending: Boolean = false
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

    private fun readStreamVolumeIndex(): Int? {
        return runCatching {
            audioManager?.getStreamVolume(AudioManager.STREAM_MUSIC)
        }.getOrNull()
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
            // MEASUREMENT_MODE_PEAK_RMS + translation-invariant AGC in VisualizerDsp.
            runCatching {
                v.scalingMode = Visualizer.SCALING_MODE_NORMALIZED
            }
            measurementSupported = runCatching {
                v.measurementMode = Visualizer.MEASUREMENT_MODE_PEAK_RMS
                v.measurementMode == Visualizer.MEASUREMENT_MODE_PEAK_RMS
            }.getOrDefault(false)

            readStreamVolumeIndex()?.let { dsp.seedStreamVolume(it) }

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

                        if (resetDspPending) {
                            resetDspPending = false
                            dsp.reset()
                        }

                        var mRms: Int? = null
                        var mPeak: Int? = null
                        if (measurementSupported && visualizer != null) {
                            val status = runCatching {
                                visualizer.getMeasurementPeakRms(measurementBuf)
                            }.getOrDefault(Visualizer.ERROR)
                            if (status == Visualizer.SUCCESS) {
                                mRms = measurementBuf.mRms
                                mPeak = measurementBuf.mPeak
                            }
                        }

                        val bands = dsp.processFrame(
                            waveform = waveform,
                            samplingRateMilliHz = samplingRate,
                            dtSec = dtSec,
                            nowMs = now,
                            measurementRmsMb = mRms,
                            measurementPeakMb = mPeak,
                            streamVolumeIndex = readStreamVolumeIndex(),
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
        resetDspPending = true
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
        resetDspPending = true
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
