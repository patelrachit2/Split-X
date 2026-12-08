package com.example.splitx

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "splitx/pdf_download",
        ).setMethodCallHandler { call, result ->
            if (call.method != "savePdf") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                result.error(
                    "UNSUPPORTED_ANDROID_VERSION",
                    "Saving PDFs directly to Downloads requires Android 10 or newer.",
                    null,
                )
                return@setMethodCallHandler
            }

            val bytes = call.argument<ByteArray>("bytes")
            val filename = call.argument<String>("filename")
            if (bytes == null || filename.isNullOrBlank()) {
                result.error("INVALID_PDF", "PDF data or filename is missing.", null)
                return@setMethodCallHandler
            }

            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, filename)
                put(MediaStore.MediaColumns.MIME_TYPE, "application/pdf")
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    Environment.DIRECTORY_DOWNLOADS,
                )
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }

            var uri: android.net.Uri? = null
            try {
                uri = contentResolver.insert(
                    MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                    values,
                ) ?: throw IllegalStateException(
                    "Could not create the PDF in Downloads.",
                )
                contentResolver.openOutputStream(uri!!)?.use { output ->
                    output.write(bytes)
                } ?: throw IllegalStateException("Could not open the PDF file for writing.")
                contentResolver.update(
                    uri!!,
                    ContentValues().apply {
                        put(MediaStore.MediaColumns.IS_PENDING, 0)
                    },
                    null,
                    null,
                )
                result.success("Downloads/$filename")
            } catch (error: Exception) {
                uri?.let { contentResolver.delete(it, null, null) }
                result.error("PDF_SAVE_FAILED", error.message, null)
            }
        }
    }
}
