package com.pocketllm.pocketllm_lite

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import java.io.File
import java.io.FileOutputStream

/**
 * Renders PDF pages to JPEG images with the platform's PdfRenderer so scanned
 * pages can be read by on-device OCR. Nothing leaves the device and no
 * third-party PDF code is involved.
 *
 * The document stays open between pages, until [close] or another document.
 */
class PdfPageRenderer(private val cacheDirectory: File) {
    private var openPath: String? = null
    private var modified = 0L
    private var descriptor: ParcelFileDescriptor? = null
    private var renderer: PdfRenderer? = null

    @Synchronized
    fun pageCount(path: String): Int = document(path).pageCount

    /** Renders page [index] about [targetWidth] pixels wide and returns the image path. */
    @Synchronized
    fun renderPage(path: String, index: Int, targetWidth: Int): String {
        val renderer = document(path)
        require(index in 0 until renderer.pageCount) { "Page $index is out of range" }
        val page = renderer.openPage(index)
        try {
            val scale = targetWidth.toFloat() / page.width.toFloat()
            val width = targetWidth.coerceIn(200, 3000)
            val height = (page.height * scale).toInt().coerceIn(200, 4200)
            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            // PDFs are transparent by default. OCR needs dark text on white.
            bitmap.eraseColor(Color.WHITE)
            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
            val out = File(cacheDirectory, "pdf_page_${System.nanoTime()}.jpg")
            FileOutputStream(out).use { bitmap.compress(Bitmap.CompressFormat.JPEG, 95, it) }
            bitmap.recycle()
            return out.absolutePath
        } finally {
            // Closed explicitly: these classes only implement AutoCloseable
            // on recent Android versions.
            page.close()
        }
    }

    @Synchronized
    fun close() {
        renderer?.close()
        descriptor?.close()
        renderer = null
        descriptor = null
        openPath = null
    }

    private fun document(path: String): PdfRenderer {
        val file = File(path)
        renderer?.let { if (openPath == path && modified == file.lastModified()) return it }
        close()
        val opened = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
        try {
            return PdfRenderer(opened).also {
                descriptor = opened
                renderer = it
                openPath = path
                modified = file.lastModified()
            }
        } catch (error: Exception) {
            opened.close()
            throw error
        }
    }
}
