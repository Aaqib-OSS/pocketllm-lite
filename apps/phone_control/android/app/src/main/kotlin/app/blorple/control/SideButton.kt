package app.blorple.control

import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.Point
import android.graphics.Rect
import android.os.Bundle
import android.os.SystemClock
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowInsets
import android.view.WindowManager
import android.view.accessibility.AccessibilityNodeInfo
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.random.Random

/**
 * A small button at the edge of the screen, over every app, to give a task
 * without opening Phone control. It is off until the user wants it, and can be
 * dragged along both edges.
 *
 * It has the pointer's face. Now and then it blinks or looks around, and after a
 * while without the user it falls asleep. It draws nothing in between, since it
 * is there all day.
 */
@SuppressLint("ViewConstructor")
class SideButton(context: Context, private val onTap: () -> Unit) : View(context) {
    companion object {
        private const val SIZE = 56

        /** It sleeps after this long without the user. */
        private const val SLEEPY_MILLIS = 40_000L

        private fun settings(context: Context) =
            context.getSharedPreferences("side", Context.MODE_PRIVATE)

        fun isWanted(context: Context) = settings(context).getBoolean("on", false)

        fun want(context: Context, on: Boolean) =
            settings(context).edit().putBoolean("on", on).apply()
    }

    private val windows = context.getSystemService(WindowManager::class.java)
    private val settings = settings(context)
    private val dp = resources.displayMetrics.density
    private val size = (SIZE * dp).toInt()
    private val slop = ViewConfiguration.get(context).scaledTouchSlop
    private val face = Face(context)
    private val zed = Path()
    private var idleSince = 0L
    private val alive = Runnable { live() }
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.rgb(24, 24, 27) }
    private val edge = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.rgb(113, 113, 122)
        style = Paint.Style.STROKE
        strokeWidth = dp
    }

    private val sleep = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE
        style = Paint.Style.STROKE
        strokeWidth = 1.4f * dp
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }

    /** At the right edge, and how far down, from 0 to 1. */
    private var right = settings.getBoolean("right", true)
    private var down = settings.getFloat("down", .4f)
    private var fingerX = 0f
    private var fingerY = 0f
    private var startX = 0
    private var startY = 0
    private var dragged = false
    private var glide: ValueAnimator? = null

    private val params = WindowManager.LayoutParams(
        size,
        size,
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.LEFT
        fitInsetsTypes = 0
        // Its place is counted from the edge of the screen, also beside a cutout.
        layoutInDisplayCutoutMode =
            WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        title = "Blorple"
    }

    init {
        contentDescription = context.getString(R.string.phone_control_label)
        isClickable = true
        isFocusable = true
        alpha = .8f
        setOnClickListener {
            performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            onTap()
        }
    }

    fun show() {
        if (isAttachedToWindow) return
        place()
        try {
            windows.addView(this, params)
        } catch (_: WindowManager.BadTokenException) {
            return // The service was switched off a moment ago.
        }
        wake()
        feel(Mood.HAPPY, 900)
    }

    /** Where it is on the screen, if it is there. */
    val middle get() = if (isAttachedToWindow) Point(params.x + size / 2, params.y + size / 2) else null

    private fun feel(mood: Mood, millis: Long) {
        face.feel(mood, millis, SystemClock.uptimeMillis())
        invalidate()
        postDelayed({ invalidate() }, millis + 20)
    }

    private fun wake() {
        idleSince = SystemClock.uptimeMillis()
        face.mood = Mood.CALM
        face.target = null
        invalidate()
        removeCallbacks(alive)
        postDelayed(alive, Face.nextBlink())
    }

    /** One small sign of life, then the next one is planned. */
    private fun live() {
        if (!isAttachedToWindow || !ValueAnimator.areAnimatorsEnabled()) return
        if (SystemClock.uptimeMillis() - idleSince > SLEEPY_MILLIS) {
            face.target = null
            face.mood = Mood.ASLEEP
            return invalidate()
        }
        when {
            face.target != null -> face.target = null
            // Mostly at what is on the screen.
            Random.nextInt(3) == 0 ->
                face.target = (if (right) -.9f else .9f) to Random.nextFloat() * 1.6f - .8f
            else -> face.blink()
        }
        invalidate()
        postDelayed(alive, if (face.target != null) 1_100 else Face.nextBlink())
    }

    fun remove() {
        glide?.cancel()
        removeCallbacks(alive)
        if (isAttachedToWindow) windows.removeViewImmediate(this)
    }

    private fun room(): Rect {
        val screen = windows.currentWindowMetrics
        val bars = screen.windowInsets.getInsetsIgnoringVisibility(
            WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
        )
        return Rect(screen.bounds).apply { inset(bars) }
    }

    private fun place() {
        val room = room()
        params.x = if (right) room.right - size else room.left
        params.y = room.top + ((room.height() - size) * down).toInt()
    }

    private fun move(x: Int, y: Int) {
        if (!isAttachedToWindow) return
        params.x = x
        params.y = y
        windows.updateViewLayout(this, params)
    }

    private fun settle(right: Boolean, down: Float) {
        this.right = right
        this.down = down.coerceIn(0f, 1f)
        settings.edit().putBoolean("right", right).putFloat("down", this.down).apply()
        val fromX = params.x
        val fromY = params.y
        place()
        val toX = params.x
        val toY = params.y
        if (!ValueAnimator.areAnimatorsEnabled()) return move(toX, toY)
        glide = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 180
            addUpdateListener {
                val at = it.animatedValue as Float
                move((fromX + (toX - fromX) * at).toInt(), (fromY + (toY - fromY) * at).toInt())
            }
            start()
        }
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        super.onLayout(changed, left, top, right, bottom)
        // Or a drag away from the edge would be Android's back gesture.
        systemGestureExclusionRects = listOf(Rect(0, 0, width, height))
    }

    override fun onConfigurationChanged(now: Configuration) {
        super.onConfigurationChanged(now)
        place()
        move(params.x, params.y)
    }

    override fun onDraw(canvas: Canvas) {
        val c = width / 2f
        canvas.drawCircle(c, c, 22 * dp, fill)
        canvas.drawCircle(c, c, 22 * dp, edge)
        face.step(SystemClock.uptimeMillis())
        val size = 32 * dp / Face.HEIGHT
        canvas.save()
        canvas.rotate(face.tilt, c, c)
        canvas.translate(c - Face.WIDTH * size / 2f, c - Face.HEIGHT * size / 2f + face.drop * size)
        canvas.scale(size, size)
        face.draw(canvas, big = 1.45f)
        canvas.restore()
        if (face.now == Mood.ASLEEP) {
            val x = c + 12 * dp
            val y = c - 13 * dp
            val r = 2.6f * dp
            zed.rewind()
            zed.moveTo(x - r, y - r)
            zed.lineTo(x + r, y - r)
            zed.lineTo(x - r, y + r)
            zed.lineTo(x + r, y + r)
            canvas.drawPath(zed, sleep)
        }
        if (!face.settled) postInvalidateOnAnimation()
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(event: MotionEvent): Boolean {
        // Refuse touches that passed through another app's window.
        if (event.flags and MotionEvent.FLAG_WINDOW_IS_OBSCURED != 0) return true
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                glide?.cancel()
                alpha = 1f
                wake()
                feel(Mood.SURPRISED, 400)
                dragged = false
                fingerX = event.rawX
                fingerY = event.rawY
                startX = params.x
                startY = params.y
            }
            MotionEvent.ACTION_MOVE -> {
                val x = event.rawX - fingerX
                val y = event.rawY - fingerY
                if (hypot(x, y) > slop) dragged = true
                if (!dragged) return true
                val room = room()
                // Looks back at where it is dragged away from.
                face.target = Face.towards(-x, -y)
                feel(Mood.SURPRISED, 300)
                move(
                    (startX + x.toInt()).coerceIn(room.left, room.right - size),
                    (startY + y.toInt()).coerceIn(room.top, room.bottom - size),
                )
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                alpha = .8f
                if (dragged) {
                    wake()
                    feel(Mood.HAPPY, 900)
                    val room = room()
                    val middle = params.x + size / 2
                    settle(
                        right = abs(room.right - middle) < abs(middle - room.left),
                        down = (params.y - room.top) / (room.height() - size).toFloat(),
                    )
                } else if (event.actionMasked == MotionEvent.ACTION_UP) {
                    performClick()
                }
            }
        }
        return true
    }

    // A screen reader moves it with an action instead of dragging.
    override fun onInitializeAccessibilityNodeInfo(info: AccessibilityNodeInfo) {
        super.onInitializeAccessibilityNodeInfo(info)
        info.className = "android.widget.Button"
        val words = if (down < .5f) R.string.bar_move_down else R.string.bar_move_up
        info.addAction(
            AccessibilityNodeInfo.AccessibilityAction(R.id.move_bar, context.getString(words)),
        )
    }

    override fun performAccessibilityAction(action: Int, args: Bundle?): Boolean {
        if (action != R.id.move_bar) return super.performAccessibilityAction(action, args)
        settle(right, if (down < .5f) .8f else .15f)
        return true
    }
}
