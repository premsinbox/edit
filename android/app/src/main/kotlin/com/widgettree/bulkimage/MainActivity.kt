package com.widgettree.bulkimage

import android.Manifest
import android.content.ContentValues
import android.content.pm.PackageManager
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val writer = Executors.newSingleThreadExecutor()
    private var pendingSave: Pair<List<String>, MethodChannel.Result>? = null
    private val savePermission = 4098

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ExportSharing(this, writer).register(flutterEngine)
        OutputPrinting(this, writer).register(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.widgettree.bulkimage/downloads")
            .setMethodCallHandler { call, result ->
                if (call.method != "saveDownloads") {
                    result.notImplemented()
                } else {
                    val paths = call.argument<List<String>>("paths") ?: emptyList()
                    if (paths.isEmpty()) {
                        result.error("EMPTY", "No output files are available", null)
                    } else if (pendingSave != null) {
                        result.error("BUSY", "A save is already in progress", null)
                    } else if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
                        checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) {
                        pendingSave = Pair(paths, result)
                        requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), savePermission)
                    } else {
                        saveOutputs(paths, result)
                    }
                }
            }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == savePermission) {
            val pending = pendingSave ?: return
            pendingSave = null
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) saveOutputs(pending.first, pending.second)
            else pending.second.error("DENIED", "Allow storage access to save to Downloads on this Android version", null)
        }
    }

    private fun saveOutputs(paths: List<String>, result: MethodChannel.Result) {
        writer.execute {
            val created = mutableListOf<Uri>()
            val legacyFiles = mutableListOf<File>()
            try {
                val names = paths.map { path ->
                    val source = File(path)
                    require(source.isFile) { "An output file is missing" }
                    val mime = when (source.extension.lowercase()) {
                        "png" -> "image/png"
                        "svg" -> "image/svg+xml"
                        "jpg", "jpeg" -> "image/jpeg"
                        "pdf" -> "application/pdf"
                        "zip" -> "application/zip"
                        else -> "application/octet-stream"
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        val values = ContentValues().apply {
                            put(MediaStore.Downloads.DISPLAY_NAME, source.name)
                            put(MediaStore.Downloads.MIME_TYPE, mime)
                            put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                            put(MediaStore.Downloads.IS_PENDING, 1)
                        }
                        val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                            ?: error("Downloads could not be opened")
                        created.add(uri)
                        contentResolver.openOutputStream(uri)?.use { output -> source.inputStream().use { it.copyTo(output) } }
                            ?: error("Downloads could not be written")
                        contentResolver.update(uri, ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }, null, null)
                        source.name
                    } else {
                        @Suppress("DEPRECATION")
                        val folder = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
                        check(folder.exists() || folder.mkdirs()) { "Downloads could not be created" }
                        var destination = File(folder, source.name)
                        var number = 2
                        while (destination.exists()) destination = File(folder, "${source.nameWithoutExtension} (${number++}).${source.extension}")
                        legacyFiles.add(destination)
                        source.inputStream().use { input -> destination.outputStream().use { input.copyTo(it) } }
                        android.media.MediaScannerConnection.scanFile(this, arrayOf(destination.path), arrayOf(mime), null)
                        destination.name
                    }
                }
                runOnUiThread { result.success(names) }
            } catch (error: Exception) {
                created.forEach { uri -> runCatching { contentResolver.delete(uri, null, null) } }
                legacyFiles.forEach { file -> runCatching { file.delete() } }
                runOnUiThread { result.error("SAVE_FAILED", error.message ?: "Files could not be saved", null) }
            }
        }
    }

    override fun onDestroy() {
        pendingSave?.second?.error("CANCELLED", "Save was interrupted", null)
        pendingSave = null
        writer.shutdown()
        super.onDestroy()
    }
}
