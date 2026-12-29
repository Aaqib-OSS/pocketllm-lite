package app.blorple.control

import app.blorple.control.BothKeys.Then.KEEP
import app.blorple.control.BothKeys.Then.OPEN
import app.blorple.control.BothKeys.Then.PASS
import org.junit.Assert.assertEquals
import org.junit.Test

class BothKeysTest {
    private val keys = BothKeys()
    private fun key(louder: Boolean, down: Boolean, now: Long) = keys.key(louder, down, now)

    @Test
    fun oneButtonIsLeftAlone() {
        for (now in listOf(0L, 100L, 5000L)) {
            assertEquals(PASS, key(true, true, now))
            assertEquals(PASS, key(true, false, now + 50))
        }
        assertEquals(PASS, key(false, true, 5100))
        assertEquals(PASS, key(false, false, 5150))
    }

    @Test
    fun bothOpenOnce() {
        assertEquals(PASS, key(false, true, 0))
        assertEquals(OPEN, key(true, true, 60))
        assertEquals(KEEP, key(true, true, 600))
        assertEquals(KEEP, key(true, false, 700))
        assertEquals(PASS, key(false, false, 720))
        // And again.
        assertEquals(PASS, key(true, true, 2000))
        assertEquals(OPEN, key(false, true, 2100))
    }

    @Test
    fun theFirstMayComeUpFirst() {
        assertEquals(PASS, key(true, true, 0))
        assertEquals(OPEN, key(false, true, 50))
        assertEquals(PASS, key(true, false, 200))
        assertEquals(KEEP, key(false, false, 260))
        assertEquals(PASS, key(false, true, 1000))
        assertEquals(PASS, key(false, false, 1050))
    }

    @Test
    fun aLateSecondButtonIsLeftAlone() {
        assertEquals(PASS, key(true, true, 0))
        assertEquals(PASS, key(false, true, 900))
        assertEquals(PASS, key(false, false, 950))
        assertEquals(PASS, key(true, false, 990))
    }
}
