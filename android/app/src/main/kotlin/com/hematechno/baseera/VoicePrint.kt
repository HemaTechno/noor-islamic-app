package com.hematechno.baseera

import android.content.Context
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import kotlin.math.abs
import kotlin.math.sqrt

/**
 * بصمة الصوت: تسجيل «يا بصيرة» بصوته ومقارنة أي تسجيل تاني بيه.
 *
 * **بصراحة عن اللي هي بتعمله:** دي مش هوية متكلم (speaker ID). مفيش موديل على التليفون
 * بيعمل كده، ولو ادّعينا إنها بتفرّق بينه وبين أي حد تاني يبقى كدب. اللي بتعمله: بصمة
 * لشكل الكلمة نفسها — توزيع الطاقة على ١٢ فترة زمنية + معدل تقاطع الصفر + الطول. يعني
 * بتفرّق بين اللي بيقول «يا بصيرة» بنفس الإيقاع والسرعة وبين اللي بيقولها غير كده.
 *
 * وحد مهم: خدمة «يا بصيرة» بتستخدم محرّك التعرّف بتاع النظام، والنظام مش بيبعت لنا الصوت
 * الخام، فالمقارنة دي مش ممكنة جوه السامع. اللي بيشتغل بيها هو زرار «اختبر» في الإعدادات
 * عشان هو يشوف بنفسه الرقم.
 */
object VoicePrint {
    private const val PREFS = "baseera_voice"
    private const val KEY = "print"
    private const val N = 12
    private const val RATE = 16000

    fun hasPrint(ctx: Context): Boolean =
        !ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null).isNullOrEmpty()

    fun clear(ctx: Context) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().remove(KEY).apply()
    }

    /** بيسجّل ٣ ثواني ويرجّع البصمة، أو null لو المايك مش متاح. */
    fun record(ctx: Context, seconds: Int = 3): DoubleArray? {
        val total = RATE * seconds
        val buf = ShortArray(total)
        var rec: AudioRecord? = null
        return try {
            val min = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
            rec = AudioRecord(MediaRecorder.AudioSource.MIC, RATE, AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT, maxOf(min, total * 2))
            if (rec.state != AudioRecord.STATE_INITIALIZED) return null
            rec.startRecording()
            var read = 0
            while (read < total) {
                val n = rec.read(buf, read, total - read)
                if (n <= 0) break
                read += n
            }
            rec.stop()
            if (read < RATE / 2) return null
            fingerprint(buf, read)
        } catch (_: Throwable) {
            null
        } finally {
            try {
                rec?.release()
            } catch (_: Throwable) {
            }
        }
    }

    /** ١٢ فترة طاقة + معدل تقاطع الصفر. */
    private fun fingerprint(buf: ShortArray, len: Int): DoubleArray {
        val out = DoubleArray(N + 1)
        val step = maxOf(1, len / N)
        for (i in 0 until N) {
            val from = i * step
            val to = minOf(len, from + step)
            var sum = 0.0
            for (j in from until to) {
                val v = buf[j] / 32768.0
                sum += v * v
            }
            out[i] = sqrt(sum / maxOf(1, to - from))
        }
        var cross = 0
        for (j in 1 until len) {
            if ((buf[j - 1] < 0 && buf[j] >= 0) || (buf[j - 1] >= 0 && buf[j] < 0)) cross++
        }
        out[N] = cross.toDouble() / len
        return out
    }

    fun save(ctx: Context, print: DoubleArray) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(KEY, print.joinToString(","))
            .apply()
    }

    private fun load(ctx: Context): DoubleArray? {
        val raw = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null) ?: return null
        return try {
            raw.split(",").map { it.toDouble() }.toDoubleArray()
        } catch (_: Throwable) {
            null
        }
    }

    /** ٠ لـ ١٠٠: قد إيه التسجيل الجديد قريب من المحفوظ. */
    fun score(ctx: Context, print: DoubleArray): Int {
        val saved = load(ctx) ?: return -1
        if (saved.size != print.size) return -1
        var num = 0.0
        var a = 0.0
        var b = 0.0
        for (i in print.indices) {
            num += saved[i] * print[i]
            a += saved[i] * saved[i]
            b += print[i] * print[i]
        }
        if (a <= 0.0 || b <= 0.0) return 0
        val cos = num / (sqrt(a) * sqrt(b))
        return (cos.coerceIn(0.0, 1.0) * 100).toInt()
    }
}
