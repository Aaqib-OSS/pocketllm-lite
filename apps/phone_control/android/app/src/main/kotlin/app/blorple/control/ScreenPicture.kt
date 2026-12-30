package app.blorple.control

import android.accessibilityservice.AccessibilityService
import android.graphics.Bitmap
import android.graphics.Paint
import android.graphics.Picture
import android.graphics.Rect
import android.view.Choreographer
import android.view.Display
import java.io.ByteArrayOutputStream
import kotlin.coroutines.resume
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.asExecutor
import kotlinx.coroutines.delay
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withTimeoutOrNull

/** When a reading comes with a picture. The names are those of the Dart side. */
enum class ScreenImage {
    NEVER,

    /** When the list of controls says too little about the screen. */
    WHEN_NEEDED,
    ALWAYS;

    companion object {
        fun of(name: String?) = when (name) {
            "always" -> ALWAYS
            "whenNeeded" -> WHEN_NEEDED
            else -> NEVER
        }
    }
}

/** Waits until [count] more frames were drawn, on the main thread. */
suspend fun frames(count: Int) {
    // A screen that is off draws none.
    withTimeoutOrNull(count * 40L) {
        repeat(count) {
            suspendCancellableCoroutine { drawn ->
                Choreographer.getInstance().postFrameCallback { if (drawn.isActive) drawn.resume(Unit) }
            }
        }
    }
}

/** Takes pictures of the screen, small enough for a model. */
class ScreenPicture(private val service: AccessibilityService) {
    private class Shot(val jpeg: ByteArray?, val tooSoon: Boolean = false)

    /** The screen as a JPEG, or null when Android or the app does not allow one. */
    suspend fun take(): ByteArray? {
        // Android takes only so many a second.
        repeat(4) {
            val shot = shoot()
            if (!shot.tooSoon) return shot.jpeg
            delay(300)
        }
        return null
    }

    private suspend fun shoot(): Shot = suspendCancellableCoroutine { done ->
        service.takeScreenshot(
            Display.DEFAULT_DISPLAY,
            Dispatchers.Default.asExecutor(),
            object : AccessibilityService.TakeScreenshotCallback {
                override fun onSuccess(shot: AccessibilityService.ScreenshotResult) {
                    val jpeg = try {
                        jpeg(shot)
                    } catch (_: RuntimeException) {
                        null
                    }
                    if (done.isActive) done.resume(Shot(jpeg))
                }

                override fun onFailure(error: Int) {
                    val soon = error == AccessibilityService.ERROR_TAKE_SCREENSHOT_INTERVAL_TIME_SHORT
                    if (done.isActive) done.resume(Shot(null, soon))
                }
            },
        )
    }

    /** Draws it small straight away; a full copy would take 10 MB or more. */
    private fun jpeg(shot: AccessibilityService.ScreenshotResult): ByteArray? = shot.hardwareBuffer.use { buffer ->
        val full = Bitmap.wrapHardwareBuffer(buffer, shot.colorSpace) ?: return null
        val scale = minOf(1f, EDGE / maxOf(full.width, full.height))
        val width = (full.width * scale).toInt().coerceAtLeast(1)
        val height = (full.height * scale).toInt().coerceAtLeast(1)
        val drawing = Picture()
        drawing.beginRecording(width, height)
            .drawBitmap(full, null, Rect(0, 0, width, height), Paint(Paint.FILTER_BITMAP_FLAG))
        drawing.endRecording()
        val small = Bitmap.createBitmap(drawing, width, height, Bitmap.Config.ARGB_8888)
        full.recycle()
        val bytes = ByteArrayOutputStream(150_000)
        small.compress(Bitmap.CompressFormat.JPEG, 70, bytes)
        small.recycle()
        bytes.toByteArray()
    }

    private companion object {
        const val EDGE = 1024f
    }
}
