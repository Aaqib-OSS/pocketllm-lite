package app.blorple.control

import kotlin.math.abs
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class GlowFieldTest {
    private val field = GlowField(412f, 915f, 40f)

    private fun run(glow: Glow, loud: Float = 0f, seconds: Float = 2f) {
        field.glow = glow
        field.loud = loud
        repeat((seconds * 60).toInt()) { field.step(1 / 60f) }
    }

    /** How many cells [dp] is. */
    private fun cells(dp: Int) = (dp / field.cell).toInt()

    private fun alpha(column: Int, row: Int) = field.pixels[row * field.columns + column] ushr 24

    /** How much light there is in the lower half, away from the sides. */
    private fun risen(): Int {
        var sum = 0
        val side = cells(100)
        for (row in field.rows / 2 until field.rows - side) {
            for (column in side until field.columns - side) sum += alpha(column, row)
        }
        return sum
    }

    @Test
    fun `rises with the voice and settles again`() {
        run(Glow.LISTENING)
        val quiet = risen()
        run(Glow.LISTENING, loud = .8f)
        val loud = risen()
        run(Glow.LISTENING, seconds = 6f)
        assertTrue(loud > quiet * 3 + 450)
        assertTrue(risen() < loud / 3)
    }

    @Test
    fun `leaves the middle of the app free while it works`() {
        run(Glow.WORKING)
        assertEquals(0, alpha(field.columns / 2, field.rows / 2))
        for (column in listOf(0, field.columns - 1)) assertTrue(alpha(column, field.rows / 2) > 100)
    }

    @Test
    fun `sweeps from side to side while it thinks`() {
        val row = field.rows - cells(48)
        val across = cells(88) until cells(180)
        val sides = mutableSetOf<Boolean>()
        repeat(6) {
            run(Glow.THINKING, seconds = .5f)
            val left = across.sumOf { alpha(it, row) }
            val right = across.sumOf { alpha(field.columns - 1 - it, row) }
            if (abs(left - right) > 260) sides += left > right
        }
        assertEquals(setOf(true, false), sides)
    }

    @Test
    fun `stands still without animations`() {
        field.moves = false
        run(Glow.THINKING, seconds = 12f)
        val before = field.pixels.copyOf()
        run(Glow.THINKING, seconds = .5f)
        val most = before.indices.maxOf { abs((before[it] ushr 24) - (field.pixels[it] ushr 24)) }
        assertTrue("$most", most <= 2)
    }

    @Test
    fun `colours stay below their alpha`() {
        run(Glow.LISTENING, loud = 1f)
        for (pixel in field.pixels) {
            val most = maxOf(pixel and 255, pixel shr 8 and 255, pixel shr 16 and 255)
            assertTrue(most <= (pixel ushr 24) + 1)
        }
    }

    @Test
    fun `only new words fade in`() {
        assertEquals(listOf(9..11, 13..17), newWords("open the", "open the big clock"))
        assertEquals(listOf(5..7), newWords("open them", "open the"))
    }
}
