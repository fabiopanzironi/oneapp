package com.oneapp.one_app

import android.content.Intent
import android.webkit.MimeTypeMap
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var voice: OfflineVoiceChannel? = null
    private var maps: MethodChannel? = null
    private var sharing: MethodChannel? = null
    private val shareQueue = ArrayList<Map<String, Any?>>()
    private val importWorker = Executors.newSingleThreadExecutor()

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        receiveShare(intent)
    }

    private fun receiveShare(intent: Intent?) {
        val action = intent?.action ?: return
        if (action !in listOf(Intent.ACTION_SEND, Intent.ACTION_SEND_MULTIPLE, Intent.ACTION_PROCESS_TEXT)) return
        val source = Intent(intent)
        // Prevent re-import on engine recreation.
        setIntent(Intent(Intent.ACTION_MAIN))
        importWorker.execute {
            val incomingText = (if (action == Intent.ACTION_PROCESS_TEXT)
                source.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT) else source.getCharSequenceExtra(Intent.EXTRA_TEXT))?.toString()?.take(100000)
            val clipText = source.clipData?.let { clip -> (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).text?.toString() ?: clip.getItemAt(it).uri?.takeIf { uri -> uri.scheme == "https" || uri.scheme == "http" }?.toString() }.joinToString("\n") }
            val text = incomingText ?: clipText
            val uris = linkedSetOf<Uri>()
            @Suppress("DEPRECATION")
            if (action == Intent.ACTION_SEND_MULTIPLE) {
                source.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.let { uris.addAll(it) }
            } else {
                @Suppress("DEPRECATION")
                source.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)?.let { uris.add(it) }
            }
            source.clipData?.let { clip ->
                for (i in 0 until clip.itemCount) clip.getItemAt(i).uri?.takeIf { it.scheme == "content" }?.let { uris.add(it) }
            }
            val saved = ArrayList<String>()
            val errors = ArrayList<String>()
            if (uris.size > 3) errors.add("Ainapp può importare al massimo 3 allegati per attività.")
            val allowed = setOf("pdf","png","jpg","jpeg","doc","docx","xls","xlsx","txt","html","htm","webp","csv")
            for (uri in uris.take(3)) {
                if (uri.scheme != "content") { errors.add("Origine del file non supportata."); continue }
                var target: File? = null
                try {
                    var name: String? = null
                    contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
                        if (it.moveToFirst()) name = it.getString(0)
                    }
                    val raw = name ?: "allegato"
                    val fromName = raw.substringAfterLast('.', "").lowercase()
                    val mime = contentResolver.getType(uri)
                    val fromMime = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime)?.lowercase() ?: ""
                    val ext = if (fromName in allowed) fromName else fromMime
                    if (ext !in allowed) { errors.add("Formato non supportato: .$ext"); continue }
                    val safe = raw.substringBeforeLast('.').replace(Regex("[^a-zA-Z0-9_-]"), "_").take(100)
                    val dir = File(cacheDir, "shared_inbox").apply { mkdirs() }
                    val outFile = File(dir, "${UUID.randomUUID()}_${safe}.$ext")
                    target = outFile
                    contentResolver.openInputStream(uri)?.use { input ->
                        outFile.outputStream().use { out ->
                            val buf = ByteArray(16384)
                            var total = 0L
                            while (true) {
                                val n = input.read(buf)
                                if (n < 0) break
                                total += n
                                if (total > 50L * 1024 * 1024) throw IllegalArgumentException("File troppo grande (massimo 50 MB)")
                                out.write(buf, 0, n)
                            }
                        }
                    } ?: throw IllegalArgumentException("File non leggibile")
                    saved.add(outFile.absolutePath)
                } catch (e: Exception) {
                    target?.delete()
                    errors.add(e.message ?: "Impossibile importare il file")
                }
            }
            runOnUiThread {
                shareQueue.add(mapOf("text" to text, "paths" to saved, "errors" to errors))
                sharing?.invokeMethod("available", null)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voice = OfflineVoiceChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        sharing = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ainapp/incoming_share")
        sharing?.setMethodCallHandler { call, result ->
            if (call.method == "take") {
                val batch = ArrayList(shareQueue)
                shareQueue.clear()
                result.success(batch)
            } else result.notImplemented()
        }
        receiveShare(intent)
        maps = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ainapp/activity_maps")
        maps?.setMethodCallHandler { call, result ->
            if (call.method != "open") {
                result.notImplemented()
            } else {
                val value = call.arguments as? String
                try {
                    val uri = Uri.parse(value ?: "")
                    if (uri.scheme != "geo" && uri.scheme != "https") {
                        result.success(false)
                    } else {
                        startActivity(Intent(Intent.ACTION_VIEW, uri)
                            .setPackage("com.google.android.apps.maps"))
                        result.success(true)
                    }
                } catch (_: Exception) {
                    result.success(false)
                }
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        voice?.permissionResult(requestCode, grantResults)
    }

    override fun onStop() {
        voice?.cancel()
        super.onStop()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        sharing?.setMethodCallHandler(null)
        sharing = null
        maps?.setMethodCallHandler(null)
        maps = null
        voice?.dispose()
        voice = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
