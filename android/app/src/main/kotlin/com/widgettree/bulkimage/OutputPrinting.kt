package com.widgettree.bulkimage

import android.app.Activity
import android.content.Context
import android.os.Bundle
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintDocumentInfo
import android.print.PrintManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.ExecutorService

class OutputPrinting(private val activity: Activity, private val writer: ExecutorService) {
    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "com.widgettree.bulkimage/printing")
            .setMethodCallHandler { call, result ->
                if (call.method != "printPdf") { result.notImplemented(); return@setMethodCallHandler }
                try {
                    val file = File(call.argument<String>("path") ?: error("No PDF was selected"))
                    require(file.isFile && file.length() > 0) { "The PDF is missing. Export it again." }
                    val width = call.argument<Number>("widthMm")?.toDouble() ?: 210.0
                    val height = call.argument<Number>("heightMm")?.toDouble() ?: 297.0
                    require(width.isFinite() && height.isFinite() && width > 0 && height > 0) { "Choose a positive print size" }
                    val size = PrintAttributes.MediaSize("bulk-custom", "Custom size", (width / 25.4 * 1000).toInt().coerceAtLeast(1), (height / 25.4 * 1000).toInt().coerceAtLeast(1))
                    val adapter = object : PrintDocumentAdapter() {
                        override fun onLayout(oldAttributes: PrintAttributes?, newAttributes: PrintAttributes?, cancellationSignal: CancellationSignal?, callback: LayoutResultCallback, extras: Bundle?) {
                            if (cancellationSignal?.isCanceled == true) callback.onLayoutCancelled()
                            else callback.onLayoutFinished(PrintDocumentInfo.Builder(file.name).setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).setPageCount(PrintDocumentInfo.PAGE_COUNT_UNKNOWN).build(), true)
                        }
                        override fun onWrite(pages: Array<out PageRange>?, destination: ParcelFileDescriptor?, cancellationSignal: CancellationSignal?, callback: WriteResultCallback) {
                            writer.execute {
                                try {
                                    if (cancellationSignal?.isCanceled == true) { callback.onWriteCancelled(); return@execute }
                                    checkNotNull(destination) { "Print output is unavailable" }
                                    FileOutputStream(destination.fileDescriptor).use { output -> file.inputStream().use { it.copyTo(output) } }
                                    if (cancellationSignal?.isCanceled == true) callback.onWriteCancelled()
                                    else callback.onWriteFinished(arrayOf(PageRange.ALL_PAGES))
                                } catch (error: Exception) { callback.onWriteFailed(error.message ?: "The PDF could not be printed") }
                            }
                        }
                    }
                    val manager = activity.getSystemService(Context.PRINT_SERVICE) as PrintManager
                    manager.print(file.name, adapter, PrintAttributes.Builder().setMediaSize(size).setMinMargins(PrintAttributes.Margins.NO_MARGINS).build())
                    result.success(null)
                } catch (error: Exception) { result.error("PRINT_FAILED", error.message, null) }
            }
    }
}
