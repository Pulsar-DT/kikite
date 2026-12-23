package com.pulsar.kikite

import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs
import kotlin.math.max

/**
 * Pure-Kotlin timestamped mono float PCM ring buffer for Android's ExoPlayer
 * [androidx.media3.exoplayer.audio.ForwardingAudioSink] tap.
 *
 * Stores ~2.7 seconds of decoded pre-volume PCM (`131,072` frames at 48 kHz)
 * indexed by Media3 presentation time (`presentationTimeUs`) so the 60 Hz
 * visualizer thread can extract the exact 1024-sample window currently leaving
 * the speaker/Bluetooth DAC (`AudioSink.getCurrentPositionUs()`), completely
 * bypassing `android.media.audiofx.Visualizer` and AudioFlinger deep-buffer
 * stalls.
 */
internal class VisualizerPcmBuffer {

    companion object {
        // Power-of-2 capacity (~2.73 s at 48 kHz, ~2.97 s at 44.1 kHz, ~1.36 s at 96 kHz).
        const val CAPACITY = 131_072
        private const val MASK = CAPACITY - 1

        // Reset ring anchor if incoming presentation time jumps by more than
        // 250 ms relative to the contiguous write head (seek / un-flushed discontinuity).
        private const val DISCONTINUITY_THRESHOLD_US = 250_000L

        // Match androidx.media3.common.C.ENCODING_PCM_* values so this class
        // stays pure-Kotlin and JVM-testable without Media3 runtime mocking.
        const val ENCODING_PCM_16BIT = 2
        const val ENCODING_PCM_8BIT = 3
        const val ENCODING_PCM_FLOAT = 4
        const val ENCODING_PCM_24BIT = 21
        const val ENCODING_PCM_32BIT = 22
        const val ENCODING_PCM_16BIT_BIG_ENDIAN = 268435456
        const val ENCODING_PCM_24BIT_BIG_ENDIAN = 1342177280
        const val ENCODING_PCM_32BIT_BIG_ENDIAN = 1610612736

        fun bytesPerSample(pcmEncoding: Int): Int = when (pcmEncoding) {
            ENCODING_PCM_8BIT -> 1
            ENCODING_PCM_16BIT, ENCODING_PCM_16BIT_BIG_ENDIAN -> 2
            ENCODING_PCM_24BIT, ENCODING_PCM_24BIT_BIG_ENDIAN -> 3
            ENCODING_PCM_32BIT, ENCODING_PCM_32BIT_BIG_ENDIAN, ENCODING_PCM_FLOAT -> 4
            else -> 0
        }
    }

    data class ReadResult(
        val hasData: Boolean,
        val sampleRateHz: Int,
        val windowEndFrame: Long,
    )

    private val lock = Any()
    private val ring = FloatArray(CAPACITY)
    private var writeTotalFrames: Long = 0L
    private var sampleRateHz: Int = 48_000
    private var anchorPtsUs: Long = Long.MIN_VALUE
    private var anchorFrameIndex: Long = 0L

    fun clear() {
        synchronized(lock) {
            writeTotalFrames = 0L
            anchorPtsUs = Long.MIN_VALUE
            anchorFrameIndex = 0L
        }
    }

