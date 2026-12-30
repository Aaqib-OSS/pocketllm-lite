package app.blorple.control

import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Follows what happens on the screen, to know when an app has reacted to a
 * touch and come to rest. All times are those of [clock], which is also the
 * clock of Android's events.
 */
class ScreenWatch(private val clock: () -> Long) {
    /** The app in front, whose events count. Null while that is open. */
    @Volatile
    var app: String? = null

    private val happened = MutableStateFlow(0)

    /** Goes up with everything that happens. */
    val count get() = happened.value

    @Volatile
    private var changedAt = 0L

    /** When another page or dialog last came up. */
    @Volatile
    private var pageAt = 0L

    @Volatile
    private var actedAt = 0L

    /** Something came after the last touch. */
    @Volatile
    private var reacted = true

    /** How often in a row an app did not rest in time, and which one. */
    private var restless: Pair<String?, Int> = null to 0

    /** An app said at [at] that something in it changed. */
    fun changed(pkg: String?, page: Boolean, at: Long) {
        val front = app
        if (page) {
            // Another app may come to the front with it.
            if (pkg != front) app = null
            pageAt = maxOf(pageAt, at)
        } else if (front != null && pkg != null && pkg != front) {
            // The clock, the keyboard, or an app behind this one.
            return
        }
        changedAt = maxOf(changedAt, at)
        if (at >= actedAt) reacted = true
        happened.update { it + 1 }
    }

    /** Windows came or went. They say nothing about how busy the app is. */
    fun windowsChanged() = happened.update { it + 1 }

    /** This touches the screen at [at], which can be in a moment. */
    fun acted(at: Long) {
        actedAt = at
        reacted = false
    }

    /** Waits until more than [seen] has happened, for [most] at the longest. */
    suspend fun after(seen: Int, most: Long): Boolean =
        withTimeoutOrNull(most) { happened.first { it != seen } } != null

    /** How long the screen still has to be quiet at [time], when waiting began at [start]. */
    internal fun left(time: Long, start: Long): Long {
        // An app needs a moment before it reacts at all.
        val rest = maxOf(changedAt, actedAt) + if (reacted) QUIET else REACTS
        val most = if (restless.first == app && restless.second >= 2) KNOWN_RESTLESS else BUSY
        return minOf(rest, maxOf(start, pageAt) + most, start + LONGEST) - time
    }

    /**
     * Waits until the screen has been quiet for a moment. What never rests, such
     * as a running clock or a video, holds it up for a second, less when that is
     * known of the app, and a new page for 2.5 seconds at most.
     *
     * Many apps keep moving while their controls are already in place. So once
     * the app has had its time, [look] is asked for them: two answers in a row
     * that are the same end the wait, and the last one is returned.
     */
    suspend fun <T : Any> settle(look: suspend () -> T?): T? {
        val start = clock()
        var before: T? = null
        while (true) {
            val time = clock()
            val left = left(time, start)
            if (left <= 0) {
                val busy = time - maxOf(changedAt, actedAt) < QUIET
                restless = app to if (!busy) 0 else if (restless.first == app) restless.second + 1 else 1
                return null
            }
            if (!reacted) {
                after(count, left)
                continue
            }
            val since = maxOf(actedAt, pageAt, start)
            if (time - since < LOOKS_AFTER) {
                delay(minOf(left, LOOKS_AFTER - (time - since)))
                continue
            }
            val now = look()
            if (now != null && now == before) return now
            before = now
            delay(minOf(maxOf(1, left(clock(), start)), BETWEEN_LOOKS))
        }
    }

    internal companion object {
        const val QUIET = 200L
        const val REACTS = 350L
        const val BUSY = 1000L
        const val KNOWN_RESTLESS = 400L
        const val LONGEST = 2500L

        /** Later than most apps are quiet, since each look costs the app time too. */
        const val LOOKS_AFTER = 260L
        const val BETWEEN_LOOKS = 100L
    }
}
