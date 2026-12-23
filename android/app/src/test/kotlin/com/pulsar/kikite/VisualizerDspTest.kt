package com.pulsar.kikite

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.sin

class VisualizerDspTest {

    private val sampleRateHz = 48000
    private val samplingRateMilliHz = sampleRateHz * 1000

    /**
     * Synthesizes a multi-tone normalized 8-bit unsigned PCM waveform
     * resembling Android's `SCALING_MODE_NORMALIZED` output (spanning bass,
     * mids, and highs).
     */
    private fun synthNormalizedWaveform(phaseOffset: Double = 0.0): ByteArray {
        val n = 1024
        val raw = DoubleArray(n)
        var peak = 0.0
        for (i in 0 until n) {
            val t = i.toDouble() / sampleRateHz + phaseOffset
            val s =
                0.55 * sin(2.0 * PI * 90.0 * t) +
                0.35 * sin(2.0 * PI * 440.0 * t) +
                0.25 * sin(2.0 * PI * 1800.0 * t) +
                0.15 * sin(2.0 * PI * 6200.0 * t)
            raw[i] = s
            val a = abs(s)
            if (a > peak) peak = a
        }
        val scale = if (peak > 0.0) 115.0 / peak else 1.0
        return ByteArray(n) { i ->
            (128 + (raw[i] * scale).roundToInt()).coerceIn(0, 255).toByte()
        }
    }

    @Test
    fun steadyStateOutputIsStrictlyInvariantAcrossDeviceVolumes() {
        val volumeAttenuationsDb = listOf(0, -15, -30, -45, -60)
        val results = mutableMapOf<Int, List<Double>>()

        for (volDb in volumeAttenuationsDb) {
            val dsp = VisualizerDsp()
            val volIndex = ((15 + volDb / 4).coerceIn(1, 15))
            dsp.seedStreamVolume(volIndex)

            var lastBands = emptyList<Double>()
            // Run 2 seconds of steady frames at 50 ms cadence.
            for (frame in 0 until 40) {
                val nowMs = 1000L + frame * 50L
                val wave = synthNormalizedWaveform(phaseOffset = frame * 0.05)
                val mRmsMb = (-14 + volDb) * 100
                val mPeakMb = (-6 + volDb) * 100
                lastBands = dsp.processFrame(
                    waveform = wave,
                    samplingRateMilliHz = samplingRateMilliHz,
                    dtSec = 0.05,
                    nowMs = nowMs,
                    measurementRmsMb = mRmsMb,
                    measurementPeakMb = mPeakMb,
                    streamVolumeIndex = volIndex,
                )
            }
            assertEquals(VisualizerDsp.BAND_COUNT, lastBands.size)
            assertTrue(
                "Expected lively bars at ${volDb}dB, got max=${lastBands.maxOrNull()}",
                (lastBands.maxOrNull() ?: 0.0) > 0.75,
            )
            results[volDb] = lastBands
        }

        val reference = results[0]!!
        for (volDb in volumeAttenuationsDb.drop(1)) {
            val bands = results[volDb]!!
            for (i in reference.indices) {
                assertEquals(
                    "Band $i diverged at volume ${volDb}dB vs 0dB",
                    reference[i],
                    bands[i],
                    0.005,
                )
            }
        }
    }

