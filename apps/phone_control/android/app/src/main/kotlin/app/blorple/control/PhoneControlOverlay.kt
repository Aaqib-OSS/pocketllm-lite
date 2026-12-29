package app.blorple.control

import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.InsetDrawable
import android.graphics.drawable.LayerDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Bundle
import android.os.SystemClock
import android.text.InputFilter
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowInsets
import android.view.WindowManager
import android.view.accessibility.AccessibilityManager
import android.view.accessibility.AccessibilityNodeInfo
import android.view.animation.OvershootInterpolator
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import kotlin.math.hypot

/**
 * What the user sees over other apps while a task runs: the glow around the
 * screen, the pointer, and a bar with what is happening, Pause, Stop, a way to
 * add an instruction, and the questions only the user may answer.
 *
 * The user's touches are held back while Blorple works. They go through while
 * it is paused, asks something, or has ended.
 *
 * The bar goes where the user drags it, and a tap makes it a small pill that
 * still has Pause and Stop. It opens by itself for a question or a result.
 *
 * It is white on near-black whatever the app below looks like. Every state has
 * its own sign and words, never only a colour, and text follows Android's font
 * size.
 */
@SuppressLint("ViewConstructor")
class PhoneControlOverlay(
    private val context: Context,
    private val onStop: () -> Unit,
    private val onSaid: (String) -> Unit,
    private val onPaused: (Boolean) -> Unit,
) {
    private val windows = context.getSystemService(WindowManager::class.java)
    private val density = context.resources.displayMetrics.density
    private val bigText = context.resources.configuration.fontScale > 1.25f
    private val sign = StateSign(context)
    private val message = text(16f)
    private val detail = text(15f)
    private val tell = SignButton(Glyph.KEYBOARD) { openInput() }
    private val mic = SignButton(Glyph.MIC) { onMic() }
    private val pause = SignButton(Glyph.PAUSE) { setPaused(!paused) }
    private val stop = SignButton(Glyph.STOP) { stopNow() }
    private val answers = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
    private val input = object : EditText(context) {
        /** The keyboard only opens for a window that has the focus, which comes late. */
        override fun onWindowFocusChanged(focused: Boolean) {
            super.onWindowFocusChanged(focused)
            if (!focused || visibility != View.VISIBLE) return
            post {
                context.getSystemService(InputMethodManager::class.java)
                    .showSoftInput(this, InputMethodManager.SHOW_IMPLICIT)
            }
        }
    }
    private val sizeSign = SizeSign(context)

    /** What is going on. A tap makes the bar small, or large again. */
    private val face = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL }
    private val top = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL }

    /** Large text needs the whole width; the buttons go below it. */
    private val buttons = if (bigText) LinearLayout(context).apply { gravity = Gravity.END } else top

    /** A long question scrolls instead of pushing the buttons off the screen. */
    private val scroller = object : ScrollView(context) {
        override fun onMeasure(width: Int, height: Int) {
            val most = resources.displayMetrics.heightPixels * 2 / 5
            super.onMeasure(width, MeasureSpec.makeMeasureSpec(most, MeasureSpec.AT_MOST))
        }

        // With nothing to scroll, a touch is for the bar.
        @SuppressLint("ClickableViewAccessibility")
        override fun onTouchEvent(event: MotionEvent) = scrolls && super.onTouchEvent(event)

        val scrolls get() = canScrollVertically(1) || canScrollVertically(-1)
    }

    /**
     * One line while the user speaks: a button to mute, their words, and one to
     * take it back. Each stands alone, over the light at the bottom.
     */
    private val talk = LinearLayout(context).apply {
        gravity = Gravity.CENTER_VERTICAL
        visibility = View.GONE
    }
    private val mute = SignButton(Glyph.MUTE, alone = true) { onMute() }
    private val said = SpokenText(context)
    private val saidScroller = object : ScrollView(context) {
        override fun onMeasure(width: Int, height: Int) =
            super.onMeasure(width, MeasureSpec.makeMeasureSpec(dp(112), MeasureSpec.AT_MOST))

        /** Keeps the newest words in sight. */
        override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
            super.onLayout(changed, l, t, r, b)
            scrollTo(0, said.height)
        }
    }
    private val send = SignButton(Glyph.SEND, alone = true) { onMic() }
    private val cancel = SignButton(Glyph.STOP, alone = true) { stopNow() }
    private val bar = Bar(context)
    private val outline = outlineView()
    private val hideOutline = Runnable { outline.visibility = View.GONE }

    private val glow = EdgeGlow(context, windows) { x, y ->
        mascot.touched(x, y)
        // The screen is taken. Show where to get it back.
        pause.nudge()
    }

    /** Set by Pause and Stop. Nothing may be touched from that moment on. */
    @Volatile
    var halted = false
        private set
    private var paused = false

    /** Paused only while an instruction is typed. */
    private var typing = false

    /** Shows where the task is on the screen. */
    val mascot = Mascot(context, windows)
    private var answer: ((Int) -> Unit)? = null

    /** Starts to listen, or ends listening when the user has said it all. */
    private var onMic: () -> Unit = {}
    private var onMute: () -> Unit = {}
    private var shown = false

    private val settings = context.getSharedPreferences("bar", Context.MODE_PRIVATE)

    /** Where the user wants the bar, and whether as a pill. */
    private var home = BarPlace(settings.getBoolean("top", true), settings.getInt("gap", dp(40)))
    private var pillX = settings.getInt("x", dp(10))
    private var small = settings.getBoolean("small", false)

    /** False while it is at the other end to leave a control free. */
    private var atHome = true

    /** A pill now. Questions and results always have the whole bar. */
    private var pill = false
    private var keyboardHeight = 0
    private var askedAt = 0L

    /** What Blorple is doing, shown again after a question is answered. */
    private var step = context.getString(R.string.bar_starting)

    private fun dp(value: Int) = (value * density).toInt()

    private inner class Bar(context: Context) : LinearLayout(context) {
        private val slop = ViewConfiguration.get(context).scaledTouchSlop
        private val grip = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(161, 161, 170)
            strokeWidth = dp(3).toFloat()
            strokeCap = Paint.Cap.ROUND
        }
        private var fingerX = 0f
        private var fingerY = 0f
        private var startX = 0
        private var startY = 0

        /** This touch scrolls a question or edits text, or its drag is over. */
        private var kept = false
        var dragged = false
            private set

        init {
            setWillNotDraw(false)
        }

        override fun onDraw(canvas: Canvas) {
            if (talking) return
            val half = dp(12).toFloat()
            canvas.drawLine(width / 2f - half, dp(6).toFloat(), width / 2f + half, dp(6).toFloat(), grip)
        }

        override fun dispatchTouchEvent(event: MotionEvent): Boolean {
            // Refuse touches that passed through another app's window.
            if (event.flags and MotionEvent.FLAG_WINDOW_IS_OBSCURED != 0) return true
            return super.dispatchTouchEvent(event)
        }

        override fun onInterceptTouchEvent(event: MotionEvent): Boolean {
            follow(event)
            return dragged
        }

        @SuppressLint("ClickableViewAccessibility")
        override fun onTouchEvent(event: MotionEvent): Boolean {
            follow(event)
            return true
        }

        private fun follow(event: MotionEvent) {
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    fingerX = event.rawX
                    fingerY = event.rawY
                    val at = IntArray(2)
                    getLocationOnScreen(at)
                    startX = at[0]
                    startY = at[1]
                    kept = talking || on(input, event) || scroller.scrolls && on(scroller, event)
                }
                MotionEvent.ACTION_MOVE -> {
                    val x = event.rawX - fingerX
                    val y = event.rawY - fingerY
                    if (!dragged && !kept && hypot(x, y) > slop) {
                        dragged = true
                        performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
                    }
                    if (dragged) drag(startX + x.toInt(), startY + y.toInt())
                }
                MotionEvent.ACTION_POINTER_UP, MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    kept = true
                    if (!dragged) return
                    dragged = false
                    drop()
                }
            }
        }

        private fun on(view: View, event: MotionEvent): Boolean {
            if (view.visibility != VISIBLE) return false
            val area = Rect()
            return view.getGlobalVisibleRect(area) && area.contains(event.x.toInt(), event.y.toInt())
        }

        override fun onConfigurationChanged(now: Configuration) {
            super.onConfigurationChanged(now)
            place()
        }
    }

    private enum class State { READY, WORKING, LISTENING, THINKING, PAUSED, ASKING, DONE, FAILED }

    /** A small sign for what is going on. It moves only while Blorple works. */
    private class StateSign(context: Context) : View(context) {
        private val face = Face(context).apply { mood = Mood.CURIOUS }
        private var blinkAt = 0L
        private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        private val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
        private val letter = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(24, 24, 27)
            textAlign = Paint.Align.CENTER
            typeface = Typeface.DEFAULT_BOLD
        }
        private val tick = Path()
        private var phase = 0f

        /** The app Blorple works in, inside the ring. */
        var app: Drawable? = null
            set(value) {
                field = value
                invalidate()
            }

        // Follows Android's "Remove animations": it then stands still.
        private val turn = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 1600
            repeatCount = ValueAnimator.INFINITE
            addUpdateListener {
                phase = it.animatedValue as Float
                invalidate()
            }
        }

        var state = State.WORKING
            set(value) {
                field = value
                val moves = (value == State.WORKING || value == State.READY) &&
                    ValueAnimator.areAnimatorsEnabled()
                if (moves && !turn.isStarted) turn.start()
                if (!moves) turn.cancel()
                invalidate()
            }

        init {
            importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        }

        override fun onDetachedFromWindow() {
            turn.cancel()
            super.onDetachedFromWindow()
        }

        override fun onDraw(canvas: Canvas) {
            val c = width / 2f
            val r = c * .8f
            if (state == State.READY) {
                val time = SystemClock.uptimeMillis()
                if (time >= blinkAt) {
                    if (blinkAt > 0) face.blink()
                    blinkAt = time + Face.nextBlink()
                }
                face.step(time)
                val size = height / Face.HEIGHT.toFloat()
                canvas.translate((width - Face.WIDTH * size) / 2f, 0f)
                canvas.scale(size, size)
                face.draw(canvas, big = 1.3f)
                return
            }
            line.color = if (state == State.DONE) letter.color else Color.WHITE
            if (state == State.WORKING) {
                val icon = app
                val ring = if (icon == null) r else c * .93f
                line.strokeWidth = c * if (icon == null) .2f else .13f
                line.alpha = 90
                canvas.drawCircle(c, c, ring, line)
                line.alpha = 255
                canvas.drawArc(c - ring, c - ring, c + ring, c + ring, phase * 360f - 90f, 100f, false, line)
                if (icon != null) {
                    val half = (c * .68f).toInt()
                    icon.setBounds(c.toInt() - half, c.toInt() - half, c.toInt() + half, c.toInt() + half)
                    icon.draw(canvas)
                }
                return
            }
            canvas.drawCircle(c, c, r, fill)
            if (state == State.PAUSED) {
                line.color = letter.color
                line.strokeWidth = c * .22f
                for (x in listOf(c - r * .28f, c + r * .28f)) {
                    canvas.drawLine(x, c - r * .34f, x, c + r * .34f, line)
                }
                return
            }
            if (state == State.DONE) {
                line.strokeWidth = c * .2f
                tick.rewind()
                tick.moveTo(c - r * .42f, c + r * .02f)
                tick.lineTo(c - r * .08f, c + r * .36f)
                tick.lineTo(c + r * .46f, c - r * .32f)
                canvas.drawPath(tick, line)
                return
            }
            letter.textSize = r * 1.35f
            val y = c - (letter.ascent() + letter.descent()) / 2
            canvas.drawText(if (state == State.ASKING) "?" else "!", c, y, letter)
        }
    }

    /** Two arrows that point together, or apart once the bar is small. */
    private inner class SizeSign(context: Context) : View(context) {
        private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(212, 212, 216)
            style = Paint.Style.STROKE
            strokeWidth = dp(2).toFloat()
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }

        init {
            importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        }

        override fun onDraw(canvas: Canvas) {
            val c = width / 2f
            val far = c - dp(1)
            val near = dp(2).toFloat()
            for (side in listOf(1f, -1f)) {
                val tip = side * if (pill) far else near
                val tail = side * if (pill) near else far
                val arm = side * if (pill) -far * .6f else far * .6f
                canvas.drawLine(c + tail, c - tail, c + tip, c - tip, line)
                canvas.drawLine(c + tip, c - tip, c + tip + arm, c - tip, line)
                canvas.drawLine(c + tip, c - tip, c + tip, c - tip - arm, line)
            }
        }
    }

    private enum class Glyph { KEYBOARD, MIC, MUTE, MUTED, SEND, PAUSE, PLAY, STOP }

    /**
     * A round button with a sign. Its words are for screen readers. One that
     * stands [alone] is larger and looks like a small bar.
     */
    private inner class SignButton(
        sign: Glyph,
        private val alone: Boolean = false,
        onTap: () -> Unit,
    ) : View(context) {
        private val back = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (alone) Color.rgb(24, 24, 27) else Color.rgb(63, 63, 70)
        }
        private val rim = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(113, 113, 122)
            style = Paint.Style.STROKE
            strokeWidth = dp(1).toFloat()
        }
        private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            style = Paint.Style.STROKE
            strokeWidth = dp(2).toFloat()
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        private val triangle = Path()

        var glyph = sign
            set(value) {
                field = value
                contentDescription = name(value)
                invalidate()
            }

        init {
            contentDescription = name(sign)
            background = ripple(null)
            role(this)
            setOnClickListener {
                performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                onTap()
            }
        }

        private fun name(glyph: Glyph) = when (glyph) {
            Glyph.KEYBOARD -> context.getString(R.string.bar_tell)
            Glyph.MIC -> context.getString(R.string.bar_talk)
            Glyph.MUTE -> context.getString(R.string.bar_mute)
            Glyph.MUTED -> context.getString(R.string.bar_unmute)
            Glyph.SEND -> context.getString(R.string.bar_send)
            Glyph.PAUSE -> context.getString(R.string.bar_pause)
            Glyph.PLAY -> context.getString(R.string.bar_resume)
            Glyph.STOP -> context.getString(R.string.bar_stop)
        }

        /** Draws the eye to this button. */
        fun nudge() {
            performHapticFeedback(HapticFeedbackConstants.REJECT)
            if (!ValueAnimator.areAnimatorsEnabled()) return
            animate().cancel()
            scaleX = 1.35f
            scaleY = 1.35f
            animate().scaleX(1f).scaleY(1f)
                .setInterpolator(OvershootInterpolator(3f)).setDuration(420)
        }

        override fun onDraw(canvas: Canvas) {
            val x = width / 2f
            val y = height / 2f
            if (glyph != Glyph.KEYBOARD) {
                // White where the user has to see it: muted, or ready to send.
                val stands = glyph == Glyph.MUTED || glyph == Glyph.SEND
                back.color = when {
                    stands -> Color.WHITE
                    alone -> Color.rgb(24, 24, 27)
                    else -> Color.rgb(63, 63, 70)
                }
                line.color = if (stands) Color.rgb(24, 24, 27) else Color.WHITE
                canvas.drawCircle(x, y, if (alone) x - dp(1) else dp(18).toFloat(), back)
                if (alone && !stands) canvas.drawCircle(x, y, x - dp(1), rim)
                line.strokeWidth = dp(5) / 2f
                val s = (if (alone) 6 else 5) * density
                when (glyph) {
                    Glyph.MIC, Glyph.MUTE, Glyph.MUTED -> {
                        canvas.drawRoundRect(x - s * .6f, y - s * 1.5f, x + s * .6f, y + s * .4f, s, s, line)
                        canvas.drawArc(x - s * 1.2f, y - s * 1.1f, x + s * 1.2f, y + s * 1.1f, 15f, 150f, false, line)
                        canvas.drawLine(x, y + s * 1.1f, x, y + s * 1.7f, line)
                        if (glyph == Glyph.MUTED) {
                            // The line stands free of the microphone it crosses.
                            line.color = back.color
                            line.strokeWidth = dp(7).toFloat()
                            canvas.drawLine(x - s * 1.4f, y - s * 1.5f, x + s * 1.4f, y + s * 1.5f, line)
                            line.color = Color.rgb(24, 24, 27)
                            line.strokeWidth = dp(5) / 2f
                            canvas.drawLine(x - s * 1.4f, y - s * 1.5f, x + s * 1.4f, y + s * 1.5f, line)
                        }
                    }
                    Glyph.SEND -> {
                        canvas.drawLine(x, y + s * 1.2f, x, y - s * 1.2f, line)
                        canvas.drawLine(x, y - s * 1.2f, x - s, y - s * .2f, line)
                        canvas.drawLine(x, y - s * 1.2f, x + s, y - s * .2f, line)
                    }
                    Glyph.STOP -> {
                        canvas.drawLine(x - s, y - s, x + s, y + s, line)
                        canvas.drawLine(x + s, y - s, x - s, y + s, line)
                    }
                    Glyph.PLAY -> {
                        triangle.rewind()
                        triangle.moveTo(x - s * .7f, y - s * 1.2f)
                        triangle.lineTo(x + s * 1.2f, y)
                        triangle.lineTo(x - s * .7f, y + s * 1.2f)
                        triangle.close()
                        canvas.drawPath(triangle, line)
                    }
                    else -> for (at in listOf(x - s * .8f, x + s * .8f)) {
                        canvas.drawLine(at, y - s * 1.1f, at, y + s * 1.1f, line)
                    }
                }
                return
            }
            val w = dp(11).toFloat()
            val h = dp(8).toFloat()
            canvas.drawRoundRect(x - w, y - h, x + w, y + h, dp(3).toFloat(), dp(3).toFloat(), line)
            for (i in -1..1) canvas.drawPoint(x + i * w * .55f, y - h * .35f, line)
            canvas.drawLine(x - w * .45f, y + h * .4f, x + w * .45f, y + h * .4f, line)
        }
    }

    private val params = WindowManager.LayoutParams(
        WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.LEFT
        // It keeps clear of the system bars itself, wherever it is put.
        fitInsetsTypes = 0
        // Its place is counted from the edge of the screen, also beside a cutout.
        layoutInDisplayCutoutMode =
            WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        title = "Blorple"
    }

    private val outlineParams = WindowManager.LayoutParams(
        1,
        1,
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.LEFT
        layoutInDisplayCutoutMode =
            WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
    }

    init {
        bar.orientation = LinearLayout.VERTICAL
        bar.setPadding(dp(8), dp(12), dp(10), dp(8))
        bar.background = plate()
        // One stop for a screen reader, which reads new steps and questions.
        val words = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
            addView(message)
            addView(detail, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        }
        detail.apply {
            setPadding(dp(12), dp(8), dp(12), dp(8))
            background = GradientDrawable().apply {
                setColor(Color.rgb(63, 63, 70))
                cornerRadius = dp(14).toFloat()
            }
            visibility = View.GONE
        }
        input.apply {
            setTextColor(Color.WHITE)
            setHintTextColor(Color.LTGRAY)
            textSize = 16f
            hint = context.getString(R.string.bar_tell)
            filters = arrayOf(InputFilter.LengthFilter(500))
            imeOptions = EditorInfo.IME_ACTION_SEND
            setSingleLine()
            minHeight = dp(52)
            visibility = View.GONE
            setOnEditorActionListener { _, action, _ ->
                if (action == EditorInfo.IME_ACTION_SEND) submit()
                true
            }
        }
        face.apply {
            minimumHeight = dp(48)
            setPadding(dp(8), 0, dp(4), 0)
            setOnClickListener {
                performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                small = !small
                settings.edit().putBoolean("small", small).apply()
                idle()
            }
            addView(sign, LinearLayout.LayoutParams(dp(32), dp(32)).apply { marginEnd = dp(8) })
            addView(
                sizeSign,
                LinearLayout.LayoutParams(dp(16), dp(16)).apply { marginEnd = dp(8) },
            )
            addView(scroller.apply { addView(words) }, LinearLayout.LayoutParams(0, -2, 1f))
        }
        movable(face)
        movable(message)
        top.addView(face, LinearLayout.LayoutParams(0, -2, 1f))
        bar.addView(top, LinearLayout.LayoutParams(-1, -2))
        for (one in listOf(tell, mic, pause, stop)) {
            buttons.addView(one, LinearLayout.LayoutParams(dp(48), dp(48)))
        }
        if (bigText) bar.addView(buttons, LinearLayout.LayoutParams(-1, -2))
        said.apply {
            gravity = Gravity.CENTER
            minHeight = dp(56)
            setPadding(dp(20), dp(10), dp(20), dp(10))
            accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
        }
        saidScroller.apply {
            background = plate()
            isVerticalScrollBarEnabled = false
            addView(said)
        }
        val gap = dp(8)
        talk.addView(mute, LinearLayout.LayoutParams(dp(56), dp(56)).apply { marginEnd = gap })
        talk.addView(saidScroller, LinearLayout.LayoutParams(0, -2, 1f))
        for (one in listOf(send, cancel)) {
            talk.addView(one, LinearLayout.LayoutParams(dp(56), dp(56)).apply { marginStart = gap })
        }
        bar.addView(talk, LinearLayout.LayoutParams(-1, -2))
        bar.addView(input, LinearLayout.LayoutParams(-1, -2))
        bar.addView(answers, LinearLayout.LayoutParams(-1, -2))
        // A bar that grew must not reach off the screen or behind the keyboard.
        bar.addOnLayoutChangeListener { _, _, _, right, bottom, _, _, oldRight, oldBottom ->
            if (right != oldRight || bottom != oldBottom) bar.post { place() }
        }
    }

    /** Lets a screen reader move the bar, which others do by dragging it. */
    private fun movable(view: View) {
        view.accessibilityDelegate = object : View.AccessibilityDelegate() {
            override fun onInitializeAccessibilityNodeInfo(host: View, info: AccessibilityNodeInfo) {
                super.onInitializeAccessibilityNodeInfo(host, info)
                val move = if (atTop) context.getString(R.string.bar_move_down) else context.getString(R.string.bar_move_up)
                info.addAction(AccessibilityNodeInfo.AccessibilityAction(R.id.move_bar, move))
                if (!host.isClickable) return
                info.className = "android.widget.Button"
                val size = if (pill) context.getString(R.string.bar_expand) else context.getString(R.string.bar_minimize)
                info.addAction(
                    AccessibilityNodeInfo.AccessibilityAction(AccessibilityNodeInfo.ACTION_CLICK, size),
                )
            }

            override fun performAccessibilityAction(host: View, action: Int, args: Bundle?): Boolean {
                if (action != R.id.move_bar) return super.performAccessibilityAction(host, action, args)
                settle(BarPlace(!atTop, dp(40)))
                return true
            }
        }
    }

    /** Dark, with an edge that is visible over a black app. */
    private fun plate() = GradientDrawable().apply {
        setColor(Color.rgb(24, 24, 27))
        setStroke(dp(1), Color.rgb(113, 113, 122))
        cornerRadius = dp(28).toFloat()
    }

    private val talking get() = talk.visibility == View.VISIBLE

    /** Changes between the bar and the line for the user's voice. */
    private fun talking(on: Boolean) {
        if (on == talking) return
        talk.visibility = if (on) View.VISIBLE else View.GONE
        for (row in setOf(top, buttons, answers)) row.visibility = if (on) View.GONE else View.VISIBLE
        bar.background = if (on) null else plate()
        bar.setPadding(if (on) 0 else dp(8), if (on) 0 else dp(12), if (on) 0 else dp(10), if (on) 0 else dp(8))
        said.clear()
        if (on && ValueAnimator.areAnimatorsEnabled()) {
            talk.alpha = 0f
            talk.translationY = dp(12).toFloat()
            talk.animate().alpha(1f).translationY(0f).setInterpolator(SpokenText.EASE).setDuration(350)
        }
        bar.invalidate()
    }

    /** Makes the bar a pill or whole again. Only then [open] answers a tap. */
    private fun shape(small: Boolean, open: Boolean) {
        talking(false)
        pill = small
        val rest = if (small) View.GONE else View.VISIBLE
        scroller.visibility = rest
        answers.visibility = rest
        if (small) tell.visibility = View.GONE
        sizeSign.visibility = if (open) View.VISIBLE else View.GONE
        sizeSign.invalidate()
        face.isClickable = open
        face.isFocusable = open
        face.background = if (open) ripple(null) else null
        // The words are hidden in a pill, but still read out.
        face.contentDescription = if (small) message.text else null
        face.accessibilityLiveRegion = if (small) {
            View.ACCESSIBILITY_LIVE_REGION_POLITE
        } else {
            View.ACCESSIBILITY_LIVE_REGION_NONE
        }
        bar.orientation = if (small) LinearLayout.HORIZONTAL else LinearLayout.VERTICAL
        for (row in setOf(top, buttons)) row.layoutParams = row.layoutParams.apply { width = if (small) -2 else -1 }
        place()
    }

    private fun text(size: Float) = TextView(context).apply {
        setTextColor(Color.WHITE)
        textSize = size
    }

    private fun ripple(shape: GradientDrawable?): RippleDrawable {
        val mask = GradientDrawable().apply {
            setColor(Color.WHITE)
            cornerRadius = dp(26).toFloat()
        }
        return RippleDrawable(ColorStateList.valueOf(Color.argb(90, 161, 161, 170)), shape, mask)
    }

    private fun role(view: View) {
        view.isClickable = true
        view.isFocusable = true
        view.accessibilityDelegate = object : View.AccessibilityDelegate() {
            override fun onInitializeAccessibilityNodeInfo(host: View, info: AccessibilityNodeInfo) {
                super.onInitializeAccessibilityNodeInfo(host, info)
                info.className = "android.widget.Button"
            }
        }
    }

    private fun button(title: String, filled: Boolean, onTap: () -> Unit) = text(16f).apply {
        text = title
        gravity = Gravity.CENTER
        typeface = Typeface.create(Typeface.DEFAULT, 500, false)
        minHeight = dp(48)
        minWidth = dp(64)
        setPadding(dp(18), dp(8), dp(18), dp(8))
        setTextColor(if (filled) Color.BLACK else Color.WHITE)
        background = ripple(
            GradientDrawable().apply {
                setColor(if (filled) Color.WHITE else Color.rgb(63, 63, 70))
                cornerRadius = dp(26).toFloat()
            },
        )
        role(this)
        setOnClickListener { onTap() }
    }

    /** The first thing it shows is a running task, unless it [asks] for one. */
    fun show(asks: Boolean = false) {
        shown = true
        position()
        bar.accessibilityPaneTitle = "Blorple"
        // In this order: the bar and its questions stay above everything else.
        glow.show()
        windows.addView(outline, outlineParams)
        mascot.show()
        windows.addView(bar, params)
        if (!asks) idle()
    }

    /** Asks for a task. [onTalk] listens to a spoken one. */
    fun ready(onTalk: () -> Unit) {
        question(context.getString(R.string.bar_ready))
        tell.visibility = View.VISIBLE
        tell.contentDescription = context.getString(R.string.bar_type)
        input.hint = context.getString(R.string.bar_ready)
        mic.glyph = Glyph.MIC
        mic.visibility = View.VISIBLE
        onMic = onTalk
        state(State.READY)
    }

    val isReady get() = sign.state == State.READY && input.visibility == View.GONE

    /** Lets one touch of Blorple's own through to the app below. */
    fun letThrough(open: Boolean) {
        glow.blocksTouches = !open && sign.state == State.WORKING
    }

    /** Takes everything that moves out of the way of a picture of the app. */
    fun hideForPicture(hide: Boolean) {
        glow.visibility = if (hide) View.INVISIBLE else View.VISIBLE
        mascot.visibility = glow.visibility
    }

    private fun state(now: State) {
        sign.state = now
        mascot.mood = when (now) {
            State.LISTENING -> Mood.LISTENING
            State.THINKING -> Mood.THINKING
            State.PAUSED -> Mood.ASLEEP
            State.ASKING -> Mood.CURIOUS
            else -> Mood.CALM
        }
        mascot.visibility = if (now == State.READY) View.INVISIBLE else View.VISIBLE
        glow.glow = when (now) {
            State.LISTENING -> Glow.LISTENING
            State.THINKING -> Glow.THINKING
            else -> Glow.WORKING
        }
        glow.active = now == State.WORKING || now == State.LISTENING || now == State.THINKING
        glow.blocksTouches = now == State.WORKING
        // A screen that goes off ends the task, and a model can take a while.
        bar.keepScreenOn = glow.active || now == State.ASKING
    }

    /** Hands the phone to the user, or back to Blorple. */
    private fun setPaused(on: Boolean) {
        paused = on
        halted = on
        if (!on) typing = false
        pause.glyph = if (on) Glyph.PLAY else Glyph.PAUSE
        hideOutline.run()
        idle()
        onPaused(on)
    }

    /** Hands the task over while the user says something. */
    fun pauseForVoice() {
        if (!paused) typing = true
        setPaused(true)
    }

    /** An instruction from the user, typed or spoken. */
    fun say(said: String) {
        if (sign.state == State.READY) return onSaid(said)
        step = said
        onSaid(said)
        if (paused) setPaused(false) else idle()
    }

    /** Goes on as before when nothing was said. */
    fun resumeAfterVoice() {
        if (typing) setPaused(false) else idle()
    }

    private fun stopNow() {
        // Only a last word is left, and the cross closes it.
        if (sign.state == State.DONE || sign.state == State.FAILED) return remove()
        if (sign.state == State.READY) return onStop()
        halted = true
        stop.isEnabled = false
        hideOutline.run()
        glow.active = false
        glow.blocksTouches = false
        onStop()
        // The task answers with a last word. If it cannot, nothing stays here.
        bar.postDelayed({
            if (sign.state != State.DONE && sign.state != State.FAILED) remove()
        }, 2500)
    }

    private fun idle() {
        answers.removeAllViews()
        detail.visibility = View.GONE
        message.text = if (paused) context.getString(R.string.bar_paused) else step
        message.textSize = 16f
        message.maxLines = 4
        buttons(View.VISIBLE)
        shape(small, open = true)
        state(if (paused) State.PAUSED else State.WORKING)
    }

    /**
     * Waits for the user's words. The cross takes it back, and [onSaid] is for
     * who does not want to wait until the silence is noticed.
     */
    fun listen(onSaid: () -> Unit, onMute: () -> Unit) {
        mascot.performHapticFeedback(HapticFeedbackConstants.CONFIRM)
        onMic = onSaid
        this.onMute = onMute
        speak()
        mute.visibility = View.VISIBLE
        send.visibility = View.GONE
        muted(false)
    }

    /** Shows whether the microphone is off, and what was said before that. */
    fun muted(off: Boolean) {
        mute.glyph = if (off) Glyph.MUTED else Glyph.MUTE
        level(0f)
        if (said.hasWords) return
        said.caption(context.getString(if (off) R.string.voice_muted else R.string.voice_listening))
    }

    /** Shows what was understood so far. */
    fun hears(words: String) {
        said.words(words)
        // The last words can still change after the user has finished.
        if (sign.state == State.LISTENING) send.visibility = View.VISIBLE
    }

    /** The user has finished, and the last words are worked out. */
    fun thinks(words: String? = null) {
        level(0f)
        speak(State.THINKING)
        if (words != null) hears(words)
        if (!said.hasWords) said.caption(context.getString(R.string.voice_moment))
        mute.visibility = View.GONE
        send.visibility = View.GONE
    }

    /** Shows an answer to a spoken command. */
    fun answers(text: String) {
        speak()
        hears(text)
        mute.visibility = View.GONE
        send.visibility = View.GONE
    }

    private fun speak(now: State = State.LISTENING) {
        closeInput()
        talking(true)
        pill = false
        place()
        state(now)
    }

    /** The user's words are a task now, which begins in a moment. */
    fun begin(task: String) {
        thinks(task)
        state(State.WORKING)
        glow.glow = Glow.THINKING
        mascot.hop(Mood.HAPPY)
    }

    /** How loud the user speaks, from 0 to 1. The pointer and the light grow with it. */
    fun level(loud: Float) {
        mascot.loud = loud
        glow.loud = loud
    }

    /** Says what the user has to do first, and leaves the screen to them. */
    fun waitFor(text: String) {
        question(text)
        // It would sit on the keys of the lock screen.
        mascot.visibility = View.INVISIBLE
    }

    private fun buttons(visibility: Int) {
        mic.visibility = View.GONE
        tell.visibility = visibility
        pause.visibility = visibility
        stop.visibility = visibility
    }

    /** Large words, no field button, and room for full-width answers. */
    private fun question(text: String) {
        closeInput()
        val parts = text.split("\n\n", limit = 2)
        message.text = parts[0]
        message.textSize = 19f
        message.maxLines = Int.MAX_VALUE
        detail.text = parts.getOrNull(1).orEmpty()
        detail.visibility = if (parts.size > 1) View.VISIBLE else View.GONE
        shape(small = false, open = false)
        buttons(View.GONE)
        stop.visibility = View.VISIBLE
        state(State.ASKING)
        answers.removeAllViews()
        // A question is for the user, so the screen reader goes to it.
        message.post {
            message.performAccessibilityAction(
                AccessibilityNodeInfo.AccessibilityAction.ACTION_ACCESSIBILITY_FOCUS.id,
                null,
            )
        }
    }

    private fun addAnswer(title: String, filled: Boolean, onTap: () -> Unit) {
        answers.addView(
            button(title, filled, onTap).apply { minHeight = dp(52) },
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) },
        )
    }

    /** Shows the icon of the app the task is in, or none. */
    fun inApp(icon: Drawable?) {
        sign.app = icon
    }

    fun status(text: String) {
        step = text
        if (answer != null) return
        // An instruction being typed keeps its buttons.
        if (paused) return
        if (sign.state != State.WORKING || talking) return idle()
        message.text = text
        if (pill) face.contentDescription = text
    }

    fun ask(text: String, choices: List<String>, about: Rect?, onAnswer: (Int) -> Unit) {
        answer?.invoke(-1)
        answer = onAnswer
        askedAt = SystemClock.uptimeMillis()
        question(text)
        choices.forEachIndexed { index, title ->
            // No choice stands out, unless there is only one.
            addAnswer(title, filled = choices.size == 1) { reply(index) }
        }
        // With one answer the user does the step, and it would be in the way.
        if (choices.size == 1) mascot.visibility = View.INVISIBLE
        if (about == null) return
        mark(about, 4000)
        // Only after this layout is the size of the question known.
        bar.addOnLayoutChangeListener(object : View.OnLayoutChangeListener {
            override fun onLayoutChange(
                view: View,
                left: Int, top: Int, right: Int, bottom: Int,
                oldLeft: Int, oldTop: Int, oldRight: Int, oldBottom: Int,
            ) {
                view.removeOnLayoutChangeListener(this)
                view.post { makeRoomFor(about) }
            }
        })
    }

    fun askInWords(text: String) {
        question(text)
        addAnswer(context.getString(R.string.bar_answer), filled = true) { openInput() }
    }

    private fun reply(index: Int) {
        // A tap this soon was meant for what was here before the question.
        if (SystemClock.uptimeMillis() - askedAt < 700) return
        val waiting = answer ?: return
        answer = null
        idle()
        waiting(index)
    }

    private fun openInput() {
        // The keyboard needs the user's touches, so Blorple waits.
        if (sign.state == State.WORKING) {
            typing = true
            setPaused(true)
        }
        shape(small = false, open = false)
        input.visibility = View.VISIBLE
        buttons(View.GONE)
        focusable(true)
        input.requestFocus()
        answers.removeAllViews()
        val row = LinearLayout(context)
        row.addView(
            button(context.getString(R.string.bar_cancel), false) {
                closeInput()
                if (typing) setPaused(false)
            },
            LinearLayout.LayoutParams(0, -2, 1f).apply { marginEnd = dp(8) },
        )
        row.addView(
            button(context.getString(R.string.bar_send), true) { submit() },
            LinearLayout.LayoutParams(0, -2, 1f),
        )
        answers.addView(row, LinearLayout.LayoutParams(-1, -2))
    }

    private fun submit() {
        val said = input.text.toString().trim()
        closeInput()
        if (said.isNotEmpty()) say(said)
    }

    private fun closeInput() {
        if (input.visibility == View.GONE) return
        context.getSystemService(InputMethodManager::class.java)
            .hideSoftInputFromWindow(input.windowToken, 0)
        input.text.clear()
        input.visibility = View.GONE
        focusable(false)
        answers.removeAllViews()
        if (sign.state == State.READY) {
            ready(onMic)
        } else if (sign.state == State.ASKING) {
            stop.visibility = View.VISIBLE
            addAnswer(context.getString(R.string.bar_answer), filled = true) { openInput() }
        } else {
            buttons(View.VISIBLE)
            shape(small, open = true)
        }
    }

    private fun focusable(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
        params.flags = if (on) params.flags and flag.inv() else params.flags or flag
        if (shown) windows.updateViewLayout(bar, params)
    }

    fun covers(area: Rect): Boolean {
        if (!shown) return false
        val at = IntArray(2)
        bar.getLocationOnScreen(at)
        return Rect.intersects(area, Rect(at[0], at[1], at[0] + bar.width, at[1] + bar.height))
    }

    private val atTop get() = !talking && home.atTop == atHome

    /** The part of the screen without system bars and cutouts. */
    private fun room(): Rect {
        val screen = windows.currentWindowMetrics
        val edge = screen.windowInsets.getInsetsIgnoringVisibility(
            WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
        )
        return Rect(screen.bounds).apply { inset(edge) }
    }

    /** Where the bar goes: the user's place, or the other end of the screen. */
    private fun spot(atHome: Boolean): Rect {
        val room = room()
        if (talking) {
            // Over the light, whatever place the bar has.
            val wide = (room.width() - dp(16) * 2).coerceAtMost(dp(560))
            val left = room.centerX() - wide / 2
            val low = room.bottom - dp(20)
            return Rect(left, low - bar.height, left + wide, low)
        }
        val width = if (pill) bar.width else room.width() - dp(10) * 2
        val left = if (pill) room.left + pillX else room.left + dp(10)
        val place = if (atHome) home else BarPlace(!home.atTop, dp(40))
        val screen = windows.currentWindowMetrics.bounds.height()
        val keys = if (keyboardHeight > 0) screen - keyboardHeight - dp(8) else room.bottom
        val y = place.top(bar.height, room.top, room.bottom, keys)
        return Rect(left, y, left + width, y + bar.height)
    }

    /**
     * Leaves [area] free: at the user's place when that is clear of it, else at
     * the other end of the screen.
     */
    fun makeRoomFor(area: Rect) {
        if (!shown || bar.dragged || talking) return
        val free = listOf(true, false).firstOrNull { !Rect.intersects(area, spot(it)) } ?: return
        if (free == atHome) return
        atHome = free
        place()
    }

    /** Keeps the bar off the keyboard, which starts at [keyboard] when it is open. */
    fun stayAbove(keyboard: Int?) {
        val height = keyboard?.let { windows.maximumWindowMetrics.bounds.height() - it } ?: 0
        if (height == keyboardHeight) return
        keyboardHeight = height
        place()
    }

    private fun position() {
        val at = spot(atHome)
        params.width = if (pill) WindowManager.LayoutParams.WRAP_CONTENT else at.width()
        params.x = at.left
        // Held at the end it is near, so that it grows towards the middle.
        params.gravity = Gravity.LEFT or if (atTop) Gravity.TOP else Gravity.BOTTOM
        params.y = if (atTop) at.top else windows.currentWindowMetrics.bounds.height() - at.bottom
    }

    private fun place() {
        if (!shown || !bar.isAttachedToWindow || bar.dragged) return
        position()
        windows.updateViewLayout(bar, params)
    }

    private fun drag(x: Int, y: Int) {
        val room = room()
        params.gravity = Gravity.TOP or Gravity.LEFT
        if (pill) params.x = x.coerceAtMost(room.right - bar.width).coerceAtLeast(room.left)
        params.y = y.coerceAtMost(room.bottom - bar.height).coerceAtLeast(room.top)
        windows.updateViewLayout(bar, params)
    }

    private fun drop() {
        val room = room()
        if (pill) pillX = params.x - room.left
        settle(BarPlace.at(params.y, bar.height, room.top, room.bottom))
    }

    /** Remembers the user's place for this task and the next ones. */
    private fun settle(place: BarPlace) {
        home = place
        atHome = true
        settings.edit()
            .putBoolean("top", place.atTop)
            .putInt("gap", place.gap)
            .putInt("x", pillX)
            .apply()
        place()
    }

    private fun outlineView(): View {
        // White inside black shows on a light, a dark and a busy screen.
        val black = GradientDrawable().apply {
            setStroke(dp(7), Color.BLACK)
            cornerRadius = dp(16).toFloat()
        }
        val white = GradientDrawable().apply {
            setStroke(dp(3), Color.WHITE)
            cornerRadius = dp(14).toFloat()
        }
        return View(context).apply {
            background = LayerDrawable(
                arrayOf(black, InsetDrawable(white, dp(2))),
            )
            visibility = View.GONE
        }
    }

    /** Outlines the control that is used next for [millis] and points at it. */
    fun mark(control: Rect, millis: Long) {
        if (!shown) return
        val pad = dp(6)
        outlineParams.width = control.width() + pad * 2
        outlineParams.height = control.height() + pad * 2
        outlineParams.x = control.left - pad
        outlineParams.y = control.top - pad
        outline.visibility = View.VISIBLE
        windows.updateViewLayout(outline, outlineParams)
        outline.removeCallbacks(hideOutline)
        outline.postDelayed(hideOutline, millis)
        mascot.moveTo(control.exactCenterX(), control.exactCenterY())
    }

    /**
     * Leaves the result on screen until the user closes it, or only for a
     * moment when it is a [brief] answer or the user stopped the task.
     */
    fun finish(text: String, ok: Boolean, brief: Boolean = false) {
        val leaves = brief || !stop.isEnabled
        stop.isEnabled = true
        answer?.invoke(-1)
        answer = null
        question(text)
        state(if (ok) State.DONE else State.FAILED)
        glow.remove()
        mascot.leave(ok)
        // One row, so that it covers little of what was done.
        stop.contentDescription = context.getString(R.string.bar_close)
        // Android's "Time to take action" setting can make this longer.
        val wait = context.getSystemService(AccessibilityManager::class.java)
            .getRecommendedTimeoutMillis(
                if (leaves) 5_000 else 20_000,
                AccessibilityManager.FLAG_CONTENT_TEXT or AccessibilityManager.FLAG_CONTENT_CONTROLS,
            )
        bar.postDelayed({ remove() }, wait.toLong())
    }

    fun remove() {
        answer?.invoke(-1)
        answer = null
        mascot.remove()
        glow.remove()
        if (!shown) return
        shown = false
        outline.removeCallbacks(hideOutline)
        windows.removeView(outline)
        windows.removeView(bar)
    }
}