    /**
     * Ingests raw PCM bytes `[startPos, endPos)` from [buffer] without mutating
     * [buffer]'s `position`, `limit`, or `order`.
     *
     * @return number of mono frames appended, or `0` if unsupported/empty.
     */
    fun writePcmSlice(
        buffer: ByteBuffer,
        startPos: Int,
        endPos: Int,
        presentationTimeUs: Long,
        sampleRateHz: Int,
        channelCount: Int,
        pcmEncoding: Int,
    ): Int {
        if (sampleRateHz <= 0 || channelCount <= 0 || endPos <= startPos) return 0
        val bps = bytesPerSample(pcmEncoding)
        if (bps <= 0) return 0
        val bytesPerFrame = bps * channelCount
        val availableBytes = endPos - startPos
        val frameCount = availableBytes / bytesPerFrame
        if (frameCount <= 0) return 0

        val invChannels = 1.0f / channelCount.toFloat()
        val isLittleEndian = buffer.order() == ByteOrder.LITTLE_ENDIAN

        synchronized(lock) {
            if (this.sampleRateHz != sampleRateHz) {
                this.sampleRateHz = sampleRateHz
                writeTotalFrames = 0L
                anchorPtsUs = Long.MIN_VALUE
                anchorFrameIndex = 0L
            } else if (writeTotalFrames > 0L && anchorPtsUs != Long.MIN_VALUE && presentationTimeUs >= 0L) {
                val expectedPtsUs = anchorPtsUs +
                    (((writeTotalFrames - anchorFrameIndex).toDouble() * 1_000_000.0) / sampleRateHz).toLong()
                if (abs(presentationTimeUs - expectedPtsUs) > DISCONTINUITY_THRESHOLD_US) {
                    writeTotalFrames = 0L
                    anchorPtsUs = Long.MIN_VALUE
                    anchorFrameIndex = 0L
                }
            }

            var writeIdx = writeTotalFrames
            var byteOffset = startPos

            when (pcmEncoding) {
                ENCODING_PCM_16BIT -> {
                    for (f in 0 until frameCount) {
                        var sum = 0.0f
                        for (ch in 0 until channelCount) {
                            val s = if (isLittleEndian) {
                                buffer.getShort(byteOffset).toInt()
                            } else {
                                val lo = buffer.get(byteOffset).toInt() and 0xFF
                                val hi = buffer.get(byteOffset + 1).toInt()
                                (hi shl 8) or lo
                            }
                            sum += s * (1.0f / 32768.0f)
                            byteOffset += 2
                        }
                        ring[(writeIdx and MASK.toLong()).toInt()] = sum * invChannels
                        writeIdx++
                    }
                }

                ENCODING_PCM_16BIT_BIG_ENDIAN -> {
                    for (f in 0 until frameCount) {
                        var sum = 0.0f
                        for (ch in 0 until channelCount) {
                            val hi = buffer.get(byteOffset).toInt()
                            val lo = buffer.get(byteOffset + 1).toInt() and 0xFF
                            val s = (hi shl 8) or lo
                            sum += s * (1.0f / 32768.0f)
                            byteOffset += 2
                        }
                        ring[(writeIdx and MASK.toLong()).toInt()] = sum * invChannels
                        writeIdx++
                    }
                }

                ENCODING_PCM_FLOAT -> {
                    for (f in 0 until frameCount) {
                        var sum = 0.0f
                        for (ch in 0 until channelCount) {
                            val v = if (isLittleEndian) {
                                buffer.getFloat(byteOffset)
                            } else {
                                val b0 = buffer.get(byteOffset).toInt() and 0xFF
                                val b1 = buffer.get(byteOffset + 1).toInt() and 0xFF
                                val b2 = buffer.get(byteOffset + 2).toInt() and 0xFF
                                val b3 = buffer.get(byteOffset + 3).toInt() and 0xFF
                                java.lang.Float.intBitsToFloat((b3 shl 24) or (b2 shl 16) or (b1 shl 8) or b0)
                            }
                            if (v.isFinite()) sum += v
                            byteOffset += 4
                        }
                        ring[(writeIdx and MASK.toLong()).toInt()] = sum * invChannels
                        writeIdx++
                    }
                }

                ENCODING_PCM_24BIT -> {
                    for (f in 0 until frameCount) {
                        var sum = 0.0f
                        for (ch in 0 until channelCount) {
                            val b0 = buffer.get(byteOffset).toInt() and 0xFF
                            val b1 = buffer.get(byteOffset + 1).toInt() and 0xFF
                            val b2 = buffer.get(byteOffset + 2).toInt()
                            val s = (b2 shl 16) or (b1 shl 8) or b0
                            sum += s * (1.0f / 8388608.0f)
                            byteOffset += 3
                        }
                        ring[(writeIdx and MASK.toLong()).toInt()] = sum * invChannels
                        writeIdx++
                    }
                }

                ENCODING_PCM_24BIT_BIG_ENDIAN -> {
                    for (f in 0 until frameCount) {
                        var sum = 0.0f
                        for (ch in 0 until channelCount) {
                            val b0 = buffer.get(byteOffset).toInt()
                            val b1 = buffer.get(byteOffset + 1).toInt() and 0xFF
                            val b2 = buffer.get(byteOffset + 2).toInt() and 0xFF
                            val s = (b0 shl 16) or (b1 shl 8) or b2
                            sum += s * (1.0f / 8388608.0f)
                            byteOffset += 3
                        }
                        ring[(writeIdx and MASK.toLong()).toInt()] = sum * invChannels
                        writeIdx++
                    }
                }

                ENCODING_PCM_32BIT -> {
                    for (f in 0 until frameCount) {
                        var sum = 0.0f
                        for (ch in 0 until channelCount) {
                            val s = if (isLittleEndian) {
                                buffer.getInt(byteOffset)
                            } else {
                                val b0 = buffer.get(byteOffset).toInt() and 0xFF
                                val b1 = buffer.get(byteOffset + 1).toInt() and 0xFF
                                val b2 = buffer.get(byteOffset + 2).toInt() and 0xFF
                                val b3 = buffer.get(byteOffset + 3).toInt()
                                (b3 shl 24) or (b2 shl 16) or (b1 shl 8) or b0
                            }
                            sum += s * (1.0f / 2147483648.0f)
                            byteOffset += 4
                        }
                        ring[(writeIdx and MASK.toLong()).toInt()] = sum * invChannels
                        writeIdx++
                    }
                }

                ENCODING_PCM_32BIT_BIG_ENDIAN -> {
                    for (f in 0 until frameCount) {
                        var sum = 0.0f
                        for (ch in 0 until channelCount) {
                            val b0 = buffer.get(byteOffset).toInt()
                            val b1 = buffer.get(byteOffset + 1).toInt() and 0xFF
                            val b2 = buffer.get(byteOffset + 2).toInt() and 0xFF
                            val b3 = buffer.get(byteOffset + 3).toInt() and 0xFF
                            val s = (b0 shl 24) or (b1 shl 16) or (b2 shl 8) or b3
                            sum += s * (1.0f / 2147483648.0f)
                            byteOffset += 4
                        }
                        ring[(writeIdx and MASK.toLong()).toInt()] = sum * invChannels
                        writeIdx++
                    }
                }

                ENCODING_PCM_8BIT -> {
                    for (f in 0 until frameCount) {
                        var sum = 0.0f
                        for (ch in 0 until channelCount) {
                            val u = buffer.get(byteOffset).toInt() and 0xFF
                            sum += (u - 128) * (1.0f / 128.0f)
                            byteOffset += 1
                        }
                        ring[(writeIdx and MASK.toLong()).toInt()] = sum * invChannels
                        writeIdx++
                    }
                }
            }

            writeTotalFrames = writeIdx
            if (presentationTimeUs >= 0L) {
                anchorPtsUs = presentationTimeUs +
                    ((frameCount.toDouble() * 1_000_000.0) / sampleRateHz).toLong()
                anchorFrameIndex = writeTotalFrames
            }
        }
        return frameCount
    }

