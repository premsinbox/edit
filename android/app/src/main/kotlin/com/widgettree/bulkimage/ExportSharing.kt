package com.widgettree.bulkimage

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.UUID
import java.util.concurrent.ExecutorService
import java.util.concurrent.atomic.AtomicBoolean

/** Only installed apps that accept this output's MIME type are offered. */
class ExportSharing(private val activity: Activity, private val writer: ExecutorService) {
    private val busy = AtomicBoolean(false)
    private val preferred = listOf("com.whatsapp", "com.whatsapp.w4b", "org.telegram.messenger",
        "com.google.android.gm", "com.microsoft.office.outlook", "com.samsung.android.email.provider")

    private fun mime(path: String) = when (File(path).extension.lowercase()) {
        "png" -> "image/png"
        "svg" -> "image/svg+xml"
        "jpg", "jpeg" -> "image/jpeg"
        "pdf" -> "application/pdf"
        "zip" -> "application/zip"
        else -> "application/octet-stream"
    }
    private fun intent(paths: List<String>): Intent {
        val types = paths.map(::mime).toSet()
        val type = when {
            types.size == 1 -> types.first()
            types.all { it.startsWith("image/") } -> "image/*"
            else -> "*/*"
        }
        return Intent(if (paths.size == 1) Intent.ACTION_SEND else Intent.ACTION_SEND_MULTIPLE).setType(type)
    }
    @Suppress("DEPRECATION")
    private fun supported(paths: List<String>) = activity.packageManager
        .queryIntentActivities(intent(paths), PackageManager.MATCH_DEFAULT_ONLY)
        .filter { it.activityInfo.exported && preferred.contains(it.activityInfo.packageName) }
        .distinctBy { it.activityInfo.packageName }
        .sortedBy { preferred.indexOf(it.activityInfo.packageName) }

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "com.widgettree.bulkimage/export_sharing")
            .setMethodCallHandler { call, result ->
                val paths = call.argument<List<String>>("paths") ?: emptyList()
                if (paths.isEmpty()) { result.error("EMPTY", "No output files are available", null); return@setMethodCallHandler }
                when (call.method) {
                    "targets" -> try {
                        result.success(supported(paths).take(4).map { info ->
                            val app = info.activityInfo.applicationInfo
                            val bitmap = Bitmap.createBitmap(96, 96, Bitmap.Config.ARGB_8888)
                            val drawable = app.loadIcon(activity.packageManager)
                            drawable.setBounds(0, 0, 96, 96)
                            drawable.draw(Canvas(bitmap))
                            val bytes = ByteArrayOutputStream()
                            bitmap.compress(Bitmap.CompressFormat.PNG, 100, bytes)
                            bitmap.recycle()
                            mapOf("package" to app.packageName, "label" to app.loadLabel(activity.packageManager).toString(), "icon" to bytes.toByteArray())
                        })
                    } catch (e: Exception) { result.error("TARGETS", e.message, null) }
                    "share" -> {
                        val target = call.argument<String>("package")
                        if (supported(paths).none { it.activityInfo.packageName == target }) {
                            result.error("UNAVAILABLE", "This app cannot share these files. Use Share to choose another app.", null)
                        } else if (!busy.compareAndSet(false, true)) {
                            result.error("BUSY", "Sharing is already opening", null)
                        } else {
                            writer.execute {
                                var folder: File? = null
                                try {
                                    val sources = paths.map { File(it).also { file -> require(file.isFile && file.length() > 0) { "An output file is missing. Export it again." } } }
                                    val root = File(activity.cacheDir, "export_shares").apply { mkdirs() }
                                    val cutoff = System.currentTimeMillis() - 24 * 60 * 60 * 1000L
                                    root.listFiles()?.filter { it.lastModified() < cutoff }?.forEach { it.deleteRecursively() }
                                    folder = File(root, UUID.randomUUID().toString()).apply { mkdirs() }
                                    val uris = ArrayList(sources.mapIndexed { index, file ->
                                        val destination = File(folder, "$index").apply { mkdirs() }
                                        val copy = File(destination, file.name)
                                        file.copyTo(copy)
                                        FileProvider.getUriForFile(activity, "${activity.packageName}.exports", copy)
                                    })
                                    val send = intent(paths).setPackage(target).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    if (uris.size == 1) send.putExtra(Intent.EXTRA_STREAM, uris.first())
                                    else send.putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                                    send.clipData = ClipData.newRawUri("Export files", uris.first()).apply { uris.drop(1).forEach { addItem(ClipData.Item(it)) } }
                                    activity.runOnUiThread {
                                        try { activity.startActivity(send); result.success(null) }
                                        catch (e: Exception) { folder?.deleteRecursively(); result.error("SHARE", e.message, null) }
                                        finally { busy.set(false) }
                                    }
                                } catch (e: Exception) {
                                    folder?.deleteRecursively()
                                    activity.runOnUiThread { busy.set(false); result.error("SHARE", e.message, null) }
                                }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
