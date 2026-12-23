package com.pulsar.kikite

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.roundToInt
import kotlin.math.sin

class VisualizerPcmBufferTest {

    @Test
    fun readsExactSpeakerAlignedWindowDespiteAudioTrackLead() {
        val sr = 48_000
        val buf = VisualizerPcmBuffer()

        // Feed 1.0 second of stereo 16-bit PCM where:
        // - 0.00s..0.50s is a 100 Hz bass tone
        // - 0.50s..1.00s is a 4000 Hz treble tone
        val totalFrames = sr
        val bb = ByteBuffer.allocate(totalFrames * 4).order(ByteOrder.LITTLE_ENDIAN)
        for (i in 0 until totalFrames) {
            val t = i.toDouble() / sr
            val freq = if (i < sr / 2) 100.0 else 4000.0
            val sample = (0.5 * sin(2.0 * PI * freq * t) * 32767.0).roundToInt().toShort()
            bb.putShort(sample)
            bb.putShort(sample)
        }
        bb.flip()

        // Feed in 10 ms chunks (480 frames each), matching MediaCodec output cadence.
        val chunkFrames = 480
        val chunkBytes = chunkFrames * 4
        var offset = 0
        var frameCursor = 0L
        while (offset < bb.limit()) {
            val end = (offset + chunkBytes).coerceAtMost(bb.limit())
            val ptsUs = (frameCursor * 1_000_000L) / sr
            val written = buf.writePcmSlice(
                buffer = bb,
                startPos = offset,
                endPos = end,
                presentationTimeUs = ptsUs,
                sampleRateHz = sr,
                channelCount = 2,
                pcmEncoding = VisualizerPcmBuffer.ENCODING_PCM_16BIT,
            )
            assertEquals((end - offset) / 4, written)
            offset = end
            frameCursor += written
        }

        // ByteBuffer position/limit must never be mutated by writePcmSlice.
        assertEquals(0, bb.position())
        assertEquals(totalFrames * 4, bb.limit())

        // Simulate speaker at t = 0.25s while decoder has already buffered through 1.00s.
        val out = FloatArray(1024)
        val bassRead = buf.readWindowAt(targetPtsUs = 250_000L, outSamples = out, count = 1024)
        assertTrue(bassRead.hasData)
        assertEquals(sr, bassRead.sampleRateHz)

        val dspBass = VisualizerDsp()
        val bassBands = dspBass.processPcmFrame(out, sr, dtSec = 0.016, nowMs = 1000L)
        val bassPeakIdx = bassBands.indices.maxByOrNull { bassBands[it] } ?: -1
        assertTrue(
            "Expected bass peak in low bands at speaker t=0.25s, got index=$bassPeakIdx",
            bassPeakIdx in 0..16,
        )

        // Now advance speaker to t = 0.75s (inside the 4000 Hz treble region).
        val trebleRead = buf.readWindowAt(targetPtsUs = 750_000L, outSamples = out, count = 1024)
        assertTrue(trebleRead.hasData)
        assertTrue(trebleRead.windowEndFrame > bassRead.windowEndFrame)

        val dspTreble = VisualizerDsp()
        val trebleBands = dspTreble.processPcmFrame(out, sr, dtSec = 0.016, nowMs = 1500L)
        val treblePeakIdx = trebleBands.indices.maxByOrNull { trebleBands[it] } ?: -1
        assertTrue(
            "Expected treble peak in high bands at speaker t=0.75s, got index=$treblePeakIdx",
            treblePeakIdx in 36..58,
        )
    }

