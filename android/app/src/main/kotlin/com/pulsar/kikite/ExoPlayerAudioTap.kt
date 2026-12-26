package com.pulsar.kikite

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.net.Uri
import android.os.SystemClock
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.ForwardingAudioSink
import com.ryanheise.just_audio.KikiteAudioSinkHook
import java.nio.ByteBuffer
import java.util.concurrent.CopyOnWriteArrayList

/**
 * Wraps ExoPlayer's [AudioSink] to tap raw, pre-volume decoded PCM directly
 * into a speaker-time-synchronized [VisualizerPcmBuffer].
 *
 * Because this operates inside Media3's software audio pipeline before
 * `AudioTrack` / `AudioFlinger`:
 * - Immune to Android's `EffectVisualizer` / deep-buffer 2–3s stalls & drops
 * - Strictly invariant to phone/media output volume (full-precision linear PCM)
 * - Synced to exact speaker playback time via `AudioSink.getCurrentPositionUs()`
 * - Requires zero `RECORD_AUDIO` microphone permissions
 */
internal class VisualizerAudioSink(
    delegate: AudioSink,
) : ForwardingAudioSink(delegate) {

    private val pcmBuffer = VisualizerPcmBuffer()
    private val dspProcessor = KikiteDspAudioProcessor()
    private var isDspConfigured: Boolean = false
    private var pendingDspOutput: ByteBuffer? = null

    @Volatile
    var audioSessionId: Int = C.AUDIO_SESSION_ID_UNSET
        internal set

    @Volatile
    var isPlaying: Boolean = false
        private set

    @Volatile
    var lastActivityWallNs: Long = 0L
        private set

    private data class SpeakerClockSnapshot(
        val posUs: Long,
        val wallNs: Long,
    )

    companion object {
        private val UNSET_SPEAKER_CLOCK = SpeakerClockSnapshot(
            posUs = AudioSink.CURRENT_POSITION_NOT_SET,
            wallNs = 0L,
        )
    }

    @Volatile
    private var playbackSpeed: Float = 1.0f

    @Volatile
    private var speakerClock: SpeakerClockSnapshot = UNSET_SPEAKER_CLOCK

    private var sampleRateHz: Int = 48_000
    private var channelCount: Int = 2
    private var pcmEncoding: Int = Format.NO_VALUE
    private var bytesPerFrame: Int = 0
    private var isPcmConfigured: Boolean = false

    // Track in-flight partial ByteBuffer writes so each PCM frame is ingested
    // exactly once with its exact presentation timestamp.
    private var pendingBuffer: ByteBuffer? = null
    private var pendingRawPtsUs: Long = Long.MIN_VALUE
    private var pendingStartPos: Int = 0

    override fun configure(
        inputFormat: Format,
        specifiedBufferSize: Int,
        outputChannels: IntArray?,
    ) {
        super.configure(inputFormat, specifiedBufferSize, outputChannels)
        val enc = inputFormat.pcmEncoding
        val bps = VisualizerPcmBuffer.bytesPerSample(enc)
        val sr = inputFormat.sampleRate
        val ch = inputFormat.channelCount
        if (bps > 0 && sr > 0 && ch > 0) {
            sampleRateHz = sr
            channelCount = ch
            pcmEncoding = enc
            bytesPerFrame = bps * ch
            isPcmConfigured = true
            isDspConfigured = try {
                val configured = dspProcessor.configure(
                    AudioProcessor.AudioFormat(sr, ch, enc),
                )
                dspProcessor.flush()
                configured != AudioProcessor.AudioFormat.NOT_SET
            } catch (_: AudioProcessor.UnhandledAudioFormatException) {
                false
            }
        } else {
            pcmEncoding = Format.NO_VALUE
            bytesPerFrame = 0
            isPcmConfigured = false
            isDspConfigured = false
            dspProcessor.reset()
        }
        pendingBuffer = null
        pendingDspOutput = null
        pcmBuffer.clear()
        speakerClock = UNSET_SPEAKER_CLOCK
    }

    override fun handleBuffer(
        buffer: ByteBuffer,
        presentationTimeUs: Long,
        encodedAccessUnitCount: Int,
    ): Boolean {
        val posBefore = buffer.position()
        val isNewBuffer = (buffer !== pendingBuffer) ||
            (presentationTimeUs != pendingRawPtsUs) ||
            (posBefore < pendingStartPos)
        if (isNewBuffer) {
            pendingBuffer = buffer
            pendingRawPtsUs = presentationTimeUs
            pendingStartPos = posBefore
            pendingDspOutput = if (isDspConfigured && !dspProcessor.isBypassed() && buffer.hasRemaining()) {
                val slice = buffer.duplicate().order(buffer.order())
                dspProcessor.queueInput(slice)
                dspProcessor.getOutput()
            } else {
                null
            }
        }

        val activeBuffer = pendingDspOutput ?: buffer
        val activePosBefore = activeBuffer.position()
        val accepted = super.handleBuffer(activeBuffer, presentationTimeUs, encodedAccessUnitCount)
        val activePosAfter = activeBuffer.position()
        val consumedBytes = (activePosAfter - activePosBefore).coerceAtLeast(0)

        if (activeBuffer !== buffer && consumedBytes > 0) {
            val nextRawPos = (posBefore + consumedBytes).coerceAtMost(buffer.limit())
            buffer.position(nextRawPos)
        }

        if (consumedBytes > 0 && isPcmConfigured && bytesPerFrame > 0) {
            val offsetBytes = (posBefore - pendingStartPos).coerceAtLeast(0)
            val offsetFrames = offsetBytes / bytesPerFrame
            val slicePtsUs = if (pendingRawPtsUs != C.TIME_UNSET && pendingRawPtsUs >= 0L) {
                pendingRawPtsUs + ((offsetFrames.toDouble() * 1_000_000.0) / sampleRateHz).toLong()
            } else {
                -1L
            }
            pcmBuffer.writePcmSlice(
                buffer = activeBuffer,
                startPos = activePosBefore,
                endPos = activePosAfter,
                presentationTimeUs = slicePtsUs,
                sampleRateHz = sampleRateHz,
                channelCount = channelCount,
                pcmEncoding = pcmEncoding,
            )
            lastActivityWallNs = SystemClock.elapsedRealtimeNanos()
        }

        if (accepted) {
            pendingBuffer = null
            pendingDspOutput = null
        }
        return accepted
    }

    override fun getCurrentPositionUs(sourceEnded: Boolean): Long {
        val posUs = super.getCurrentPositionUs(sourceEnded)
        if (posUs != AudioSink.CURRENT_POSITION_NOT_SET && posUs >= 0L) {
            speakerClock = SpeakerClockSnapshot(
                posUs = posUs,
                wallNs = SystemClock.elapsedRealtimeNanos(),
            )
        }
        return posUs
    }

    override fun play() {
        isPlaying = true
        lastActivityWallNs = SystemClock.elapsedRealtimeNanos()
        super.play()
    }

    override fun pause() {
        isPlaying = false
        super.pause()
    }

    override fun handleDiscontinuity() {
        pendingBuffer = null
        pendingDspOutput = null
        if (isDspConfigured) {
            dspProcessor.flush()
        }
        super.handleDiscontinuity()
    }

    override fun setPlaybackParameters(playbackParameters: PlaybackParameters) {
        val spd = playbackParameters.speed
        if (spd.isFinite() && spd > 0f) {
            playbackSpeed = spd
        }
        super.setPlaybackParameters(playbackParameters)
    }

    override fun setAudioSessionId(audioSessionId: Int) {
        if (audioSessionId > 0) {
            this.audioSessionId = audioSessionId
        }
        super.setAudioSessionId(audioSessionId)
    }

    override fun flush() {
        pendingBuffer = null
        pendingDspOutput = null
        if (isDspConfigured) {
            dspProcessor.flush()
        }
        pcmBuffer.clear()
        speakerClock = UNSET_SPEAKER_CLOCK
        super.flush()
    }

    override fun reset() {
        isPlaying = false
        pendingBuffer = null
        pendingDspOutput = null
        isDspConfigured = false
        dspProcessor.reset()
        pcmBuffer.clear()
        speakerClock = UNSET_SPEAKER_CLOCK
        super.reset()
    }

    override fun release() {
        isPlaying = false
        pendingBuffer = null
        pendingDspOutput = null
        isDspConfigured = false
        dspProcessor.reset()
        pcmBuffer.clear()
        speakerClock = UNSET_SPEAKER_CLOCK
        KikiteAudioTap.unregister(this)
        super.release()
    }

    fun readSpeakerWindow(nowNs: Long, outSamples: FloatArray, count: Int): VisualizerPcmBuffer.ReadResult {
        val clock = speakerClock
        val basePosUs = clock.posUs
        val baseWallNs = clock.wallNs
        val targetPtsUs = if (basePosUs != AudioSink.CURRENT_POSITION_NOT_SET && baseWallNs > 0L) {
            if (isPlaying) {
                val elapsedUs = ((nowNs - baseWallNs).coerceIn(0L, 250_000_000L) / 1000.0) *
                    playbackSpeed.toDouble()
                basePosUs + elapsedUs.toLong()
            } else {
                basePosUs
            }
        } else {
            -1L
        }
        return pcmBuffer.readWindowAt(targetPtsUs, outSamples, count)
    }
}

