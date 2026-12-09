package com.hematechno.baseera

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.View
import android.view.KeyEvent
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File

/** The JSON blob the Dart side keeps in shared preferences (key widget-v1). */
object WidgetData {
    fun read(ctx: Context): JSONObject? {
        val sp = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val raw = sp.getString("flutter.widget-v1", null) ?: return null
        return try {
            JSONObject(raw)
        } catch (e: Exception) {
            null
        }
    }

    val labels = mapOf(
        "fajr" to "الفجر",
        "sunrise" to "الشروق",
        "dhuhr" to "الظهر",
        "asr" to "العصر",
        "maghrib" to "المغرب",
        "isha" to "العشاء"
    )

    fun label(key: String?): String = labels[key ?: ""] ?: "الصلاة القادمة"

    fun countdown(mins: Int): String {
        if (mins <= 0) return "دلوقتي"
        val h = mins / 60
        val m = mins % 60
        return if (h > 0) "باقي $h س $m د" else "باقي $m دقيقة"
    }
}

private fun parseColor(hex: String?, fallback: Int): Int = try {
    Color.parseColor(hex ?: "")
} catch (e: Exception) {
    fallback
}

/** The card itself: a rounded rect in the chosen colour and opacity, or the chosen photo dimmed. */
private fun bgBitmap(ctx: Context, st: JSONObject?): Bitmap {
    val w = 600
    val h = 320
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    val density = ctx.resources.displayMetrics.density
    val radius = (st?.optInt("radius", 28) ?: 28).toFloat() * density / 2f
    val path = Path()
    path.addRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), radius, radius, Path.Direction.CW)
    c.clipPath(path)
    var drew = false
    val photo = st?.optString("photo")
    if (!photo.isNullOrEmpty()) {
        val f = File(photo)
        if (f.exists()) {
            val opts = BitmapFactory.Options()
            opts.inSampleSize = 2
            val b = BitmapFactory.decodeFile(photo, opts)
            if (b != null) {
                c.drawBitmap(b, null, RectF(0f, 0f, w.toFloat(), h.toFloat()), Paint(Paint.FILTER_BITMAP_FLAG))
                c.drawColor(Color.argb(110, 0, 0, 0))
                drew = true
            }
        }
    }
    if (!drew) {
        val bg = parseColor(st?.optString("bg"), Color.parseColor("#0F1D3A"))
        val alpha = st?.optInt("alpha", 235) ?: 235
        c.drawColor(Color.argb(alpha, Color.red(bg), Color.green(bg), Color.blue(bg)))
    }
    return bmp
}

private fun applyStyle(rv: RemoteViews, ctx: Context, d: JSONObject?, textIds: IntArray, accentIds: IntArray, hijriId: Int?) {
    val st = d?.optJSONObject("style")
    rv.setImageViewBitmap(R.id.w_bg, bgBitmap(ctx, st))
    val text = parseColor(st?.optString("text"), Color.parseColor("#F4F2EA"))
    val accent = parseColor(st?.optString("accent"), Color.parseColor("#D9B36A"))
    for (id in textIds) rv.setTextColor(id, text)
    for (id in accentIds) rv.setTextColor(id, accent)
    if (hijriId != null && st != null && !st.optBoolean("showHijri", true)) {
        rv.setViewVisibility(hijriId, View.GONE)
    }
}