    @Test
    fun supportsFloatAnd24BitAnd32BitPcmAndDownmixesStereoToMono() {
        val sr = 48_000
        val count = 1024

        // 1. Float stereo: L = +0.8, R = +0.2 -> mono = +0.5
        val floatBuf = VisualizerPcmBuffer()
        val fbb = ByteBuffer.allocate(count * 8).order(ByteOrder.LITTLE_ENDIAN)
        repeat(count) {
            fbb.putFloat(0.8f)
            fbb.putFloat(0.2f)
        }
        fbb.flip()
        assertEquals(
            count,
            floatBuf.writePcmSlice(
                fbb, 0, fbb.limit(), 0L, sr, 2, VisualizerPcmBuffer.ENCODING_PCM_FLOAT,
            ),
        )
        val out = FloatArray(count)
        assertTrue(floatBuf.readWindowAt(-1L, out, count).hasData)
        assertEquals(0.5f, out[512], 1e-5f)

        // 2. 24-bit LE mono: +0.5 full scale (~4194304 = 0x400000)
        val pcm24Buf = VisualizerPcmBuffer()
        val b24 = ByteBuffer.allocate(count * 3).order(ByteOrder.LITTLE_ENDIAN)
        repeat(count) {
            b24.put(0x00)
            b24.put(0x00)
            b24.put(0x40)
        }
        b24.flip()
        assertEquals(
            count,
            pcm24Buf.writePcmSlice(
                b24, 0, b24.limit(), 0L, sr, 1, VisualizerPcmBuffer.ENCODING_PCM_24BIT,
            ),
        )
        assertTrue(pcm24Buf.readWindowAt(-1L, out, count).hasData)
        assertEquals(0.5f, out[512], 1e-4f)

        // 3. 32-bit LE mono: -0.5 full scale (-1073741824)
        val pcm32Buf = VisualizerPcmBuffer()
        val b32 = ByteBuffer.allocate(count * 4).order(ByteOrder.LITTLE_ENDIAN)
        repeat(count) {
            b32.putInt(-1_073_741_824)
        }
        b32.flip()
        assertEquals(
            count,
            pcm32Buf.writePcmSlice(
                b32, 0, b32.limit(), 0L, sr, 1, VisualizerPcmBuffer.ENCODING_PCM_32BIT,
            ),
        )
        assertTrue(pcm32Buf.readWindowAt(-1L, out, count).hasData)
        assertEquals(-0.5f, out[512], 1e-5f)
    }

    @Test
    fun discontinuityResetsRingCleanlyAndContinuousPlaybackNeverDrops() {
        val sr = 48_000
        val buf = VisualizerPcmBuffer()
        val dsp = VisualizerDsp()

        // Simulate 10 full seconds of continuous playback (600+ visualizer frames)
        // to verify zero periodic 2–3s drops or ring-buffer wraparound glitches.
        val chunkFrames = 960 // 20 ms
        val chunkBb = ByteBuffer.allocate(chunkFrames * 4).order(ByteOrder.LITTLE_ENDIAN)
        val out = FloatArray(1024)
        var writtenFrames = 0L
        var minPeakAfterWarmup = 1.0

        for (step in 0 until 500) { // 500 * 20 ms = 10 seconds
            chunkBb.clear()
            for (i in 0 until chunkFrames) {
                val t = (writtenFrames + i).toDouble() / sr
                val s = (
                    (0.4 * sin(2.0 * PI * 110.0 * t) +
                        0.3 * sin(2.0 * PI * 880.0 * t) +
                        0.2 * sin(2.0 * PI * 3200.0 * t)) * 32767.0
                    ).roundToInt().toShort()
                chunkBb.putShort(s)
                chunkBb.putShort(s)
            }
            chunkBb.flip()
            val chunkPtsUs = (writtenFrames * 1_000_000L) / sr
            buf.writePcmSlice(
                chunkBb, 0, chunkBb.limit(), chunkPtsUs, sr, 2,
                VisualizerPcmBuffer.ENCODING_PCM_16BIT,
            )
            writtenFrames += chunkFrames

            // Speaker trails decoder by 300 ms (typical deep-buffer / Bluetooth lead).
            val speakerPtsUs = ((writtenFrames * 1_000_000L) / sr) - 300_000L
            if (speakerPtsUs >= 50_000L) {
                val read = buf.readWindowAt(speakerPtsUs, out, 1024)
                assertTrue(read.hasData)
                val bands = dsp.processPcmFrame(out, sr, dtSec = 0.02, nowMs = 1000L + step * 20L)
                val peak = bands.maxOrNull() ?: 0.0
                if (step > 25) {
                    if (peak < minPeakAfterWarmup) minPeakAfterWarmup = peak
                }
            }
        }

        assertTrue(
            "Visualizer must stay lively across 10s of wraparound playback (minPeak=$minPeakAfterWarmup)",
            minPeakAfterWarmup > 0.70,
        )

        // Simulate a seek jump forward by 30 seconds -> buffer resets cleanly.
        val jumpPtsUs = 40_000_000L
        buf.writePcmSlice(
            chunkBb, 0, chunkBb.limit(), jumpPtsUs, sr, 2,
            VisualizerPcmBuffer.ENCODING_PCM_16BIT,
        )
        // Only 960 frames (< 1024) exist after reset until next chunk arrives.
        assertFalse(buf.readWindowAt(jumpPtsUs, out, 1024).hasData)
        buf.writePcmSlice(
            chunkBb, 0, chunkBb.limit(), jumpPtsUs + 20_000L, sr, 2,
            VisualizerPcmBuffer.ENCODING_PCM_16BIT,
        )
        assertTrue(buf.readWindowAt(jumpPtsUs + 25_000L, out, 1024).hasData)
    }
}
