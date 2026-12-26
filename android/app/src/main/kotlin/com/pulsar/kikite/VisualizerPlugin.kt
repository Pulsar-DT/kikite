package com.pulsar.kikite

import android.app.Activity
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.SystemClock
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Native Android real-time FFT audio visualizer backed directly by ExoPlayer's
 * pre-volume PCM stream ([KikiteAudioTap] / [VisualizerAudioSink]) and
 * [VisualizerDsp].
 *
 * Exposes:
 * - `MethodChannel("kikite/visualizer_ctrl")` with `start(sessionId)` / `pause()` /
 *   `stop()` / `hasPermission()` / `requestPermission()`
 * - `EventChannel("kikite/visualizer")` streaming 64 log-spaced bands (`0.0..1.0`)
 *
 * Because PCM is tapped directly from Media3's [androidx.media3.exoplayer.audio.AudioSink]
 * and indexed by exact speaker playback time (`AudioSink.getCurrentPositionUs()`):
 * - No `RECORD_AUDIO` microphone permission is required
 * - Strictly invariant to output volume (full-precision linear PCM)
 * - Immune to Android's legacy `android.media.audiofx.Visualizer` / AudioFlinger
 *   deep-buffer 2–3s stalls and dropouts
 */
class VisualizerPlugin(
    @Suppress("UNUSED_PARAMETER") activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler {

    companion object {
        private const val CTRL_CHANNEL = "kikite/visualizer_ctrl"
        private const val EVENT_CHANNEL = "kikite/visualizer"
        private const val POLL_INTERVAL_MS = 16L
        private const val FFT_SIZE = 1024
        private const val STALL_DECAY_THRESHOLD_MS = 120L
        const val REQ_RECORD_AUDIO = 4104
    }

    private val methodChannel = MethodChannel(messenger, CTRL_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val dsp = VisualizerDsp()

    private var pollThread: HandlerThread? = null
    private var pollHandler: Handler? = null
    private val pcmScratch = FloatArray(FFT_SIZE)

    @Volatile
    private var pollActive: Boolean = false

    @Volatile
    private var userRequestedStart: Boolean = false

    @Volatile
    private var hostStopped: Boolean = false

    @Volatile
    private var disposed: Boolean = false

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    @Volatile
    private var resetDspPending: Boolean = false

    @Volatile
    private var activeSessionId: Int = -1

    @Volatile
    private var lastEmitMs: Long = 0L

    private var lastWindowEndFrame: Long = -1L
    private var lastFrameAdvanceMs: Long = 0L

    private val pollRunnable = object : Runnable {
        override fun run() {
            if (!pollActive) return
            val tickStartMs = SystemClock.elapsedRealtime()
            val sink = eventSink
            if (sink != null) {
                val nowMs = tickStartMs
                val nowNs = SystemClock.elapsedRealtimeNanos()
                val elapsedMs = if (lastEmitMs > 0L) nowMs - lastEmitMs else POLL_INTERVAL_MS
                lastEmitMs = nowMs
                val dtSec = (elapsedMs / 1000.0).coerceIn(0.010, 0.12)

                if (resetDspPending) {
                    resetDspPending = false
                    lastWindowEndFrame = -1L
                    lastFrameAdvanceMs = 0L
                    dsp.reset()
                }

                val audioSink = KikiteAudioTap.selectActiveSink(activeSessionId)
                val bands: List<Double> = if (audioSink != null && audioSink.isPlaying) {
                    val read = audioSink.readSpeakerWindow(nowNs, pcmScratch, FFT_SIZE)
                    if (read.hasData) {
                        val advanced = read.windowEndFrame != lastWindowEndFrame
                        if (advanced) {
                            lastWindowEndFrame = read.windowEndFrame
                            lastFrameAdvanceMs = nowMs
                        }
                        val stalledMs = if (lastFrameAdvanceMs > 0L) nowMs - lastFrameAdvanceMs else 0L
                        if (!advanced && stalledMs >= STALL_DECAY_THRESHOLD_MS) {
                            dsp.processStaleFrame(dtSec = dtSec, nowMs = nowMs)
                        } else {
                            dsp.processPcmFrame(
                                samples = pcmScratch,
                                sampleRateHz = read.sampleRateHz,
                                dtSec = dtSec,
                                nowMs = nowMs,
                                sampleCount = FFT_SIZE,
                            )
                        }
                    } else {
                        dsp.processStaleFrame(dtSec = dtSec, nowMs = nowMs)
                    }
                } else {
                    lastWindowEndFrame = -1L
                    lastFrameAdvanceMs = 0L
                    dsp.processStaleFrame(dtSec = dtSec, nowMs = nowMs)
                }

                mainHandler.post {
                    eventSink?.let { currentSink ->
                        if (currentSink === sink && pollActive) {
                            currentSink.success(bands)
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

    init {
        KikiteAudioTap.install()
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
        // Notify an already-running Dart isolate (e.g., MainActivity reopened
        // onto a surviving cached FlutterEngine while audio is playing) so it
        // cleanly re-subscribes to the EventChannel and restarts polling.
        mainHandler.post {
            if (!disposed) {
                runCatching { methodChannel.invokeMethod("reattach", null) }
            }
        }
    }

    fun onHostStart() {
        if (disposed) return
        hostStopped = false
        if (userRequestedStart && !pollActive) {
            startPolling()
        }
    }

    fun onHostStop() {
        if (disposed) return
        hostStopped = true
        stopPolling()
        lastEmitMs = 0L
        resetDspPending = true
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

    fun onRequestPermissionsResult(
        @Suppress("UNUSED_PARAMETER") requestCode: Int,
        @Suppress("UNUSED_PARAMETER") grantResults: IntArray,
    ) {
        // No RECORD_AUDIO permission required when tapping ExoPlayer PCM directly.
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasPermission", "requestPermission" -> result.success(true)
            "start" -> {
                val sessionId = call.argument<Int>("sessionId") ?: 0
                if (sessionId > 0) {
                    activeSessionId = sessionId
                }
                userRequestedStart = true
                if (!hostStopped) {
                    startPolling()
                }
                result.success("ok")
            }
            "pause" -> {
                pauseVisualizer()
                result.success(null)
            }
            "stop" -> {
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

    private fun pauseVisualizer() {
        userRequestedStart = false
        stopPolling()
        lastEmitMs = 0L
        resetDspPending = true
    }

    private fun stopVisualizer() {
        userRequestedStart = false
        stopPolling()
        activeSessionId = -1
        lastEmitMs = 0L
        resetDspPending = true
    }

    fun dispose(clearChannelHandlers: Boolean = true) {
        disposed = true
        stopVisualizer()
        pollThread?.quitSafely()
        pollThread = null
        pollHandler = null
        val sinkToEnd = eventSink
        eventSink = null
        if (clearChannelHandlers && sinkToEnd != null) {
            mainHandler.post {
                runCatching { sinkToEnd.endOfStream() }
            }
        }
        if (clearChannelHandlers) {
            methodChannel.setMethodCallHandler(null)
            eventChannel.setStreamHandler(null)
        }
    }
}