    @Test
    fun liveVolumeDropAndBoostDoNotDipOrSpikeBars() {
        val dsp = VisualizerDsp()
        dsp.seedStreamVolume(12)

        var nowMs = 1000L
        var baselineBands = emptyList<Double>()
        for (frame in 0 until 30) {
            nowMs += 50L
            baselineBands = dsp.processFrame(
                waveform = synthNormalizedWaveform(phaseOffset = frame * 0.05),
                samplingRateMilliHz = samplingRateMilliHz,
                dtSec = 0.05,
                nowMs = nowMs,
                measurementRmsMb = -1400,
                measurementPeakMb = -600,
                streamVolumeIndex = 12,
            )
        }
        val baselineMax = baselineBands.maxOrNull() ?: 0.0
        assertTrue("Expected strong baseline", baselineMax > 0.75)

        // Simulate user dragging media volume down by -24 dB over 3 frames.
        val dropSteps = listOf(
            Triple(9, -2200, -1400),
            Triple(6, -3000, -2200),
            Triple(4, -3800, -3000),
        )
        for ((idx, rms, peak) in dropSteps) {
            nowMs += 50L
            val bands = dsp.processFrame(
                waveform = synthNormalizedWaveform(phaseOffset = nowMs / 1000.0),
                samplingRateMilliHz = samplingRateMilliHz,
                dtSec = 0.05,
                nowMs = nowMs,
                measurementRmsMb = rms,
                measurementPeakMb = peak,
                streamVolumeIndex = idx,
            )
            val maxBar = bands.maxOrNull() ?: 0.0
            assertEquals(
                "Bars should not dip when lowering volume (volIdx=$idx)",
                baselineMax,
                maxBar,
                0.08,
            )
        }

        // Simulate user raising media volume back up by +24 dB over 3 frames.
        val boostSteps = listOf(
            Triple(7, -3000, -2200),
            Triple(10, -2200, -1400),
            Triple(12, -1400, -600),
        )
        for ((idx, rms, peak) in boostSteps) {
            nowMs += 50L
            val bands = dsp.processFrame(
                waveform = synthNormalizedWaveform(phaseOffset = nowMs / 1000.0),
                samplingRateMilliHz = samplingRateMilliHz,
                dtSec = 0.05,
                nowMs = nowMs,
                measurementRmsMb = rms,
                measurementPeakMb = peak,
                streamVolumeIndex = idx,
            )
            val maxBar = bands.maxOrNull() ?: 0.0
            assertEquals(
                "Bars should not spike when raising volume (volIdx=$idx)",
                baselineMax,
                maxBar,
                0.08,
            )
        }
    }

    @Test
    fun songDynamicsArePreservedIdenticallyAtHighAndLowVolume() {
        fun runChorusThenBreakdown(volDb: Int): Pair<Double, Double> {
            val dsp = VisualizerDsp()
            val volIdx = if (volDb == 0) 15 else 3
            dsp.seedStreamVolume(volIdx)

            var nowMs = 1000L
            var chorusPeak = 0.0
            for (frame in 0 until 30) {
                nowMs += 50L
                val bands = dsp.processFrame(
                    waveform = synthNormalizedWaveform(phaseOffset = frame * 0.05),
                    samplingRateMilliHz = samplingRateMilliHz,
                    dtSec = 0.05,
                    nowMs = nowMs,
                    measurementRmsMb = (-12 + volDb) * 100,
                    measurementPeakMb = (-4 + volDb) * 100,
                    streamVolumeIndex = volIdx,
                )
                chorusPeak = bands.maxOrNull() ?: 0.0
            }

            // Quiet breakdown: -16 dB below chorus within the same track.
            var breakdownPeak = 0.0
            for (frame in 0 until 20) {
                nowMs += 50L
                val bands = dsp.processFrame(
                    waveform = synthNormalizedWaveform(phaseOffset = frame * 0.05),
                    samplingRateMilliHz = samplingRateMilliHz,
                    dtSec = 0.05,
                    nowMs = nowMs,
                    measurementRmsMb = (-28 + volDb) * 100,
                    measurementPeakMb = (-20 + volDb) * 100,
                    streamVolumeIndex = volIdx,
                )
                breakdownPeak = bands.maxOrNull() ?: 0.0
            }
            return chorusPeak to breakdownPeak
        }

        val (highVolChorus, highVolBreakdown) = runChorusThenBreakdown(0)
        val (lowVolChorus, lowVolBreakdown) = runChorusThenBreakdown(-42)

        assertTrue(
            "Breakdown ($highVolBreakdown) should be noticeably calmer than chorus ($highVolChorus)",
            highVolBreakdown < highVolChorus - 0.15,
        )
        assertEquals(highVolChorus, lowVolChorus, 0.005)
        assertEquals(highVolBreakdown, lowVolBreakdown, 0.005)
    }

