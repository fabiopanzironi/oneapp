package com.oneapp.one_app

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import java.util.concurrent.CountDownLatch

/** One Italian on-device utterance. All engine lifecycle calls run on the main thread. */
internal class OfflineSummaryPrompt(
    private val context: Context,
    private val text: String,
    private val speechSpeedPercent: Int = 100
) {
    val done = CountDownLatch(1)
    @Volatile var error: String? = null
        private set
    private val main = Handler(Looper.getMainLooper())
    private var engine: TextToSpeech? = null
    private var finished = false

    fun start() {
        if (finished) return
        try {
            engine = TextToSpeech(context) { status ->
                // Post even if a vendor calls onInit synchronously during construction.
                main.post { initialized(status) }
            }
        } catch (_: Exception) {
            finish("Sintesi vocale italiana offline non disponibile.")
        }
    }

    private fun initialized(status: Int) {
        if (finished) return
        val tts = engine
        if (status != TextToSpeech.SUCCESS || tts == null) {
            finish("Sintesi vocale non disponibile. Usa la conferma manuale.")
            return
        }
        try {
            val italian = tts.voices.orEmpty()
                .filter { it.locale.language == Locale.ITALIAN.language && !it.isNetworkConnectionRequired &&
                    !it.features.orEmpty().contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) }
                .sortedByDescending { it.quality }
            val voice = italian.firstOrNull()
            if (voice == null || tts.setVoice(voice) != TextToSpeech.SUCCESS ||
                tts.voice?.isNetworkConnectionRequired != false ||
                tts.voice?.locale?.language != Locale.ITALIAN.language) {
                finish("Scarica una voce italiana offline nelle impostazioni di sintesi vocale Android.")
                return
            }
            if (text.length > TextToSpeech.getMaxSpeechInputLength()) {
                finish("Riepilogo troppo lungo per la lettura vocale.")
                return
            }
            // 100% preserves the original 0.95 speaking rate.
            val speechRate = 0.95f * (speechSpeedPercent.coerceIn(75, 150) / 100f)
            if (tts.setSpeechRate(speechRate) != TextToSpeech.SUCCESS) {
                finish("Impossibile impostare la velocità della voce.")
                return
            }
            if (tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String) {}
                override fun onDone(utteranceId: String) {
                    main.post { finish(null) }
                }
                override fun onError(utteranceId: String) {
                    main.post { finish("Impossibile leggere il riepilogo offline.") }
                }
                override fun onStop(utteranceId: String, interrupted: Boolean) {
                    main.post { finish("Lettura del riepilogo interrotta.") }
                }
            }) != TextToSpeech.SUCCESS ||
                tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, "ainapp-summary") != TextToSpeech.SUCCESS) {
                finish("Impossibile avviare la lettura offline.")
            }
        } catch (_: Exception) {
            finish("Sintesi vocale italiana offline non disponibile.")
        }
    }

    fun cancel() = finish("Lettura annullata.")

    private fun finish(message: String?) {
        if (finished) return
        finished = true
        error = message
        runCatching { engine?.stop() }
        runCatching { engine?.shutdown() }
        engine = null
        done.countDown()
    }
}