/**
 * Process-wide registry connecting `just_audio`'s ExoPlayer [AudioSink]s to
 * [VisualizerPlugin].
 */
internal object KikiteAudioTap {

    private val sinks = CopyOnWriteArrayList<VisualizerAudioSink>()

    @Volatile
    private var installed: Boolean = false

    fun install() {
        if (installed) return
        synchronized(this) {
            if (installed) return
            KikiteAudioSinkHook.factory = KikiteAudioSinkHook.Factory { base ->
                val wrapped = VisualizerAudioSink(base)
                sinks.add(wrapped)
                wrapped
            }
            KikiteAudioSinkHook.sessionObserver = KikiteAudioSinkHook.SessionObserver { sink, sessionId ->
                if (sink is VisualizerAudioSink && sessionId > 0) {
                    sink.audioSessionId = sessionId
                }
            }
            installed = true
        }
    }

    fun unregister(sink: VisualizerAudioSink) {
        sinks.remove(sink)
    }

    /**
     * Returns true if any registered ExoPlayer [VisualizerAudioSink] is
     * currently actively playing audio (including headless Android Auto /
     * Bluetooth / widget sessions where [MainActivity] may not have received
     * a lifecycle channel update).
     */
    fun hasPlayingSink(): Boolean {
        for (sink in sinks) {
            if (sink.isPlaying) return true
        }
        return false
    }