    @Test
    fun silenceBridgesBriefDropoutThenSettlesAndResumesAtLowVolume() {
        val dsp = VisualizerDsp()
        dsp.seedStreamVolume(2)
        val silentWave = ByteArray(1024) { 128.toByte() }

        var nowMs = 1000L
        var active = emptyList<Double>()
        for (i in 0 until 10) {
            nowMs += 50L
            active = dsp.processFrame(
                waveform = synthNormalizedWaveform(i * 0.05),
                samplingRateMilliHz = samplingRateMilliHz,
                dtSec = 0.05,
                nowMs = nowMs,
                measurementRmsMb = -6400, // low phone volume, still active audio
                measurementPeakMb = -5600,
                streamVolumeIndex = 2,
            )
        }
        assertTrue((active.maxOrNull() ?: 0.0) > 0.75)

        // Brief 100 ms dropout smoothly decays instead of either freezing
        // motionless or abruptly dropping to zero.
        nowMs += 100L
        val activeMax = active.maxOrNull() ?: 0.0
        val bridged = dsp.processFrame(
            waveform = silentWave,
            samplingRateMilliHz = samplingRateMilliHz,
            dtSec = 0.1,
            nowMs = nowMs,
            measurementRmsMb = -9600,
            measurementPeakMb = -9600,
            streamVolumeIndex = 2,
        )
        val bridgedMax = bridged.maxOrNull() ?: 0.0
        assertTrue(
            "Expected gentle decay during brief dropout (active=$activeMax, bridged=$bridgedMax)",
            bridgedMax < activeMax - 0.05 && bridgedMax > activeMax * 0.45,
        )

        // Sustained silence past DROPOUT_BRIDGE_MS settles cleanly to 0.0.
        nowMs += VisualizerDsp.DROPOUT_BRIDGE_MS + 50L
        val settled = dsp.processFrame(
            waveform = silentWave,
            samplingRateMilliHz = samplingRateMilliHz,
            dtSec = 0.05,
            nowMs = nowMs,
            measurementRmsMb = -9600,
            measurementPeakMb = -9600,
            streamVolumeIndex = 2,
        )
        assertTrue(settled.all { it == 0.0 })

        // Resuming at -64 dBFS low phone volume immediately renders full bars.
        nowMs += 50L
        val resumed = dsp.processFrame(
            waveform = synthNormalizedWaveform(0.0),
            samplingRateMilliHz = samplingRateMilliHz,
            dtSec = 0.05,
            nowMs = nowMs,
            measurementRmsMb = -6400,
            measurementPeakMb = -5600,
            streamVolumeIndex = 2,
        )
        assertTrue(
            "Expected immediate lively bars after resuming at low volume, got ${resumed.maxOrNull()}",
            (resumed.maxOrNull() ?: 0.0) > 0.65,
        )
    }

    @Test
    fun staleRepeatedWaveformsDecaySmoothlyInsteadOfHoldingFrozen() {
        val dsp = VisualizerDsp()
        dsp.seedStreamVolume(10)

        var nowMs = 1000L
        var active = emptyList<Double>()
        for (i in 0 until 20) {
            nowMs += 16L
            active = dsp.processFrame(
                waveform = synthNormalizedWaveform(i * 0.016),
                samplingRateMilliHz = samplingRateMilliHz,
                dtSec = 0.016,
                nowMs = nowMs,
                measurementRmsMb = -1600,
                measurementPeakMb = -800,
                streamVolumeIndex = 10,
            )
        }
        val activeMax = active.maxOrNull() ?: 0.0
        assertTrue("Expected lively baseline", activeMax > 0.75)

        // Simulate 6 consecutive 16 ms stale polls (~96 ms deep-buffer sleep):
        // bars must monotonically glide down instead of holding frozen.
        var prevMax = activeMax
        for (i in 0 until 6) {
            nowMs += 16L
            val stale = dsp.processStaleFrame(dtSec = 0.016, nowMs = nowMs)
            val staleMax = stale.maxOrNull() ?: 0.0
            assertTrue(
                "Stale tick $i should smoothly decay below $prevMax, got $staleMax",
                staleMax < prevMax - 0.01 && staleMax > 0.25,
            )
            prevMax = staleMax
        }

        // Next fresh AudioFlinger buffer snaps back cleanly without corrupting AGC.
        nowMs += 16L
        val fresh = dsp.processFrame(
            waveform = synthNormalizedWaveform(0.5),
            samplingRateMilliHz = samplingRateMilliHz,
            dtSec = 0.016,
            nowMs = nowMs,
            measurementRmsMb = -1600,
            measurementPeakMb = -800,
            streamVolumeIndex = 10,
        )
        assertTrue(
            "Expected immediate full bars on fresh buffer, got ${fresh.maxOrNull()}",
            (fresh.maxOrNull() ?: 0.0) > 0.72,
        )

        // Prolonged stale stall past STALE_BRIDGE_MS settles cleanly to 0.0.
        nowMs += 16L
        dsp.processStaleFrame(dtSec = 0.016, nowMs = nowMs)
        nowMs += VisualizerDsp.STALE_BRIDGE_MS + 50L
        val settled = dsp.processStaleFrame(dtSec = 0.016, nowMs = nowMs)
        assertTrue(settled.all { it == 0.0 })
    }
}
