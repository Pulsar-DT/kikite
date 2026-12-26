package com.pulsar.kikite

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

class KikiteDspAudioProcessorTest {

    private val sampleRate = 48_000

    private fun synthStereoSine(
        freqHz: Double,
        frames: Int,
        ampLeft: Double,
        ampRight: Double = ampLeft,
    ): FloatArray {
        val buf = FloatArray(frames * 2)
        for (i in 0 until frames) {
            val s = sin(2.0 * PI * freqHz * i / sampleRate)
            buf[i * 2] = (s * ampLeft).toFloat()
            buf[i * 2 + 1] = (s * ampRight).toFloat()
        }
        return buf
    }

    private fun rmsChannel(samples: FloatArray, channel: Int, skipFrames: Int = 0): Double {
        val totalFrames = samples.size / 2
        var sumSq = 0.0
        var count = 0
        for (f in skipFrames until totalFrames) {
            val v = samples[f * 2 + channel].toDouble()
            sumSq += v * v
            count++
        }
        return if (count > 0) sqrt(sumSq / count) else 0.0
    }

    private fun peakAbs(samples: FloatArray): Double {
        var peak = 0.0
        for (v in samples) {
            val a = abs(v.toDouble())
            if (a > peak) peak = a
        }
        return peak
    }

    @Test
    fun tenBandEqBoostsTargetBandAndLeavesDistantBandNearUnity() {
        val engine = KikiteDspEngine(store = null)
        engine.configureSampleRate(sampleRate)
        val gains = FloatArray(10)
        gains[5] = 6.0f // 1000 Hz band +6 dB
        engine.setLocalParams(
            KikiteDspParams(
                eqEnabled = true,
                bandGainsDb = gains,
                limiterEnabled = false,
            ),
        )
        engine.resetState() // snap coefficients for steady-state measurement

        val frames = 8192
        val tone1k = synthStereoSine(1000.0, frames, 0.25)
        val baselineRms = rmsChannel(tone1k, 0, skipFrames = 2048)
        engine.processInterleavedFloat(tone1k, frames, 2)
        val boostedRms = rmsChannel(tone1k, 0, skipFrames = 2048)
        val boostDb = 20.0 * kotlin.math.log10(boostedRms / baselineRms)
        assertEquals("Expected ~+6 dB boost at 1 kHz", 6.0, boostDb, 0.4)

        engine.resetState()
        val tone125 = synthStereoSine(125.0, frames, 0.25)
        val base125 = rmsChannel(tone125, 0, skipFrames = 2048)
        engine.processInterleavedFloat(tone125, frames, 2)
        val out125 = rmsChannel(tone125, 0, skipFrames = 2048)
        val delta125Db = 20.0 * kotlin.math.log10(out125 / base125)
        assertEquals("Distant 125 Hz band should stay near 0 dB", 0.0, delta125Db, 0.35)
    }

    @Test
    fun smoothEqGainUpdateTransitionsGraduallyWithoutStepClick() {
        val engine = KikiteDspEngine(store = null)
        engine.configureSampleRate(sampleRate)
        engine.setLocalParams(
            KikiteDspParams(eqEnabled = true, limiterEnabled = false),
        )
        engine.resetState()

        // Suddenly request +12 dB at 1 kHz while audio is playing.
        val targetGains = FloatArray(10)
        targetGains[5] = 12.0f
        engine.setLocalParams(
            KikiteDspParams(
                eqEnabled = true,
                bandGainsDb = targetGains,
                limiterEnabled = false,
            ),
        )

        val frames = 4096
        val buf = synthStereoSine(1000.0, frames, 0.15)
        engine.processInterleavedFloat(buf, frames, 2)

        val earlyRms = rmsChannel(buf.copyOfRange(0, 512), 0)
        val lateRms = rmsChannel(buf, 0, skipFrames = 3072)
        assertTrue(
            "Expected smooth ramp from early ($earlyRms) to late ($lateRms)",
            lateRms > earlyRms * 1.8,
        )
    }

    @Test
    fun monoDownmixAndStereoBalanceWorkCorrectly() {
        val engine = KikiteDspEngine(store = null)
        engine.configureSampleRate(sampleRate)
        engine.setLocalParams(
            KikiteDspParams(
                monoDownmix = true,
                stereoBalance = 0.0f,
                limiterEnabled = false,
            ),
        )
        engine.resetState()

        val frames = 1024
        val buf = synthStereoSine(440.0, frames, ampLeft = 0.8, ampRight = 0.0)
        engine.processInterleavedFloat(buf, frames, 2)
        val lRms = rmsChannel(buf, 0)
        val rRms = rmsChannel(buf, 1)
        assertEquals("Mono downmix should equalize L and R", lRms, rRms, 1e-4)
        assertEquals("Mono downmix should average (0.8 + 0) / 2 = 0.4 peak", 0.4 / sqrt(2.0), lRms, 0.01)

        // Stereo balance full right (+1.0) should silence left channel.
        engine.setLocalParams(
            KikiteDspParams(
                monoDownmix = false,
                stereoBalance = 1.0f,
                limiterEnabled = false,
            ),
        )
        engine.resetState()
        val balBuf = synthStereoSine(440.0, frames, ampLeft = 0.5, ampRight = 0.5)
        engine.processInterleavedFloat(balBuf, frames, 2)
        assertEquals(0.0, rmsChannel(balBuf, 0), 1e-5)
        assertEquals(0.5 / sqrt(2.0), rmsChannel(balBuf, 1), 0.01)
    }

