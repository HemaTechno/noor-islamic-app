package com.hematechno.baseera

import android.content.Context
import android.speech.tts.TextToSpeech
import java.util.Locale

/**
 * المساعد الصوتي: الكلام اللي بيسمعه ونطق الرد.
 *
 * النطق بصوت النظام العربي (TTS) — مفيش أي سيرفر ومفيش استنساخ صوت. لو التليفون مش
 * فيه صوت عربي، بيرجع false عشان الشاشة تقولها بصراحة بدل ما تسكت.
 */
object Assistant {
    private var tts: TextToSpeech? = null
    private var ready = false

    fun speak(ctx: Context, text: String): Boolean {
        if (text.isEmpty()) return false
        if (tts == null) {
            tts = TextToSpeech(ctx.applicationContext) { status ->
                ready = status == TextToSpeech.SUCCESS
                if (ready) {
                    try {
                        val ar = Locale("ar")
                        val r = tts?.setLanguage(ar)
                        if (r == TextToSpeech.LANG_MISSING_DATA || r == TextToSpeech.LANG_NOT_SUPPORTED) {
                            ready = false
                        } else {
                            tts?.setSpeechRate(0.95f)
                        }
                    } catch (_: Throwable) {
                        ready = false
                    }
                }
            }
        }
        return try {
            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "baseera")
            true
        } catch (_: Throwable) {
            false
        }
    }

    fun stop() {
        try {
            tts?.stop()
        } catch (_: Throwable) {
        }
    }

    /** «باقي ١٢ دقيقة على إقامة العصر» — من نفس خطة الإقامة اللي الودجت بيستخدمها. */
    fun iqamaLine(ctx: Context): String {
        val d = WidgetData.read(ctx) ?: return "مفيش مواقيت محفوظة لسه"
        val now = System.currentTimeMillis()
        val iq = WidgetData.iqamaNext(d, now)
        if (iq != null) {
            val left = (iq.second - now) / 60_000L
            val name = WidgetData.label(iq.first)
            return if (left <= 0L) "إقامة $name دلوقتي"
            else "باقي ${WidgetData.ar(left.toString())} دقيقة على إقامة $name"
        }
        val next = WidgetData.nextNow(d) ?: return "مفيش صلاة جاية"
        val left = (next.second - now) / 60_000L
        val name = WidgetData.label(next.first)
        return if (left <= 0L) "$name دلوقتي"
        else "باقي ${WidgetData.ar(left.toString())} دقيقة على $name"
    }

    fun clockNow(): String = WidgetData.ar(
        java.text.SimpleDateFormat("h:mm", Locale.US).format(java.util.Date())
    ) + " " + (if (java.util.Calendar.getInstance().get(java.util.Calendar.AM_PM) == 0) "ص" else "م")
}
