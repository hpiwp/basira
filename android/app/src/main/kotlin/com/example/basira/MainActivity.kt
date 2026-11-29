package com.example.basira

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "basira/call")
            .setMethodCallHandler { call, result ->
                if (call.method == "callNow") {
                    val number = call.argument<String>("number") ?: ""
                    result.success(dialNow(number))
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun dialNow(number: String): Boolean {
        val clean = number.replace(Regex("[^0-9+]"), "")
        if (clean.isEmpty()) return false
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CALL_PHONE)
            != PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        return try {
            val intent = Intent(Intent.ACTION_CALL, Uri.parse("tel:$clean"))
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }
}
