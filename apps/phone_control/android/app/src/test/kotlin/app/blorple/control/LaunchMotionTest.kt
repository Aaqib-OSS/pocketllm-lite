package app.blorple.control

import kotlin.math.abs
import kotlin.math.hypot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LaunchMotionTest {
    private val wide = 1080f
    private val high = 2424f
    private val motion = LaunchMotion(wide, high, 2.6f, 900f, 700f)

    @Test
    fun `starts small where the user tapped`() {
        motion.at(0f)
        assertEquals(900f, motion.x, .5f)
        assertEquals(700f, motion.y, .5f)
        assertTrue(motion.size < 40f * 2.6f)
        assertEquals(0f, motion.behind, 0f)
    }

    @Test
    fun `looks at the user from the middle before it bursts`() {
        motion.at(680f)
        assertEquals(wide / 2, motion.x, 1f)
        assertEquals(0f, motion.turn, .01f)
        assertEquals(1f, motion.eyes, .01f)
        assertEquals(0f, motion.hole, 0f)
        assertEquals(1f, motion.behind, 0f)
    }

    @Test
    fun `covers the whole screen`() {
        motion.at(LaunchMotion.FILLED)
        assertTrue(motion.swell > hypot(wide, high) / 2)
    }

    @Test
    fun `leaves nothing behind`() {
        motion.at(LaunchMotion.END)
        assertEquals(0f, motion.light, 0f)
        assertEquals(0f, motion.behind, 0f)
        assertEquals(0f, motion.shine, 0f)
        assertEquals(1f, motion.liquid, 0f)
    }

    @Test
    fun `never jumps from one picture to the next`() {
        motion.at(0f)
        var before = listOf(motion.x, motion.y, motion.size)
        for (millis in 8..LaunchMotion.END.toInt() step 8) {
            motion.at(millis.toFloat())
            val now = listOf(motion.x, motion.y, motion.size)
            for (i in now.indices) assertTrue("$millis", abs(now[i] - before[i]) < high / 25)
            before = now
        }
    }
}
