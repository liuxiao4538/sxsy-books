package com.sxsy.sxsy_client

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.sxsy.sxsy_client/downloader"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveToDownloads" -> {
                        try {
                            val fileName = call.argument<String>("fileName")
                                ?: throw IllegalArgumentException("fileName 缺失")
                            @Suppress("UNCHECKED_CAST")
                            val raw = call.argument<ByteArray>("bytes")
                                ?: call.argument<List<Int>>("bytes")?.let {
                                    ByteArray(it.size) { i -> it[i].toByte() }
                                }
                                ?: throw IllegalArgumentException("bytes 缺失")
                            val subDir = (call.argument<String>("subDir") ?: "").trim('/')
                            val path = saveToDownloads(fileName, raw, subDir)
                            result.success(path)
                        } catch (e: Exception) {
                            result.error("SAVE_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /// 通过 MediaStore 写入公共 Download，返回可展示的真实绝对路径。
    private fun saveToDownloads(fileName: String, bytes: ByteArray, subDir: String): String {
        val safe = fileName.replace(Regex("[\\\\/:*?\"<>|]"), "_")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            // Android 10+：必须用 MediaStore，File 直写公共目录会被分区存储拒绝
            val relative = if (subDir.isEmpty())
                Environment.DIRECTORY_DOWNLOADS
            else
                "${Environment.DIRECTORY_DOWNLOADS}/$subDir"
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, safe)
                put(MediaStore.Downloads.MIME_TYPE, "*/*")
                put(MediaStore.Downloads.RELATIVE_PATH, relative)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(
                MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                values
            ) ?: throw IllegalStateException("MediaStore 插入失败")
            try {
                contentResolver.openOutputStream(uri)?.use { out ->
                    out.write(bytes)
                    out.flush()
                } ?: throw IllegalStateException("无法打开下载文件输出流")
            } finally {
                values.clear()
                values.put(MediaStore.Downloads.IS_PENDING, 0)
                contentResolver.update(uri, values, null, null)
            }
            val base = Environment.getExternalStoragePublicDirectory(
                Environment.DIRECTORY_DOWNLOADS
            ).absolutePath
            return if (subDir.isEmpty()) "$base/$safe" else "$base/$subDir/$safe"
        } else {
            // Android 9 及以下：公共目录可直接写
            val dir = java.io.File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                subDir
            )
            if (!dir.exists()) dir.mkdirs()
            val file = java.io.File(dir, safe)
            file.writeBytes(bytes)
            return file.absolutePath
        }
    }
}