    /**
     * Copies the [count]-sample window ending at [targetPtsUs] (or the latest
     * buffered window if [targetPtsUs] is negative / unset) into [outSamples].
     */
    fun readWindowAt(targetPtsUs: Long, outSamples: FloatArray, count: Int): ReadResult {
        if (count <= 0 || count > outSamples.size || count > CAPACITY) {
            return ReadResult(hasData = false, sampleRateHz = sampleRateHz, windowEndFrame = 0L)
        }
        synchronized(lock) {
            val latestFrame = writeTotalFrames
            val oldestFrame = max(0L, latestFrame - CAPACITY.toLong())
            if (latestFrame - oldestFrame < count.toLong()) {
                return ReadResult(hasData = false, sampleRateHz = sampleRateHz, windowEndFrame = 0L)
            }

            val endFrame = if (targetPtsUs >= 0L && anchorPtsUs != Long.MIN_VALUE) {
                val deltaUs = targetPtsUs - anchorPtsUs
                val estimated = anchorFrameIndex +
                    ((deltaUs.toDouble() * sampleRateHz.toDouble()) / 1_000_000.0).toLong()
                estimated.coerceIn(oldestFrame + count.toLong(), latestFrame)
            } else {
                latestFrame
            }

            val startFrame = endFrame - count.toLong()
            for (i in 0 until count) {
                outSamples[i] = ring[((startFrame + i.toLong()) and MASK.toLong()).toInt()]
            }
            return ReadResult(
                hasData = true,
                sampleRateHz = sampleRateHz,
                windowEndFrame = endFrame,
            )
        }
    }
}
