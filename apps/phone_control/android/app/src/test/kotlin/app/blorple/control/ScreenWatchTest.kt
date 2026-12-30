package app.blorple.control

import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ScreenWatchTest {
    private var now = 10_000L
    private val watch = ScreenWatch { now }.apply { app = "app" }

    @Test
    fun waitsForTheReactionAndThenForQuiet() {
        watch.acted(10_000)
        assertEquals(350, watch.left(10_000, 10_000))
        watch.changed("app", page = false, at = 10_100)
        assertEquals(200, watch.left(10_100, 10_000))
        assertTrue(watch.left(10_300, 10_000) <= 0)
    }

    @Test
    fun aReactionBeforeTheTouchWasNotedStillCounts() {
        watch.acted(10_000)
        // Android delivers it late, but says when it was.
        watch.changed("app", page = false, at = 10_001)
        assertEquals(200, watch.left(10_001, 10_000))
        // This one was from before.
        watch.acted(11_000)
        watch.changed("app", page = false, at = 10_990)
        assertEquals(350, watch.left(11_000, 11_000))
    }

    @Test
    fun theClockAndTheKeyboardDoNotCount() {
        watch.acted(10_000)
        val count = watch.count
        watch.changed("com.android.systemui", page = false, at = 10_050)
        assertEquals(count, watch.count)
        assertEquals(350, watch.left(10_000, 10_000))
        // Another app that comes to the front does.
        watch.changed("other", page = true, at = 10_060)
        assertNull(watch.app)
        assertEquals(200, watch.left(10_060, 10_000))
    }

    @Test
    fun whatNeverRestsHoldsItUpForASecondOnly() {
        for (at in 10_000L..11_000L step 50) watch.changed("app", page = false, at = at)
        assertTrue(watch.left(11_000, 10_000) <= 0)
        // A new page has longer, but not for ever.
        watch.changed("app", page = true, at = 11_000)
        assertEquals(200, watch.left(11_000, 10_000))
        for (at in 11_000L..13_000L step 50) watch.changed("app", page = true, at = at)
        assertTrue(watch.left(12_500, 10_000) <= 0)
    }

    @Test
    fun twoLooksThatAreTheSameEndTheWait() = runBlocking {
        val watch = ScreenWatch { System.nanoTime() / 1_000_000 }.apply { app = "app" }
        val start = System.nanoTime() / 1_000_000
        watch.acted(start)
        var looks = 0
        val video = async {
            while (true) {
                watch.changed("app", page = false, at = System.nanoTime() / 1_000_000)
                delay(20)
            }
        }
        val seen = watch.settle {
            looks++
            "the same"
        }
        video.cancel()
        assertEquals("the same", seen)
        assertEquals(2, looks)
        assertTrue(System.nanoTime() / 1_000_000 - start < 900)
    }

    @Test
    fun aftersEndsWithTheNextEventOrTheTime() = runBlocking {
        val seen = watch.count
        assertFalse(watch.after(seen, 20))
        watch.windowsChanged()
        assertTrue(watch.after(seen, 1_000))
    }

    @Test
    fun speechNeedsTheRightLanguageOnThePhone() {
        assertEquals("de-AT", match("de-DE", listOf("en_US", "de_AT")))
        assertEquals("en-GB", match("en-GB", listOf("en-US", "en-GB")))
        assertNull(match("zh-TW", listOf("zh-CN")))
        assertNull(match("hi-IN", listOf("en-US")))
    }
}
