package com.oneapp.one_app

import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var voice: OfflineVoiceChannel? = null
    private var maps: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voice = OfflineVoiceChannel(this, flutterEngine.dartExecutor.binaryMessenger)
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
        maps?.setMethodCallHandler(null)
        maps = null
        voice?.dispose()
        voice = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
