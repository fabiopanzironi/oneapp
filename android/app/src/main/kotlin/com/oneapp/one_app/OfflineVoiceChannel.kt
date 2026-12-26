package com.oneapp.one_app

import android.Manifest
import android.annotation.SuppressLint
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.SystemClock
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import org.vosk.Model
import org.vosk.Recognizer
import java.io.File
import java.util.zip.ZipInputStream
import java.util.concurrent.TimeUnit

/** No remote recognition, no audio files: PCM is processed in memory by Vosk. */
class OfflineVoiceChannel(private val activity: MainActivity, messenger: BinaryMessenger) {
    companion object {
        private const val REQUEST_MIC = 4781
        private const val RATE = 16000
        private const val MODEL = "vosk-model-small-it-0.22"
    }

    private val channel = MethodChannel(messenger, "ainapp/offline_voice")
    private val confirmationChannel = MethodChannel(messenger, "ainapp/offline_voice_confirmation")
    private val wizardChannel = MethodChannel(messenger, "ainapp/offline_voice_wizard")
    // One session at a time; retain the Vosk model between guided questions.
    @Volatile private var retainedModel: Model? = null
    private var releaseWhenFinished = false
    private class Session(
        val reply: MethodChannel.Result,
        val events: MethodChannel,
        val prompt: String? = null,
        val listenAfterPrompt: Boolean = true,
        val guided: Boolean = false,
        val speechSpeedPercent: Int = 100,
        val initialSilenceMs: Int = 5000,
        val trailingSilenceMs: Int = if (guided) 2000 else 5000,
        val tasklistMode: Boolean = false
    ) {
        // Only accessed on the Android main thread.
        var playback: OfflineSummaryPrompt? = null
        @Volatile var stop = false
        @Volatile var cancelled = false
        var waitingPermission = false
        // Accessed only from the Android main thread.
        val cancelReplies = mutableListOf<MethodChannel.Result>()
    }
    private var session: Session? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> begin(Session(result, channel,
                    prompt = call.argument<String>("prompt"),
                    guided = call.argument<Boolean>("retainModel") == true,
                    speechSpeedPercent = (call.argument<Number>("speechSpeedPercent")?.toInt() ?: 100).coerceIn(75, 150),
                    initialSilenceMs = (call.argument<Number>("initialSilenceMs")?.toInt() ?: 5000).coerceIn(2000, 15000),
                    trailingSilenceMs = (call.argument<Number>("trailingSilenceMs")?.toInt() ?: 5000).coerceIn(1000, 10000),
                    tasklistMode = call.argument<Boolean>("tasklistMode") == true))
                "stop" -> {
                    session?.takeIf { it.events === channel }?.stop = true
                    result.success(null)
                }
                "cancel" -> requestCancel(channel, result)
                "releaseModel" -> { releaseModel(); result.success(null) }
                else -> result.notImplemented()
            }
        }
        installPromptChannel(confirmationChannel)
        installPromptChannel(wizardChannel)
    }

    private fun installPromptChannel(events: MethodChannel) {
        events.setMethodCallHandler { call, result ->
            when (call.method) {
                "confirm" -> {
                    val prompt = call.argument<String>("prompt")
                    if (prompt.isNullOrBlank()) {
                        result.error("voice", "Domanda vocale mancante.", null)
                    } else {
                        begin(Session(result, events, prompt,
                            call.argument<Boolean>("listen") != false,
                            events === wizardChannel || call.argument<Boolean>("guided") == true,
                            (call.argument<Number>("speechSpeedPercent")?.toInt() ?: 100).coerceIn(75, 150),
                            (call.argument<Number>("initialSilenceMs")?.toInt() ?: 5000).coerceIn(2000, 15000),
                            (call.argument<Number>("trailingSilenceMs")?.toInt() ?: 2000).coerceIn(1000, 10000)))
                    }
                }
                "cancel" -> requestCancel(events, result)
                "releaseModel" -> {
                    releaseModel()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun releaseModel() {
        if (session != null) {
            releaseWhenFinished = true
        } else {
            runCatching { retainedModel?.close() }
            retainedModel = null
            releaseWhenFinished = false
        }
    }

    private fun begin(s: Session) {
        if (session != null) {
            s.reply.error("busy", "Microfono già in uso o in preparazione.", null)
            return
        }
        session = s
        if (s.listenAfterPrompt &&
            activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            s.waitingPermission = true
            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST_MIC)
        } else record(s)
    }

    private fun requestCancel(events: MethodChannel, result: MethodChannel.Result) {
        val current = session
        if (current == null || current.events !== events) result.success(null)
        else {
            current.cancelReplies.add(result)
            cancel()
        }
    }

    /** Called on the worker; prepare the microphone first, then wait for audible TTS completion. */
    private fun speakPrompt(s: Session): Boolean {
        val prompt = s.prompt ?: return !s.cancelled
        val playback = OfflineSummaryPrompt(activity.applicationContext, prompt, s.speechSpeedPercent)
        activity.runOnUiThread {
            if (session !== s || s.cancelled) playback.cancel()
            else {
                s.playback = playback
                s.events.invokeMethod("speaking", null)
                playback.start()
            }
        }
        val completed = playback.done.await(90, TimeUnit.SECONDS)
        if (!completed) {
            activity.runOnUiThread { playback.cancel() }
            throw IllegalStateException("Tempo di attesa della sintesi vocale scaduto.")
        }
        if (s.cancelled) return false
        playback.error?.let { throw IllegalStateException(it) }
        return true
    }

    fun permissionResult(requestCode: Int, grants: IntArray) {
        if (requestCode != REQUEST_MIC) return
        val s = session ?: return
        if (!s.waitingPermission) return
        s.waitingPermission = false
        if (s.cancelled) finish(s, null, null)
        else if (grants.firstOrNull() == PackageManager.PERMISSION_GRANTED) record(s)
        else finish(s, null, "Autorizza il microfono dalle impostazioni di Ainapp per usare la voce.")
    }

    fun cancel() {
        val s = session
        if (s == null) {
            releaseModel()
            return
        }
        releaseWhenFinished = true
        s.cancelled = true
        s.stop = true
        s.playback?.cancel()
    }

    fun dispose() {
        cancel()
        channel.setMethodCallHandler(null)
        confirmationChannel.setMethodCallHandler(null)
        wizardChannel.setMethodCallHandler(null)
    }

    private fun finish(s: Session, value: String?, error: String?) {
        activity.runOnUiThread {
            if (session !== s) return@runOnUiThread
            s.playback?.cancel()
            session = null
            if (releaseWhenFinished || s.cancelled) releaseModel()
            if (s.cancelled) s.reply.success(null)
            else if (error != null) s.reply.error("voice", error, null)
            else s.reply.success(value)
            s.cancelReplies.forEach { it.success(null) }
            s.cancelReplies.clear()
        }
    }

    private fun modelDirectory(): File {
        val root = File(activity.noBackupFilesDir, "offline-voice")
        val dir = File(root, MODEL)
        val ready = File(dir, ".ready")
        if (ready.isFile) return dir
        dir.deleteRecursively()
        root.mkdirs()
        try {
            ZipInputStream(activity.assets.open("$MODEL.zip")).use { zip ->
                while (true) {
                    val entry = zip.nextEntry ?: break
                    val target = File(root, entry.name)
                    require(target.canonicalPath.startsWith(dir.canonicalPath + File.separator) ||
                        target.canonicalPath == dir.canonicalPath)
                    if (entry.isDirectory) target.mkdirs()
                    else {
                        target.parentFile?.mkdirs()
                        target.outputStream().use { zip.copyTo(it) }
                    }
                    zip.closeEntry()
                }
            }
            require(File(dir, "am/final.mdl").isFile)
            ready.writeText("ok")
            return dir
        } catch (e: Exception) {
            dir.deleteRecursively()
            throw e
        }
    }

    @SuppressLint("MissingPermission")
    private fun record(s: Session) {
        Thread {
            var recorder: AudioRecord? = null
            var model: Model? = null
            var recognizer: Recognizer? = null
            var text: String? = null
            var error: String? = null
            try {
                if (!s.listenAfterPrompt) {
                    speakPrompt(s)
                    text = ""
                    return@Thread
                }
                val directory = modelDirectory()
                if (!s.cancelled) {
                    val activeModel = if (s.guided) {
                        retainedModel ?: Model(directory.absolutePath).also { retainedModel = it }
                    } else Model(directory.absolutePath)
                    model = activeModel
                    val activeRecognizer = Recognizer(activeModel, RATE.toFloat())
                    recognizer = activeRecognizer
                    if (s.tasklistMode) activeRecognizer.setWords(true)
                    val min = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
                    require(min > 0) { "Microfono non disponibile" }
                    val audio = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, RATE,
                        AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(min, 6400))
                    recorder = audio
                    require(audio.state == AudioRecord.STATE_INITIALIZED)
                    if (!s.cancelled && speakPrompt(s) && !s.cancelled) {
                        audio.startRecording()
                        require(audio.recordingState == AudioRecord.RECORDSTATE_RECORDING)
                        activity.runOnUiThread {
                            if (session === s && !s.cancelled) s.events.invokeMethod("listening", null)
                        }
                        val segments = mutableListOf<String>()
                        val samples = ShortArray(1600)
                        // Do not cut a guided session off before the selected
                        // initial and trailing waiting intervals can elapse.
                        val maxDurationMs = if (s.events === channel) 45000L else
                            maxOf(15000L, s.initialSilenceMs.toLong() + s.trailingSilenceMs + 8000L)
                        // Tasklist dictation ends on the requested command or silence, not a 45-second cap.
                        val deadline = if (s.tasklistMode) Long.MAX_VALUE else SystemClock.elapsedRealtime() + maxDurationMs
                        val silence = VoiceSilenceDetector(
                            RATE, initialSilenceMs = s.initialSilenceMs,
                            trailingSilenceMs = s.trailingSilenceMs
                        )
                        var nextLevel = 0L
                        var tasklistEnded = false
                        val pendingWords = mutableListOf<String>()
                        var lastWordEnd = -1.0
                        fun isEndCommand(phrase: String): Boolean =
                            phrase.equals("grazie", ignoreCase = true) ||
                                phrase.equals("stop", ignoreCase = true)
                        fun appendPhrase(phrase: String) {
                            if (tasklistEnded) return
                            val clean = phrase.trim()
                            if (clean.isEmpty()) return
                            if (s.tasklistMode && isEndCommand(clean)) tasklistEnded = true
                            else segments.add(clean)
                        }
                        fun flushPending() {
                            if (pendingWords.isNotEmpty()) appendPhrase(pendingWords.joinToString(" "))
                            pendingWords.clear()
                        }
                        fun append(json: String) {
                            val result = JSONObject(json)
                            val part = result.optString("text").trim()
                            if (part.isEmpty()) return
                            if (!s.tasklistMode) { segments.add(part); return }
                            if (tasklistEnded) return
                            val words = result.optJSONArray("result")
                            if (words == null || words.length() == 0) {
                                flushPending(); appendPhrase(part); lastWordEnd = -1.0
                                return
                            }
                            for (i in 0 until words.length()) {
                                val word = words.optJSONObject(i) ?: continue
                                val start = word.optDouble("start", -1.0)
                                val end = word.optDouble("end", -1.0)
                                // Allow a small tolerance for Vosk's word alignment.
                                // Keep phrase state between recognition results.
                                if (pendingWords.isNotEmpty() && lastWordEnd >= 0 && start >= 0 &&
                                    (start - lastWordEnd >= 0.9 || start < lastWordEnd - 0.2)) {
                                    flushPending()
                                    if (tasklistEnded) return
                                }
                                val token = word.optString("word").trim()
                                if (token.isNotEmpty()) pendingWords.add(token)
                                lastWordEnd = end
                            }
                            // Vosk finalized a standalone command: no need to wait 3 seconds.
                            if (pendingWords.size == 1 && isEndCommand(pendingWords[0])) flushPending()
                        }
                        while (!s.stop && !tasklistEnded && SystemClock.elapsedRealtime() < deadline) {
                            val count = audio.read(samples, 0, samples.size)
                            if (count < 0) throw IllegalStateException("Lettura del microfono non riuscita.")
                            if (count > 0) {
                                // Actual microphone level for the visual waveform; no audio is
                                // transferred to Dart or stored. Send at most ten levels/second.
                                val elapsed = SystemClock.elapsedRealtime()
                                val rms = VoiceSilenceDetector.rms(samples, count)
                                val silenceReached = silence.observe(rms, count)
                                if (elapsed >= nextLevel) {
                                    val level = (rms * 5.0).coerceIn(0.0, 1.0)
                                    nextLevel = elapsed + 100
                                    activity.runOnUiThread {
                                        if (session === s && !s.stop && !s.cancelled)
                                            s.events.invokeMethod("level", level)
                                    }
                                }
                                if (activeRecognizer.acceptWaveForm(samples, count)) {
                                    append(activeRecognizer.result)
                                }
                                // A Vosk segment boundary is not the end of dictation.
                                // Respect the initial and trailing silence configured by the user. Since
                                // the detector counts PCM samples, TTS time is not included.
                                if (silenceReached || tasklistEnded) break
                            }
                        }
                        if (!s.cancelled) {
                            activity.runOnUiThread {
                                if (session === s && !s.cancelled)
                                    s.events.invokeMethod("processing", null)
                            }
                            // Release the recording state before finalizing the transcript.
                            audio.stop()
                            append(activeRecognizer.finalResult)
                            if (s.tasklistMode) flushPending()
                            text = segments.joinToString(if (s.tasklistMode) "\n" else " ")
                        }
                    }
                }
            } catch (e: Exception) {
                error = if (s.prompt == null) {
                    "Riconoscimento offline non riuscito: " + (e.message ?: "errore del microfono o modello")
                } else {
                    e.message ?: "Conferma vocale offline non riuscita."
                }
            } catch (e: LinkageError) {
                error = "Motore vocale non compatibile con questo dispositivo."
            } finally {
                runCatching { recorder?.stop() }
                runCatching { recorder?.release() }
                runCatching { recognizer?.close() }
                if (!s.guided) runCatching { model?.close() }
                finish(s, text, error)
            }
        }.start()
    }
}
