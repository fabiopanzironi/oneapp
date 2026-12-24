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
    val guidedInitial = VoiceSilenceDetector(rate, initialSilenceMs = 5000, trailingSilenceMs = 2000)
    quietFrames(guidedInitial, 49)
    check(guidedInitial.observe(silence, batch))
    val guidedAnswer = VoiceSilenceDetector(rate, initialSilenceMs = 5000, trailingSilenceMs = 2000)
    quietFrames(guidedAnswer, 40)
    check(!guidedAnswer.observe(speaking, batch))
    quietFrames(guidedAnswer, 19)
    check(!guidedAnswer.observe(speaking, batch))
    quietFrames(guidedAnswer, 19)
    check(guidedAnswer.observe(silence, batch))
    // Custom settings: 8 seconds to begin, 3 seconds after an answer.
    val customInitial = VoiceSilenceDetector(rate, initialSilenceMs = 8000, trailingSilenceMs = 3000)
    quietFrames(customInitial, 79)
    check(customInitial.observe(silence, batch))
    val custom = VoiceSilenceDetector(rate, initialSilenceMs = 8000, trailingSilenceMs = 3000)
    quietFrames(custom, 70)
    check(!custom.observe(speaking, batch))
    quietFrames(custom, 29)
    check(!custom.observe(speaking, batch))
    quietFrames(custom, 29)
    check(custom.observe(silence, batch))
    val free = VoiceSilenceDetector(rate, initialSilenceMs = 8000, trailingSilenceMs = 7000)
    check(!free.observe(speaking, batch))
    quietFrames(free, 69)
    check(free.observe(silence, batch))
    println("OK: defaults, configurable initial and trailing silence, reset")
}
