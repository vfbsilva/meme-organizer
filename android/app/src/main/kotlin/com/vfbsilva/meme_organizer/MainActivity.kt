package com.vfbsilva.meme_organizer

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.vfbsilva.meme_organizer/file_reader"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "readFile" -> {
                        val path = call.argument<String>("path") ?: run {
                            result.error("NO_PATH", "No path provided", null)
                            return@setMethodCallHandler
                        }
                        android.util.Log.d("MemeOrg", "readFile called: $path")
                        try {
                            val file = File(path)
                            android.util.Log.d("MemeOrg", "exists: ${file.exists()}, canRead: ${file.canRead()}, length: ${file.length()}")

                            // Try FileProvider
                            try {
                                val uri = androidx.core.content.FileProvider.getUriForFile(
                                    this@MainActivity,
                                    "com.vfbsilva.meme_organizer.fileprovider",
                                    file
                                )
                                android.util.Log.d("MemeOrg", "FileProvider URI: $uri")
                                val inputStream = contentResolver.openInputStream(uri)
                                if (inputStream != null) {
                                    val content = inputStream.bufferedReader().readText()
                                    inputStream.close()
                                    android.util.Log.d("MemeOrg", "FileProvider read OK: ${content.length} bytes")
                                    result.success(content)
                                    return@setMethodCallHandler
                                }
                            } catch (e: Exception) {
                                android.util.Log.d("MemeOrg", "FileProvider failed: ${e.message}")
                            }

                            if (file.exists()) {
                                val content = file.readText()
                                android.util.Log.d("MemeOrg", "direct read OK: ${content.length} bytes")
                                result.success(content)
                            } else {
                                result.error("NOT_FOUND", "File not found: $path", null)
                            }
                        } catch (e: Exception) {
                            android.util.Log.d("MemeOrg", "exception: ${e.message}")
                            result.error("EXCEPTION", e.message ?: "Unknown", null)
                        }
                    }
                    "listDir" -> {
                        val path = call.argument<String>("path") ?: run {
                            result.error("NO_PATH", "No path provided", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val dir = File(path)
                            if (dir.exists() && dir.isDirectory) {
                                val files = dir.listFiles()?.map { it.name } ?: listOf<String>()
                                android.util.Log.d("MemeOrg", "listDir $path: ${files.size} files")
                                result.success(files)
                            } else {
                                result.error("NOT_DIR", "Not a directory: $path", null)
                            }
                        } catch (e: Exception) {
                            result.error("EXCEPTION", e.message ?: "Unknown", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
