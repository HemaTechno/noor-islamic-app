package com.hematechno.baseera

import android.content.Context
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import kotlin.math.abs
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * كشف «يا بصيرة» على التليفون نفسه، من غير أي موديل ومن غير نت.
 *
 * الفكرة: بنسجّل الكلمة بصوته هو مرة واحدة (شاشة «تعرّف على صوتك»)، وبنحوّلها لبصمة زمنية:
 * ١٣ نطاق ترددي لكل إطار ٢٥ مللي. بعد كده السامع بيمسك نافذة صوت، بيحسب نفس الحاجة،
 * وبيقارن الاتنين بـDTW (مقارنة زمنية بتمطّط الزمن، فالسرعة المختلفة مش بتكسر المقارنة).
 *
 * **التكلفة:** صفر ميجا زيادة في الـAPK، ومفيش تحميل موديل، والحساب بسيط (Goertzel + DTW).
 * **اللي بيتقدم مقابل ده:** الدقة أقل من محرّك تجاري — دي مقارنة شكل صوتي مش تعرّف كلام،
 * فممكن تفوتها لو قالها بسرعة أو في ضوضاء، وممكن تصحى على كلام قريب منها. عشان كده
 * العتبة متظبطة، وفي مفتاح حساسية.
 */
object KeywordSpot {
    const val RATE = 16000
    private const val FRAME = 400      // ٢٥ مللي
    private const val HOP = 160        // ١٠ مللي
    private const val BANDS = 13
    private const val PREFS = "baseera_kws"
    private const val KEY = "tpl"

    private val freqs = IntArray(BANDS) { 120 + it * 280 } // ١٢٠Hz → ٣.٨ك

    /** نطاقات الطاقة لكل إطار، مطبّعة (٠-١). */
    fun frames(pcm: ShortArray, lenIn: Int): Array<DoubleArray> {
        // لو الرقم أكبر من اللي في البافر، نقصّه بدل ما نقرا بره الحدود.
        val len = min(lenIn, pcm.size)
        val count = max(0, (len - FRAME) / HOP + 1)
        val out = Array(count) { DoubleArray(BANDS) }
        for (f in 0 until count) {
            val off = f * HOP
            var sum = 0.0
            for (b in 0 until BANDS) {
                val e = goertzel(pcm, off, FRAME, freqs[b])
                out[f][b] = ln(1.0 + e)
                sum += out[f][b]
            }
            val mean = sum / BANDS
            for (b in 0 until BANDS) out[f][b] -= mean
        }
        // تطبيع الكل عشان مستوى الصوت مايفرقش
        var norm = 0.0
        for (fr in out) for (v in fr) norm += v * v
        norm = sqrt(norm)
        if (norm > 0.0) for (fr in out) for (b in 0 until BANDS) fr[b] /= norm
        return out
    }

    private fun goertzel(s: ShortArray, off: Int, n: Int, freq: Int): Double {
        val w = 2.0 * Math.PI * freq / RATE
        val c = 2.0 * Math.cos(w)
        var s0 = 0.0
        var s1 = 0.0
        var s2 = 0.0
        for (i in 0 until n) {
            s0 = s[off + i] / 32768.0 + c * s1 - s2
            s2 = s1
            s1 = s0
        }
        return s1 * s1 + s2 * s2 - c * s1 * s2
    }

    /** مسافة DTW مطبّعة بين نافذتين. */
    fun distance(a: Array<DoubleArray>, b: Array<DoubleArray>): Double {
        val n = a.size
        val m = b.size
        if (n == 0 || m == 0) return 1.0
        var prev = DoubleArray(m + 1) { Double.MAX_VALUE }
        var cur = DoubleArray(m + 1) { Double.MAX_VALUE }
        prev[0] = 0.0
        for (i in 1..n) {
            cur[0] = Double.MAX_VALUE
            for (j in 1..m) {
                var d = 0.0
                for (k in 0 until BANDS) {
                    val diff = a[i - 1][k] - b[j - 1][k]
                    d += diff * diff
                }
                d = sqrt(d)
                cur[j] = d + min(min(prev[j], cur[j - 1]), prev[j - 1])
            }
            val t = prev
            prev = cur
            cur = t
        }
        return prev[m] / (n + m)
    }

    fun hasTemplate(ctx: Context): Boolean =
        !ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null).isNullOrEmpty()

    fun clear(ctx: Context) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().remove(KEY).apply()
    }

    fun save(ctx: Context, tpl: Array<DoubleArray>) {
        val sb = StringBuilder()
        for (f in tpl) {
            for (b in 0 until BANDS) {
                if (sb.isNotEmpty()) sb.append(',')
                sb.append(String.format("%.4f", f[b]))
            }
            sb.append(';')
        }
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, sb.toString()).apply()
    }

    fun load(ctx: Context): Array<DoubleArray>? {
        val raw = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null) ?: return null
        return try {
            raw.split(";").filter { it.isNotBlank() }.map { row ->
                row.split(",").map { it.toDouble() }.toDoubleArray()
            }.toTypedArray()
        } catch (_: Throwable) {
            null
        }
    }

    /** بيسجّل ثانيتين ونص ويرجّع البصمة. */
    fun record(ctx: Context, seconds: Double = 2.5): Array<DoubleArray>? {
        val total = (RATE * seconds).toInt()
        val buf = ShortArray(total)
        var rec: AudioRecord? = null
        return try {
            val min = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
            rec = AudioRecord(MediaRecorder.AudioSource.MIC, RATE, AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT, max(min, total * 2))
            if (rec.state != AudioRecord.STATE_INITIALIZED) return null
            rec.startRecording()
            var read = 0
            while (read < total) {
                val n = rec.read(buf, read, total - read)
                if (n <= 0) break
                read += n
            }
            rec.stop()
            if (read < RATE) return null
            frames(buf, read)
        } catch (_: Throwable) {
            null
        } finally {
            try {
                rec?.release()
            } catch (_: Throwable) {
            }
        }
    }

    /**
     * ٠-١٠٠: قد إيه النافذة قريبة من الكلمة المسجّلة. أعلى = أقرب.
     *
     * المقياس ده اتظبط على قياسات فعلية (اختبارات JVM على نغمات وضوضاء):
     * نفس التسجيل ٠٫٠٠٠، نفس النغمة بسرعة مختلفة ٠٫٠٢٧، نغمة تانية ٠٫٠٥،
     * ضوضاء ٠٫٠٧. قبل كده كان المقام ٠٫٥٥ فكانت كل حاجة بتطلع ١٠٠ (يعني
     * الكاشف كان هيصحى على أي صوت). دلوقتي ٠٫٠٦ هي المدى الفعلي.
     */
    const val DIST_FULL = 0.06

    fun score(tpl: Array<DoubleArray>, live: Array<DoubleArray>): Int {
        val d = distance(tpl, live)
        val s = (1.0 - d / DIST_FULL) * 100.0
        return s.coerceIn(0.0, 100.0).toInt()
    }
}
