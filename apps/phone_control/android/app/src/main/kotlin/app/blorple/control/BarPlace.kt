package app.blorple.control

import kotlin.math.abs

/** Where the user put the bar: [gap] pixels from the top or bottom end. */
internal data class BarPlace(val atTop: Boolean, val gap: Int) {
    /**
     * The top edge of a bar of [height] between [first] and [last], and above
     * [keys], where an open keyboard starts.
     */
    fun top(height: Int, first: Int, last: Int, keys: Int = last): Int {
        val wanted = if (atTop) first + gap else last - gap - height
        return wanted.coerceAtMost(minOf(last, keys) - height).coerceAtLeast(first)
    }

    companion object {
        /** Counted from the nearer end, so that the bar grows away from it. */
        fun at(top: Int, height: Int, first: Int, last: Int): BarPlace {
            val above = top - first
            val below = last - top - height
            return if (above <= below) BarPlace(true, above) else BarPlace(false, below)
        }

        /**
         * The top edge nearest to [top] with which a bar of [height] leaves the
         * screen from [from] to [to] free, or [top] if there is no such place.
         */
        fun beside(top: Int, height: Int, from: Int, to: Int, first: Int, last: Int, space: Int): Int {
            if (top + height <= from || top >= to) return top
            return listOf(from - space - height, to + space)
                .filter { it >= first && it + height <= last }
                .minByOrNull { abs(it - top) } ?: top
        }
    }
}