    /**
     * Selects the best live [VisualizerAudioSink] to sample from:
     * 1. Playing sink matching [preferredSessionId]
     * 2. Most recently active playing sink (handles crossfade or early start)
     * 3. Any sink matching [preferredSessionId]
     */
    fun selectActiveSink(preferredSessionId: Int): VisualizerAudioSink? {
        var matchingAny: VisualizerAudioSink? = null
        var bestPlaying: VisualizerAudioSink? = null
        var bestPlayingActivity = Long.MIN_VALUE

        for (sink in sinks) {
            val matchesSession = preferredSessionId > 0 && sink.audioSessionId == preferredSessionId
            if (matchesSession && sink.isPlaying) {
                return sink
            }
            if (matchesSession && matchingAny == null) {
                matchingAny = sink
            }
            if (sink.isPlaying && sink.lastActivityWallNs >= bestPlayingActivity) {
                bestPlaying = sink
                bestPlayingActivity = sink.lastActivityWallNs
            }
        }
        return bestPlaying ?: matchingAny
    }
}

/**
 * Installs [KikiteAudioTap] automatically at process startup (before
 * `Application.onCreate`, `AudioService`, or `MainActivity`) so every
 * `just_audio` ExoPlayer instance — including background/Android Auto playback
 * — gets wrapped cleanly from frame 0.
 */
class KikiteAudioTapInitProvider : ContentProvider() {
    override fun onCreate(): Boolean {
        KikiteAudioTap.install()
        return true
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor? = null

    override fun getType(uri: Uri): String? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0
    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0
}
