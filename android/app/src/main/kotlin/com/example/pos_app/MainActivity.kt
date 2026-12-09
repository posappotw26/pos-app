package com.example.pos_app

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "pos_app/email"
        ).setMethodCallHandler { call, result ->
            if (call.method == "kirimEmail") {
                val tujuan = call.argument<String>("tujuan") ?: ""
                val subjek = call.argument<String>("subjek") ?: ""
                val isi = call.argument<String>("isi") ?: ""
                try {
                    val intent = Intent(Intent.ACTION_SENDTO).apply {
                        data = Uri.parse("mailto:")
                        putExtra(Intent.EXTRA_EMAIL, arrayOf(tujuan))
                        putExtra(Intent.EXTRA_SUBJECT, subjek)
                        putExtra(Intent.EXTRA_TEXT, isi)
                    }
                    if (intent.resolveActivity(packageManager) != null) {
                        startActivity(intent)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                } catch (e: Exception) {
                    result.success(false)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
