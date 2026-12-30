package app.blorple.control

import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.graphics.RenderEffect
import android.graphics.Shader
import android.os.Build
import android.text.SpannableString
import android.text.Spanned
import android.text.TextPaint
import android.text.style.CharacterStyle
import android.text.style.UpdateAppearance
import android.view.animation.AccelerateDecelerateInterpolator
import android.view.animation.LinearInterpolator
import android.view.animation.PathInterpolator
import android.widget.TextView
import androidx.annotation.RequiresApi
import kotlin.math.roundToInt

/**
 * The words in the bar, the user's as they are understood and Blorple's own:
 * each new one fades in. A [caption] says what is going on, with a short swap.
 *
 * Without animations the text just changes.
 */
@SuppressLint("ViewConstructor", "AppCompatCustomView")
class SpokenText(context: Context) : TextView(context) {
    private val dp = resources.displayMetrics.density
    private var fades = emptyList<Fade>()
    private var stream: ValueAnimator? = null

    /** From hardly blurred to most, so that no frame has to make its own. */
    @get:RequiresApi(Build.VERSION_CODES.S)
    private val blurs by lazy(LazyThreadSafetyMode.NONE) {
        List(BLURS) {
            val blur = 2 * dp * (it + 1) / BLURS
            RenderEffect.createBlurEffect(blur, blur, Shader.TileMode.DECAL)
        }
    }
    private var blurred = 0

    /** The last text, also while the one before it still leaves. */
    var now = ""
        private set
    var hasWords = false
        private set

    init {
        setTextColor(Color.WHITE)
        textSize = 17f
    }

    private class Fade(val start: Int, val end: Int) : CharacterStyle(), UpdateAppearance {
        var shown = 0f

        override fun updateDrawState(paint: TextPaint) {
            paint.alpha = (255 * shown).toInt()
        }
    }

    fun clear() {
        rest()
        now = ""
        text = ""
        hasWords = false
    }

    private fun rest() {
        stream?.cancel()
        animate().cancel()
        fades = emptyList()
        look(1f, 0f)
    }

    /** Says what is going on. */
    fun caption(caption: String) {
        if (caption == now) return
        val first = now.isEmpty()
        rest()
        now = caption
        hasWords = false
        if (first || !ValueAnimator.areAnimatorsEnabled()) {
            text = caption
            return
        }
        swap(1f, 0f, -1f) {
            text = caption
            swap(0f, 1f, 1f) {}
        }
    }

    /** Fades from one share to the other, [side] of its place, 4 dp away. */
    private fun swap(from: Float, to: Float, side: Float, then: () -> Unit) {
        look(from, side)
        animate().alpha(to).setDuration(SWAP_MILLIS)
            .setInterpolator(AccelerateDecelerateInterpolator())
            .setUpdateListener { look(from + (to - from) * it.animatedValue as Float, side) }
            .withEndAction {
                look(to, side)
                then()
            }
    }

    private fun look(share: Float, side: Float) {
        alpha = share
        translationY = side * 4 * dp * (1 - share)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        val step = ((1 - share) * BLURS).roundToInt().coerceIn(0, BLURS)
        if (step == blurred) return
        blurred = step
        setRenderEffect(if (step == 0) null else blurs[step - 1])
    }

    /** Shows [words], of which only the new ones fade in. */
    fun words(words: String) {
        if (words == now) return
        val before = if (hasWords) now else ""
        rest()
        now = words
        hasWords = true
        if (!ValueAnimator.areAnimatorsEnabled()) {
            text = words
            return
        }
        val spanned = SpannableString(words)
        fades = newWords(before, words).map { Fade(it.first, it.last + 1) }
        for (fade in fades) {
            spanned.setSpan(fade, fade.start, fade.end, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
        text = spanned
        if (fades.isEmpty()) return
        val total = FADE_MILLIS + NEXT_MILLIS * (fades.size - 1)
        stream = ValueAnimator.ofFloat(0f, total.toFloat()).apply {
            duration = total
            interpolator = LinearInterpolator()
            addUpdateListener {
                val time = it.animatedValue as Float
                fades.forEachIndexed { index, fade ->
                    val share = (time - index * NEXT_MILLIS) / FADE_MILLIS
                    fade.shown = EASE.getInterpolation(share.coerceIn(0f, 1f))
                }
                invalidate()
            }
            start()
        }
    }

    companion object {
        private const val BLURS = 8
        private const val SWAP_MILLIS = 150L
        private const val FADE_MILLIS = 350L

        /** Between two words that were understood at once. */
        private const val NEXT_MILLIS = 60L

        val EASE = PathInterpolator(.22f, 1f, .36f, 1f)
    }
}

private val WORD = Regex("\\S+")

/** Where the words of [now] are that did not start [before] the same way. */
fun newWords(before: String, now: String): List<IntRange> {
    val old = WORD.findAll(before).map { it.value }.toList()
    return WORD.findAll(now).toList()
        .withIndex()
        .dropWhile { (index, word) -> old.getOrNull(index) == word.value }
        .map { it.value.range }
}
