package com.oneapp.one_app

// Standalone test: compile with VoiceSilenceDetector.kt using kotlinc.
fun main() {
    val rate = 16000
    val batch = 1600
    val silence = VoiceSilenceDetector.rms(ShortArray(batch), batch)
    val speaking = VoiceSilenceDetector.rms(ShortArray(batch) { 2000 }, batch)
    fun quietFrames(detector: VoiceSilenceDetector, frames: Int) {
        repeat(frames) { check(!detector.observe(silence, batch)) }
    }

    val initial = VoiceSilenceDetector(rate)
    quietFrames(initial, 49)
    check(initial.observe(silence, batch))

    val pause = VoiceSilenceDetector(rate)
    check(!pause.observe(speaking, batch))
    quietFrames(pause, 49)
    check(!pause.observe(speaking, batch))
    quietFrames(pause, 49)
    check(pause.observe(silence, batch))

    val continuous = VoiceSilenceDetector(rate)
    repeat(450) { check(!continuous.observe(speaking, batch)) }

    val partial = VoiceSilenceDetector(rate)
    check(!partial.observe(silence, 79999))
    check(!partial.observe(silence, 0))
    check(partial.observe(silence, 1))
    println("OK: silence, resumed speech, continuous speech, partial frames")
}
