package com.oneapp.one_app

import kotlin.math.sqrt

/**
 * Offline energy gate. Count actual PCM samples instead of wall time, so
 * model loading, UI delays and processing time do not count as silence.
 */
internal class VoiceSilenceDetector(
    sampleRate: Int,
    private val quietThreshold: Double = 0.008,
    initialSilenceMs: Int = 5000,
    trailingSilenceMs: Int = 5000
) {
    private val initialQuietSamples = sampleRate.toLong() * initialSilenceMs / 1000
    private val trailingQuietSamples = sampleRate.toLong() * trailingSilenceMs / 1000
    private var speechSeen = false
    private var quietSamples = 0L

    fun observe(rms: Double, count: Int): Boolean {
        if (count <= 0) return false
        if (rms >= quietThreshold) {
            speechSeen = true
            quietSamples = 0
        } else {
            quietSamples += count
        }
        return quietSamples >= (if (speechSeen) trailingQuietSamples else initialQuietSamples)
    }

    companion object {
        fun rms(samples: ShortArray, count: Int): Double {
            if (count <= 0) return 0.0
            var energy = 0.0
            for (i in 0 until count) {
                val value = samples[i].toDouble() / 32768.0
                energy += value * value
            }
            return sqrt(energy / count)
        }
    }
}
