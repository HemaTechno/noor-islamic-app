package com.hematechno.baseera

import java.io.File
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import kotlin.math.sqrt
import kotlin.random.Random

/**
 * تشغيل حقيقي على كلام عربي مسجّل (ملفات Commons حرة) — مش على نغمات.
 * الهدف: هل الكاشف بيصحى على كلمة تانية بنفس الصوت؟ (الخطأ الخطير)
 * ملاحظة: الملفات مش صوت المستخدم، ومحدش بيتبعت.
 */
class ArabicSpeechTest {
    private val dir = File("/tmp/kws")

    private fun pcm(name: String): ShortArray {
        val b = File(dir, "$name.pcm").readBytes()
        val s = ShortArray(b.size / 2)
        for (i in s.indices) {
            val lo = b[2 * i].toInt() and 0xFF
            val hi = b[2 * i + 1].toInt()
            s[i] = ((hi shl 8) or lo).toShort()
        }
        return s
    }

    /** أعلى نافذة صوت (RMS) بطول ثانيتين ونص. */
    private fun loudest(s: ShortArray, seconds: Double = 2.5): ShortArray {
        val n = (KeywordSpot.RATE * seconds).toInt().coerceAtMost(s.size)
        if (s.size <= n) return s.copyOf()
        var best = 0
        var bestE = -1.0
        var i = 0
        while (i + n <= s.size) {
            var e = 0.0
            var k = i
            while (k < i + n) { e += s[k].toDouble() * s[k]; k += 320 }
            if (e > bestE) { bestE = e; best = i }
            i += 1600
        }
        return s.copyOfRange(best, best + n)
    }

    private fun addNoise(s: ShortArray, snrDb: Double): ShortArray {
        var p = 0.0
        for (v in s) p += v.toDouble() * v
        val rms = sqrt(p / s.size)
        val noiseRms = rms / Math.pow(10.0, snrDb / 20.0)
        return ShortArray(s.size) { i ->
            (s[i] + Random.nextDouble(-noiseRms, noiseRms)).toInt().coerceIn(-32768, 32767).toShort()
        }
    }

    private fun scale(s: ShortArray, f: Double) =
        ShortArray(s.size) { i -> (s[i] * f).toInt().coerceIn(-32768, 32767).toShort() }

    @Test
    fun realArabicSpeech() {
        assumeTrue("no speech fixtures", dir.isDirectory)
        val a = loudest(pcm("w1"))
        val b = loudest(pcm("w2"))
        assumeTrue("fixtures empty", a.isNotEmpty() && b.isNotEmpty())
        val tpl = KeywordSpot.frames(a, a.size)

        val positives = linkedMapOf(
            "same window" to a,
            "same + noise 20dB" to addNoise(a, 20.0),
            "same + noise 10dB" to addNoise(a, 10.0),
            "same at 50% level" to scale(a, 0.5)
        )
        val negatives = linkedMapOf("other Arabic phrase (w2)" to b)
        for (n in listOf("w3", "w4", "w5", "w6", "w7", "w8")) {
            val f = File(dir, "$n.pcm")
            if (f.exists()) negatives["other word $n"] = loudest(pcm(n))
        }

        var posOk = 0
        for ((k, v) in positives) {
            val s = KeywordSpot.score(tpl, KeywordSpot.frames(v, v.size))
            println("POS $k = $s")
            if (s >= WakeService.THRESHOLD) posOk++
        }
        var falseAccepts = 0
        for ((k, v) in negatives) {
            val s = KeywordSpot.score(tpl, KeywordSpot.frames(v, v.size))
            println("NEG $k = $s")
            if (s >= WakeService.THRESHOLD) falseAccepts++
        }
        println("SUMMARY positives=$posOk/${positives.size} falseAccepts=$falseAccepts/${negatives.size}")
        assertTrue("false accepts on real Arabic speech: $falseAccepts", falseAccepts == 0)
    }
}