    @Test
    fun softKneeTruePeakLimiterEnforcesMinusHalfDbfsCeiling() {
        val engine = KikiteDspEngine(store = null)
        engine.configureSampleRate(sampleRate)
        val ceilingDb = -0.5f
        val ceilingLinear = 10.0.pow(ceilingDb / 20.0)
        engine.setLocalParams(
            KikiteDspParams(
                eqEnabled = true,
                preampDb = 12.0f,
                limiterEnabled = true,
                limiterCeilingDb = ceilingDb,
            ),
        )
        engine.resetState()

        val frames = 4096
        val hotSignal = synthStereoSine(1000.0, frames, ampLeft = 0.85, ampRight = 0.85)
        engine.processInterleavedFloat(hotSignal, frames, 2)

        val peak = peakAbs(hotSignal)
        assertTrue(
            "Limiter must keep peak ($peak) <= ceiling ($ceilingLinear)",
            peak <= ceilingLinear + 1e-5,
        )
        assertTrue("Signal should still be loud near ceiling", peak > ceilingLinear * 0.85)
    }

    @Test
    fun nightModeDrcLiftsQuietPassagesAndTamesLoudPeaks() {
        val engine = KikiteDspEngine(store = null)
        engine.configureSampleRate(sampleRate)
        engine.setLocalParams(
            KikiteDspParams(
                nightModeEnabled = true,
                nightModeStrength = 0.7f,
                limiterEnabled = true,
                limiterCeilingDb = -0.5f,
            ),
        )
        engine.resetState()

        val frames = 16_384
        val quiet = synthStereoSine(500.0, frames, ampLeft = 0.03)
        val quietInRms = rmsChannel(quiet, 0, skipFrames = 4096)
        engine.processInterleavedFloat(quiet, frames, 2)
        val quietOutRms = rmsChannel(quiet, 0, skipFrames = 4096)

        engine.resetState()
        val loud = synthStereoSine(500.0, frames, ampLeft = 0.90)
        val loudInRms = rmsChannel(loud, 0, skipFrames = 4096)
        engine.processInterleavedFloat(loud, frames, 2)
        val loudOutRms = rmsChannel(loud, 0, skipFrames = 4096)

        val inDynamicRatio = loudInRms / quietInRms
        val outDynamicRatio = loudOutRms / quietOutRms
        assertTrue(
            "Quiet passage should be lifted (in=$quietInRms, out=$quietOutRms)",
            quietOutRms > quietInRms * 1.6,
        )
        assertTrue(
            "Dynamic range ratio should shrink (in=$inDynamicRatio, out=$outDynamicRatio)",
            outDynamicRatio < inDynamicRatio * 0.65,
        )
        assertTrue("Loud peaks must stay below -0.5 dBFS ceiling", peakAbs(loud) <= 0.945)
    }

    @Test
    fun baseAudioProcessorHandlesPcm16AndPcmFloatBuffers() {
        val processor = KikiteDspAudioProcessor(store = null)
        processor.setLocalParams(
            KikiteDspParams(
                monoDownmix = true,
                limiterEnabled = true,
                limiterCeilingDb = -0.5f,
            ),
        )
        val fmt16 = AudioProcessor.AudioFormat(sampleRate, 2, C.ENCODING_PCM_16BIT)
        val outFmt16 = processor.configure(fmt16)
        assertEquals(fmt16, outFmt16)
        processor.flush()
        assertFalse(processor.isBypassed())

        val frames = 256
        val inBuf = ByteBuffer.allocateDirect(frames * 4).order(ByteOrder.nativeOrder())
        for (i in 0 until frames) {
            inBuf.putShort(20000)
            inBuf.putShort(0)
        }
        inBuf.flip()

        processor.queueInput(inBuf)
        val outBuf = processor.getOutput()
        assertEquals(frames * 4, outBuf.remaining())
        val firstL = outBuf.getShort()
        val firstR = outBuf.getShort()
        assertEquals("Mono downmix in PCM16 should match L and R", firstL, firstR)
        assertTrue("Expected ~10000 after mono downmix, got $firstL", abs(firstL - 10000) < 500)

        // Verify PCM_FLOAT format as well.
        val fmtFloat = AudioProcessor.AudioFormat(sampleRate, 2, C.ENCODING_PCM_FLOAT)
        assertEquals(fmtFloat, processor.configure(fmtFloat))
        processor.flush()
        val floatIn = ByteBuffer.allocateDirect(frames * 8).order(ByteOrder.nativeOrder())
        for (i in 0 until frames) {
            floatIn.putFloat(0.6f)
            floatIn.putFloat(0.0f)
        }
        floatIn.flip()
        processor.queueInput(floatIn)
        val floatOut = processor.getOutput()
        assertEquals(frames * 8, floatOut.remaining())
        val fL = floatOut.getFloat()
        val fR = floatOut.getFloat()
        assertEquals(fL, fR, 1e-4f)
        assertEquals(0.3f, fL, 0.02f)
    }
}
