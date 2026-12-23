package com.pulsar.kikite

import android.Manifest
import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.audiofx.Visualizer
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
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
        private const val POLL_INTERVAL_MS = 16L
        private const val VOLUME_FALLBACK_REFRESH_MS = 500L
        private const val VOLUME_CHANGED_ACTION = "android.media.VOLUME_CHANGED_ACTION"
        private const val RECOVERY_ERROR_THRESHOLD = 30
        private const val RECOVERY_COOLDOWN_MS = 2000L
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

    private val visualizerLock = Any()
    private var pollThread: HandlerThread? = null
    private var pollHandler: Handler? = null
    private var waveformBuf = ByteArray(1024)
    private var lastWaveformBuf = ByteArray(1024)
    private var hasLastWaveform: Boolean = false
    private var consecutiveErrorCount: Int = 0
    private var lastRecoveryAttemptMs: Long = 0L
    @Volatile
    private var cachedStreamVolumeIndex: Int = -1
    @Volatile
    private var lastVolumeRefreshMs: Long = 0L
    private var volumeReceiverRegistered: Boolean = false
    @Volatile
    private var pollActive: Boolean = false
    @Volatile
    private var cachedSamplingRateMilliHz: Int = 48000000

    private val volumeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            refreshStreamVolumeIndex(force = true)
        }
    }

    @Volatile
    private var eventSink: EventChannel.EventSink? = null
    @Volatile
    private var resetDspPending: Boolean = false
    @Volatile
    private var visualizer: Visualizer? = null
    private var activeSessionId: Int = -1
    private var pendingSessionId: Int = -1
    private var permissionRequestedOnce: Boolean = false
    private var pendingPermissionResult: MethodChannel.Result? = null
    @Volatile
    private var lastEmitMs: Long = 0L

    private val pollRunnable = object : Runnable {
        override fun run() {
            if (!pollActive) return
            val tickStartMs = SystemClock.elapsedRealtime()
            val sink = eventSink
            if (sink != null) {
                val now = tickStartMs
                val elapsedMs = if (lastEmitMs > 0L) now - lastEmitMs else POLL_INTERVAL_MS
                var status = Visualizer.ERROR
                var mRms: Int? = null
                var mPeak: Int? = null
                synchronized(visualizerLock) {
                    val v = visualizer
                    if (v != null && pollActive) {
                        status = runCatching {
                            v.getWaveForm(waveformBuf)
                        }.getOrDefault(Visualizer.ERROR)
                        if (status == Visualizer.SUCCESS && measurementSupported) {
                            val mStatus = runCatching {
                                v.getMeasurementPeakRms(measurementBuf)
                            }.getOrDefault(Visualizer.ERROR)
                            if (mStatus == Visualizer.SUCCESS) {
                                mRms = measurementBuf.mRms
                                mPeak = measurementBuf.mPeak
                            }
                        } else if (status != Visualizer.SUCCESS) {
                            consecutiveErrorCount++
                            if (consecutiveErrorCount >= RECOVERY_ERROR_THRESHOLD &&
                                now - lastRecoveryAttemptMs >= RECOVERY_COOLDOWN_MS
                            ) {
                                lastRecoveryAttemptMs = now
                                consecutiveErrorCount = 0
                                runCatching {
                                    v.enabled = false
                                    v.enabled = true
                                }
                            }
                        }
                    }
                }
                if (status == Visualizer.SUCCESS) {
                    consecutiveErrorCount = 0
                    lastEmitMs = now
                    val dtSec = (elapsedMs / 1000.0).coerceIn(0.010, 0.12)
                    if (resetDspPending) {
                        resetDspPending = false
                        hasLastWaveform = false
                        dsp.reset()
                    }
                    // Detect byte-for-byte identical stale buffers returned by
                    // EffectVisualizer while AudioFlinger's deep-buffer thread
                    // sleeps between refills (deltaMs >= mLatency).
                    val isStaleRepeat = hasLastWaveform &&
                        lastWaveformBuf.size == waveformBuf.size &&
                        waveformBuf.contentEquals(lastWaveformBuf)
                    val bands = if (isStaleRepeat) {
                        dsp.processStaleFrame(dtSec = dtSec, nowMs = now)
                    } else {
                        if (lastWaveformBuf.size != waveformBuf.size) {
                            lastWaveformBuf = waveformBuf.copyOf()
                        } else {
                            System.arraycopy(waveformBuf, 0, lastWaveformBuf, 0, waveformBuf.size)
                        }
                        hasLastWaveform = true
                        dsp.processFrame(
                            waveform = waveformBuf,
                            samplingRateMilliHz = cachedSamplingRateMilliHz,
                            dtSec = dtSec,
                            nowMs = now,
                            measurementRmsMb = mRms,
                            measurementPeakMb = mPeak,
                            streamVolumeIndex = readCachedStreamVolumeIndex(now),
                        )
                    }
                    mainHandler.post {
                        eventSink?.let { currentSink ->
                            if (currentSink === sink && pollActive) {
                                currentSink.success(bands)
                            }
                        }
                    }
                } else if (lastEmitMs > 0L && now - lastEmitMs >= POLL_INTERVAL_MS * 2) {
                    lastEmitMs = now
                    val dtSec = (elapsedMs / 1000.0).coerceIn(0.010, 0.12)
                    val bands = dsp.processStaleFrame(dtSec = dtSec, nowMs = now)
                    mainHandler.post {
                        eventSink?.let { currentSink ->
                            if (currentSink === sink && pollActive) {
                                currentSink.success(bands)
                            }
                        }
                    }
                }
            }
            if (pollActive) {
                val workMs = SystemClock.elapsedRealtime() - tickStartMs
                val delayMs = (POLL_INTERVAL_MS - workMs).coerceAtLeast(4L)
                pollHandler?.postDelayed(this, delayMs)
            }
        }
    }

    private fun startPolling() {
        val thread = pollThread ?: HandlerThread("KikiteVisualizerPoll").also {
            it.start()
            pollThread = it
            pollHandler = Handler(it.looper)
        }
        val handler = pollHandler ?: Handler(thread.looper).also { pollHandler = it }
        pollActive = true
        handler.removeCallbacks(pollRunnable)
        handler.post(pollRunnable)
    }

    private fun stopPolling() {
        pollActive = false
        pollHandler?.removeCallbacks(pollRunnable)
    }

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
        registerVolumeReceiver()
    }

    private fun registerVolumeReceiver() {
        if (volumeReceiverRegistered) return
        runCatching {
            val filter = IntentFilter(VOLUME_CHANGED_ACTION)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                activity.applicationContext.registerReceiver(
                    volumeReceiver,
                    filter,
                    Context.RECEIVER_NOT_EXPORTED,
                )
            } else {
                activity.applicationContext.registerReceiver(volumeReceiver, filter)
            }
            volumeReceiverRegistered = true
        }
    }

    private fun unregisterVolumeReceiver() {
        if (!volumeReceiverRegistered) return
        volumeReceiverRegistered = false
        runCatching {
            activity.applicationContext.unregisterReceiver(volumeReceiver)
        }
    }

    private fun refreshStreamVolumeIndex(force: Boolean): Int? {
        val now = SystemClock.elapsedRealtime()
        if (!force && cachedStreamVolumeIndex >= 0 &&
            now - lastVolumeRefreshMs < VOLUME_FALLBACK_REFRESH_MS
        ) {
            return cachedStreamVolumeIndex
        }
        val idx = runCatching {
            audioManager?.getStreamVolume(AudioManager.STREAM_MUSIC)
        }.getOrNull()
        if (idx != null && idx >= 0) {
            cachedStreamVolumeIndex = idx
            lastVolumeRefreshMs = now
            return idx
        }
        return if (cachedStreamVolumeIndex >= 0) cachedStreamVolumeIndex else null
    }

    private fun readCachedStreamVolumeIndex(nowMs: Long): Int? {
        if (cachedStreamVolumeIndex >= 0 &&
            nowMs - lastVolumeRefreshMs < VOLUME_FALLBACK_REFRESH_MS
        ) {
            return cachedStreamVolumeIndex
        }
        return refreshStreamVolumeIndex(force = true)
    }

    private fun readStreamVolumeIndex(): Int? = refreshStreamVolumeIndex(force = true)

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
            if (waveformBuf.size != captureSize) {
                waveformBuf = ByteArray(captureSize)
            }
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

            v.enabled = true
            cachedSamplingRateMilliHz = runCatching {
                val sr = v.samplingRate
                if (sr > 0) sr else 48000000
            }.getOrDefault(48000000)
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
                if (!current.enabled) {
                    current.enabled = true
                }
                startPolling()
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
            startPolling()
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
        stopPolling()
        resetDspPending = true
        hasLastWaveform = false
        consecutiveErrorCount = 0
        synchronized(visualizerLock) {
            val v = visualizer ?: return
            try {
                if (v.enabled) {
                    v.enabled = false
                }
            } catch (e: RuntimeException) {
                Log.w(TAG, "Failed to pause Visualizer($activeSessionId): ${e.message}")
                stopVisualizerLocked()
            }
        }
    }

    private fun stopVisualizer() {
        stopPolling()
        resetDspPending = true
        hasLastWaveform = false
        consecutiveErrorCount = 0
        lastEmitMs = 0L
        synchronized(visualizerLock) {
            stopVisualizerLocked()
        }
    }

    private fun stopVisualizerLocked() {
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
        unregisterVolumeReceiver()
        pollThread?.quitSafely()
        pollThread = null
        pollHandler = null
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
