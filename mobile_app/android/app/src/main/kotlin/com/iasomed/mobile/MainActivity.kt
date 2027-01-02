package com.iasomed.mobile

import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity is required by local_auth for Fingerprint/Face Biometric unlock.
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val PLATFORM_CHANNEL = "com.iasomed.mobile/platform"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // Keep plugin registration intact (local_auth, image_picker, file_picker, etc.).
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PLATFORM_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSupportedAbis" -> {
                    result.success(Build.SUPPORTED_ABIS.toList())
                }

                "openExternalUrl" -> {
                    val url = call.argument<String>("url")?.trim()
                    if (url.isNullOrEmpty() || !url.startsWith("https://", ignoreCase = true)) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val uri = try {
                        Uri.parse(url)
                    } catch (_: Exception) {
                        null
                    }
                    if (uri == null || uri.scheme?.lowercase() != "https" || uri.host.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val launched = try {
                        startActivity(Intent(Intent.ACTION_VIEW, uri))
                        true
                    } catch (_: Exception) {
                        false
                    }
                    result.success(launched)
                }

                "shareText" -> {
                    val text = call.argument<String>("text")?.trim()
                    if (text.isNullOrEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val subject = call.argument<String>("subject")?.trim()
                    val chooserTitle =
                        if (subject.isNullOrEmpty()) "Share IASO Med" else subject
                    val launched = try {
                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                            if (!subject.isNullOrEmpty()) {
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                            }
                        }
                        startActivity(Intent.createChooser(sendIntent, chooserTitle))
                        true
                    } catch (_: Exception) {
                        false
                    }
                    result.success(launched)
                }

                else -> result.notImplemented()
            }
        }
    }
}