object Widgets {
    fun openApp(ctx: Context): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java)
        i.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        return PendingIntent.getActivity(ctx, 0, i, flags)
    }

    fun buildPrayer(ctx: Context): RemoteViews {
        val rv = RemoteViews(ctx.packageName, R.layout.widget_prayer)
        val d = WidgetData.read(ctx)
        rv.setTextViewText(R.id.w_next_label, WidgetData.label(d?.optString("next")))
        rv.setTextViewText(R.id.w_next_time, d?.optString("nextTime") ?: "--:--")
        rv.setTextViewText(R.id.w_next_in, WidgetData.countdown(d?.optInt("nextIn", 0) ?: 0))
        rv.setTextViewText(R.id.w_hijri, d?.optString("hijri") ?: "")
        applyStyle(rv, ctx, d, intArrayOf(R.id.w_next_label, R.id.w_hijri), intArrayOf(R.id.w_next_time, R.id.w_next_in), R.id.w_hijri)
        rv.setOnClickPendingIntent(R.id.w_root, openApp(ctx))
        return rv
    }

    fun buildAll(ctx: Context): RemoteViews {
        val rv = RemoteViews(ctx.packageName, R.layout.widget_all)
        val d = WidgetData.read(ctx)
        val times = d?.optJSONObject("times")
        rv.setTextViewText(R.id.w_next_label, WidgetData.label(d?.optString("next")))
        rv.setTextViewText(R.id.w_next_time, d?.optString("nextTime") ?: "--:--")
        rv.setTextViewText(R.id.w_hijri, d?.optString("hijri") ?: "")
        rv.setTextViewText(R.id.w_fajr, times?.optString("fajr") ?: "--:--")
        rv.setTextViewText(R.id.w_dhuhr, times?.optString("dhuhr") ?: "--:--")
        rv.setTextViewText(R.id.w_asr, times?.optString("asr") ?: "--:--")
        rv.setTextViewText(R.id.w_maghrib, times?.optString("maghrib") ?: "--:--")
        rv.setTextViewText(R.id.w_isha, times?.optString("isha") ?: "--:--")
        rv.setTextViewText(R.id.w_wird, d?.optString("wird") ?: "")
        applyStyle(
            rv, ctx, d,
            intArrayOf(R.id.w_next_label, R.id.w_hijri, R.id.w_fajr, R.id.w_dhuhr, R.id.w_asr, R.id.w_maghrib, R.id.w_isha),
            intArrayOf(R.id.w_next_time, R.id.w_wird),
            R.id.w_hijri
        )
        rv.setOnClickPendingIntent(R.id.w_root, openApp(ctx))
        return rv
    }

    /** A widget button is a media button: the audio service already listens for those, so the
     *  play/pause and skip controls work even when the app is closed. */
    fun mediaButton(ctx: Context, key: Int, id: Int): PendingIntent {
        val i = Intent(Intent.ACTION_MEDIA_BUTTON)
        i.setClass(ctx, com.ryanheise.audioservice.MediaButtonReceiver::class.java)
        i.putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, key))
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        return PendingIntent.getBroadcast(ctx, id, i, flags)
    }

    fun buildQuran(ctx: Context): RemoteViews {
        val rv = RemoteViews(ctx.packageName, R.layout.widget_quran)
        val d = WidgetData.read(ctx)
        val q = d?.optJSONObject("quran")
        rv.setTextViewText(R.id.w_q_title, q?.optString("title")?.takeIf { it.isNotEmpty() } ?: "تلاوة القرآن")
        rv.setTextViewText(R.id.w_q_reciter, q?.optString("reciter") ?: "اختر سورة من التطبيق")
        rv.setProgressBar(R.id.w_q_progress, 100, q?.optInt("progress", 0) ?: 0, false)
        val playing = q?.optBoolean("playing", false) ?: false
        rv.setImageViewResource(
            R.id.w_q_toggle,
            if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play
        )
        applyStyle(rv, ctx, d, intArrayOf(R.id.w_q_title), intArrayOf(R.id.w_q_reciter), null)
        rv.setOnClickPendingIntent(R.id.w_q_toggle, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, 11))
        rv.setOnClickPendingIntent(R.id.w_q_prev, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_PREVIOUS, 12))
        rv.setOnClickPendingIntent(R.id.w_q_next, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_NEXT, 13))
        rv.setOnClickPendingIntent(R.id.w_root, openApp(ctx))
        return rv
    }

    fun refreshAll(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx)
        val p = mgr.getAppWidgetIds(ComponentName(ctx, PrayerWidgetProvider::class.java))
        if (p.isNotEmpty()) mgr.updateAppWidget(p, buildPrayer(ctx))
        val a = mgr.getAppWidgetIds(ComponentName(ctx, AllWidgetProvider::class.java))
        if (a.isNotEmpty()) mgr.updateAppWidget(a, buildAll(ctx))
        val q = mgr.getAppWidgetIds(ComponentName(ctx, QuranWidgetProvider::class.java))
        if (q.isNotEmpty()) mgr.updateAppWidget(q, buildQuran(ctx))
    }
}

class PrayerWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        mgr.updateAppWidget(ids, Widgets.buildPrayer(context))
    }
}

class QuranWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        mgr.updateAppWidget(ids, Widgets.buildQuran(context))
    }
}

class AllWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        mgr.updateAppWidget(ids, Widgets.buildAll(context))
    }
}
