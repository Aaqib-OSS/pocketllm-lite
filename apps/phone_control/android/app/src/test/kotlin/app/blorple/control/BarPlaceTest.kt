package app.blorple.control

import org.junit.Assert.assertEquals
import org.junit.Test

class BarPlaceTest {
    @Test
    fun staysWhereItWasDropped() {
        for (top in listOf(100, 400, 900, 1700)) {
            assertEquals(top, BarPlace.at(top, 200, 100, 1900).top(200, 100, 1900))
        }
    }

    @Test
    fun growsAwayFromTheNearerEnd() {
        assertEquals(300, BarPlace.at(300, 100, 100, 1900).top(600, 100, 1900))
        assertEquals(1000, BarPlace.at(1500, 100, 100, 1900).top(600, 100, 1900))
    }

    @Test
    fun neverLeavesTheScreen() {
        assertEquals(1300, BarPlace(true, 1700).top(600, 100, 1900))
        assertEquals(100, BarPlace(false, 1700).top(600, 100, 1900))
        assertEquals(100, BarPlace(true, 40).top(3000, 100, 1900))
    }

    @Test
    fun staysAboveTheKeyboard() {
        assertEquals(700, BarPlace(true, 800).top(500, 100, 1900, keys = 1200))
        assertEquals(700, BarPlace(false, 40).top(500, 100, 1900, keys = 1200))
        assertEquals(140, BarPlace(true, 40).top(500, 100, 1900, keys = 1200))
    }

    @Test
    fun movesOnlyAsFarAsNeeded() {
        fun beside(from: Int, to: Int, top: Int = 1700) =
            BarPlace.beside(top, 150, from, to, 100, 1900, space = 10)
        // Clear of it already.
        assertEquals(1700, beside(1200, 1400))
        // A button at the bottom: right above it, not at the other end.
        assertEquals(1590, beside(1750, 1880))
        // One at the top, for a bar the user keeps there.
        assertEquals(310, beside(120, 300, top = 110))
        // The whole screen: nowhere to go.
        assertEquals(1700, beside(0, 2000))
    }
}
