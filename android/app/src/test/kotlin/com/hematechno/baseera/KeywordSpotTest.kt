package com.hematechno.baseera

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.sin
import kotlin.random.Random

/** Pure-math checks for the on-device matcher: no Android, no device, runs on the JVM. */
class KeywordSpotTest {
    private fun tone(seconds: Double, hz: Double, amp: Double = 8000.0): ShortArray {
        val n = (KeywordSpot.RATE * seconds).toInt()
        return ShortArray(n) { i -> (amp * sin(2 * Math.PI * hz * i / KeywordSpot.RATE)).toInt().toShort() }
    }

    private fun noise(seconds: Double, amp: Int = 8000): ShortArray {
        val n = (KeywordSpot.RATE * seconds).toInt()
        return ShortArray(n) { Random.nextInt(-amp, amp).toShort().toInt().toShort() }
    }

    private fun f(pcm: ShortArray) = KeywordSpot.frames(pcm, pcm.size)

    @Test
    fun framesHaveExpectedShape() {
        val a = f(tone(1.0, 440.0))
        assertTrue("frames=${a.size}", a.size in 90..100)
        assertEquals(13, a[0].size)
    }

    @Test
    fun sameRecordingScoresFull() {
        val a = f(tone(1.0, 440.0))
        assertEquals(0.0, KeywordSpot.distance(a, a), 1e-9)
        assertEquals(100, KeywordSpot.score(a, a))
    }

    /** Prints the score table so the threshold can be judged on numbers, not on hope. */
    @Test
    fun scoreTable() {
        val a = f(tone(1.0, 300.0))
        val rows = listOf(
            "same 300Hz vs same" to KeywordSpot.score(a, a),
            "300Hz vs 300Hz other length" to KeywordSpot.score(a, f(tone(2.5, 300.0))),
            "300Hz vs 2400Hz" to KeywordSpot.score(a, f(tone(1.0, 2400.0))),
            "300Hz vs 900Hz" to KeywordSpot.score(a, f(tone(1.0, 900.0))),
            "300Hz vs white noise" to KeywordSpot.score(a, f(noise(1.0))),
            "noise vs noise" to KeywordSpot.score(f(noise(1.0)), f(noise(1.0)))
        )
        for ((k, v) in rows) println("SCORE $k = $v")
        val d = listOf(
            "same" to KeywordSpot.distance(a, a),
            "other length" to KeywordSpot.distance(a, f(tone(2.5, 300.0))),
            "2400Hz" to KeywordSpot.distance(a, f(tone(1.0, 2400.0))),
            "900Hz" to KeywordSpot.distance(a, f(tone(1.0, 900.0))),
            "noise" to KeywordSpot.distance(a, f(noise(1.0))),
            "noise vs noise" to KeywordSpot.distance(f(noise(1.0)), f(noise(1.0)))
        )
        for ((k, v) in d) println("DIST $k = " + String.format("%.5f", v))
        assertTrue("table printed", true)
    }

    @Test
    fun differentSoundIsBelowThreshold() {
        val a = f(tone(1.0, 300.0))
        val b = f(tone(1.0, 2400.0))
        val s = KeywordSpot.score(a, b)
        assertTrue("score=$s should be under the 62 threshold", s < 62)
    }

    @Test
    fun sameToneDifferentLengthIsBelowThreshold() {
        val a = f(tone(1.0, 300.0))
        val s = KeywordSpot.score(a, f(tone(2.5, 300.0)))
        assertTrue("score=$s (tempo change 2.5x) should be under 62", s < 62)
    }

    @Test
    fun noiseIsBelowThreshold() {
        val a = f(tone(1.0, 300.0))
        val s = KeywordSpot.score(a, f(noise(1.0)))
        assertTrue("score=$s should be under the 62 threshold", s < 62)
    }
}
