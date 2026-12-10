package com.hematechno.baseera

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.os.Build
import android.view.KeyEvent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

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


    /** The next prayer from the day's own instants, so the widget keeps going with the app shut. */
    fun nextNow(d: JSONObject?): Triple<String, Long, String>? {
        val now = System.currentTimeMillis()
        var best: Triple<String, Long, String>? = null
        // Today's five first, then tomorrow's: at night the widget moves to fajr on its own.
        for (name in arrayOf("timesMs", "timesTomorrow")) {
            val times = d?.optJSONObject(name) ?: continue
            for (k in times.keys()) {
                val o = times.optJSONObject(k) ?: continue
                val ms = o.optLong("ms", 0L)
                if (ms <= now) continue
                if (best == null || ms < best!!.second) best = Triple(k, ms, o.optString("label", ""))
            }
        }
        return best
    }

    fun label(key: String?): String = labels[key ?: ""] ?: "الصلاة القادمة"

    fun countdown(mins: Int): String {
        if (mins <= 0) return "دلوقتي"
        val h = mins / 60
        val m = mins % 60
        return if (h > 0) "باقي $h س $m د" else "باقي $m دقيقة"
    }

    private fun ar(s: String): String {
        val d = "٠١٢٣٤٥٦٧٨٩"
        return s.map { c -> if (c.isDigit()) d[c - '0'] else c }.joinToString("")
    }

    /** The hero countdown: "٠١:٠٩", always two digits each side. */
    fun clock(mins: Int): String {
        if (mins <= 0) return ar("00:00")
        val h = mins / 60
        val m = mins % 60
        return ar("${h.toString().padStart(2, '0')}:${m.toString().padStart(2, '0')}")
    }

    /** The countdown in Latin digits, for the widget's own ticking clock and its fallback. */
    fun clockLatin(mins: Int): String {
        if (mins <= 0) return "00:00"
        val h = mins / 60
        val m = mins % 60
        return if (h > 0) "$h:${m.toString().padStart(2, '0')}" else "$m:00"
    }

    fun shortCountdown(mins: Int): String {
        if (mins <= 0) return "دلوقتي"
        val h = mins / 60
        val m = mins % 60
        return if (h > 0) "$h:${m.toString().padStart(2, '0')}" else "$m د"
    }
}

private fun parseColor(hex: String?, fallback: Int): Int = try {
    Color.parseColor(hex ?: "")
} catch (e: Exception) {
    fallback
}

/** How much of the interval has passed since the previous prayer, 0..100, for the widget's arc.
 *  Same meaning as the ring on the home card: empty straight after a prayer, full at the next. */
/** Today's Hijri line. The app leaves a table of the coming 45 days plus the minute the date
 *  turns at maghrib, so the widget is right for weeks with the app shut and still turns at
 *  maghrib; an older payload without the table falls back to its single line. */
/** حبر الودجت: بنقرا ورق الحائط نفسه ونحسب متوسط إضاءته، فالكلام يبقى أبيض على الخلفية
 *  الغامقة وغامق على الفاتحة. لو مقدرناش نقرا ورق الحائط (صلاحية أو لانشر مقفول)
 *  بنرجع للأبيض بظل، وده اللي بيمشي في أغلب الحالات. */
private fun heroInk(ctx: Context): Pair<Int, Int> {
    val lightInk = Color.parseColor("#12140F")
    val lightSub = Color.parseColor("#3F463F")
    val darkInk = Color.WHITE
    val darkSub = Color.parseColor("#D2DCD6")
    return try {
        val wm = android.app.WallpaperManager.getInstance(ctx)
        val full = wm.drawable ?: return darkInk to darkSub
        // بنصغّر ورق الحائط لـ٦×٦ نقط وبنقيس متوسط إضاءتها.
        val small = Bitmap.createBitmap(6, 6, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(small)
        full.setBounds(0, 0, 6, 6)
        full.draw(canvas)
        var sum = 0.0
        for (x in 0 until 6) {
            for (y in 0 until 6) {
                val c = small.getPixel(x, y)
                sum += 0.299 * Color.red(c) + 0.587 * Color.green(c) + 0.114 * Color.blue(c)
            }
        }
        val lum = sum / 36.0 / 255.0
        if (lum > 0.6) lightInk to lightSub else darkInk to darkSub
    } catch (_: Throwable) {
        darkInk to darkSub
    }
}

private fun hijriLine(d: JSONObject?): String {
    val now = System.currentTimeMillis()
    val table = d?.optJSONObject("hijriDays")
    if (table != null) {
        val c = java.util.Calendar.getInstance()
        c.timeInMillis = now
        val key = String.format(
            java.util.Locale.US,
            "%04d-%02d-%02d",
            c.get(java.util.Calendar.YEAR),
            c.get(java.util.Calendar.MONTH) + 1,
            c.get(java.util.Calendar.DAY_OF_MONTH)
        )
        // Past maghrib the date is tomorrow's, the same rule the app uses.
        val flip = d.optInt("hijriFlipMinute", -1)
        val minute = c.get(java.util.Calendar.HOUR_OF_DAY) * 60 + c.get(java.util.Calendar.MINUTE)
        val day = if (flip >= 0 && minute >= flip) {
            val n = java.util.Calendar.getInstance()
            n.timeInMillis = now
            n.add(java.util.Calendar.DAY_OF_MONTH, 1)
            String.format(
                java.util.Locale.US,
                "%04d-%02d-%02d",
                n.get(java.util.Calendar.YEAR),
                n.get(java.util.Calendar.MONTH) + 1,
                n.get(java.util.Calendar.DAY_OF_MONTH)
            )
        } else key
        val v = table.optString(day, "")
        if (v.isNotEmpty()) return v
    }
    val maghribAt = d?.optLong("maghribAt", 0L) ?: 0L
    val flipped = maghribAt > 0L && now >= maghribAt
    return if (flipped) d?.optString("hijriNext", "") ?: "" else d?.optString("hijri", "") ?: ""
}

private fun arcPercent(d: JSONObject?): Int {
    val now = System.currentTimeMillis()
    val nextAt = WidgetData.nextNow(d)?.second ?: (d?.optLong("nextAt", 0L) ?: 0L)
    if (nextAt <= 0L) return 0
    var prevAt = d?.optLong("prevAt", 0L) ?: 0L
    if (prevAt <= 0L || prevAt >= nextAt) {
        // Nothing stored (or a stale value): take the latest of today's instants that has passed.
        val times = d?.optJSONObject("timesMs")
        if (times != null) for (k in times.keys()) {
            val ms = times.optJSONObject(k)?.optLong("ms", 0L) ?: 0L
            if (ms > 0L && ms <= now && ms < nextAt && ms > prevAt) prevAt = ms
        }
    }
    if (prevAt <= 0L || nextAt <= prevAt) return 0
    val share = (now - prevAt).toDouble() / (nextAt - prevAt).toDouble()
    return (share.coerceIn(0.0, 1.0) * 100.0).toInt()
}

/** Puts the interval arc on a ring ProgressBar, in the theme's own gold where Android allows it. */
private fun arc(rv: RemoteViews, id: Int, d: JSONObject?) {
    rv.setProgressBar(id, 100, arcPercent(d), false)
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        try {
            val accent = parseColor(d?.optJSONObject("style")?.optString("accent"), 0xFFD9B36A.toInt())
            rv.setColorStateList(id, "setProgressTintList", android.content.res.ColorStateList.valueOf(accent))
            rv.setColorStateList(
                id,
                "setProgressBackgroundTintList",
                android.content.res.ColorStateList.valueOf(0x38FFFFFF)
            )
        } catch (_: Throwable) {
        }
    }
}

/** Everything the widget tab can change, read once per redraw. */
private class Look(d: JSONObject?) {
    private val st = d?.optJSONObject("style")

    val bgHex: String = st?.optString("bg", "#0F1D3A") ?: "#0F1D3A"
    val alpha: Int = st?.optInt("alpha", 235) ?: 235
    val radius: Int = st?.optInt("radius", 28) ?: 28
    val textHex: String = st?.optString("text", "#FFFFFF") ?: "#FFFFFF"
    val accentHex: String = st?.optString("accent", "#D9B36A") ?: "#D9B36A"
    val iconTintHex: String = st?.optString("iconTint", "").orEmpty()
    val auto: Boolean = st?.optBoolean("auto", true) ?: true
    val font: String = st?.optString("font", "almarai") ?: "almarai"
    val photo: String? = st?.optString("photo", "").orEmpty().takeIf { it.isNotEmpty() }
    val zoom: Float = (st?.optDouble("photoZoom", 1.0) ?: 1.0).toFloat()
    val px: Float = (st?.optDouble("photoX", 0.5) ?: 0.5).toFloat()
    val py: Float = (st?.optDouble("photoY", 0.5) ?: 0.5).toFloat()
    val showIcons: Boolean = st?.optBoolean("showIcons", true) ?: true
    val iconStyle: String = st?.optString("iconStyle", "accent") ?: "accent"
    val showHijri: Boolean = st?.optBoolean("showHijri", true) ?: true
    val showGreg: Boolean = st?.optBoolean("showGreg", true) ?: true
    val showCity: Boolean = st?.optBoolean("showCity", true) ?: true
    val showWeather: Boolean = st?.optBoolean("showWeather", true) ?: true
    val countdown: Boolean = st?.optBoolean("countdown", true) ?: true
    val highlight: Boolean = st?.optBoolean("highlight", true) ?: true
    val showDay: Boolean = st?.optBoolean("showDay", true) ?: true
    val prayBgHex: String = st?.optString("prayBg", "#0B0B0E") ?: "#0B0B0E"
    val prayRadius: Int = st?.optInt("prayRadius", 36) ?: 36
    val markBgHex: String = st?.optString("markBg", "#1B3560") ?: "#1B3560"
    val markRadius: Int = st?.optInt("markRadius", 34) ?: 34
    private val rowOn = st?.optJSONObject("rowOn")

    fun rowVisible(key: String): Boolean = rowOn?.optBoolean(key, true) ?: true
    fun iconsOn(): Boolean = showIcons && iconStyle != "none"
    fun iconColor(): Int = parseColor(
        if (iconStyle == "text") textHex else if (iconTintHex.isNotEmpty()) iconTintHex else accentHex,
        Color.WHITE
    )
}

private val TEXT_FALLBACK = Color.parseColor("#F4F2EA")

/** White when a photo is behind the text (it is dimmed), otherwise the chosen colour. */
private fun textColor(l: Look, photoDrawn: Boolean): Int =
    if (l.auto && photoDrawn) Color.WHITE else parseColor(l.textHex, TEXT_FALLBACK)

private fun layoutFor(font: String, prayer: Boolean): Int = when (font) {
    "ruqaa" -> if (prayer) R.layout.widget_prayer_ruqaa else R.layout.widget_all_ruqaa
    "amiri" -> if (prayer) R.layout.widget_prayer_amiri else R.layout.widget_all_amiri
    else -> if (prayer) R.layout.widget_prayer else R.layout.widget_all
}

/**
 * The card itself: a rounded rect in the chosen colour and opacity, or the chosen photo with the
 * same cover / zoom / centre crop the settings screen previews. Returns the bitmap and whether a
 * photo was actually drawn (the text colour follows that).
 */
private fun cardBitmap(
    ctx: Context,
    l: Look,
    bgHex: String,
    radiusDp: Int,
    width: Int = 600,
    height: Int = 320
): Pair<Bitmap, Boolean> {
    val w = width
    val h = height
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    val density = ctx.resources.displayMetrics.density
    val radius = radiusDp.toFloat() * density / 2f
    val path = Path()
    path.addRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), radius, radius, Path.Direction.CW)
    c.clipPath(path)
    var drew = false
    val photo = l.photo
    if (photo != null && File(photo).exists()) {
        val opts = BitmapFactory.Options()
        opts.inSampleSize = 2
        val b = BitmapFactory.decodeFile(photo, opts)
        if (b != null && b.width > 0 && b.height > 0) {
            val nw = b.width.toFloat()
            val nh = b.height.toFloat()
            val zoom = if (l.zoom <= 0f) 1f else l.zoom
            val scale = max(w / nw, h / nh) * zoom
            val iw = nw * scale
            val ih = nh * scale
            val hx = (w / 2f) / iw
            val hy = (h / 2f) / ih
            val cx = l.px.coerceIn(min(hx, 0.5f), max(1f - hx, 0.5f))
            val cy = l.py.coerceIn(min(hy, 0.5f), max(1f - hy, 0.5f))
            val m = Matrix()
            m.postScale(scale, scale)
            m.postTranslate(w / 2f - cx * iw, h / 2f - cy * ih)
            c.drawBitmap(b, m, Paint(Paint.FILTER_BITMAP_FLAG))
            c.drawColor(Color.argb(110, 0, 0, 0))
            drew = true
        }
    }
    if (!drew) {
        val bg = parseColor(bgHex, Color.parseColor("#0F1D3A"))
        c.drawColor(Color.argb(l.alpha, Color.red(bg), Color.green(bg), Color.blue(bg)))
    }
    // The app's own logo file, in the corner of every card: the same mark as the launcher icon
    // and the splash, not a drawing of it.
    try {
        val logo = BitmapFactory.decodeResource(ctx.resources, R.drawable.logo)
        if (logo != null) {
            val size = 26f * density
            val pad = 8f * density
            val dst = RectF(pad, h - size - pad, pad + size, h - pad)
            val lp = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
            // The logo in its own colours: tinting it to one colour made بصيرة read as a plain
            // mosque icon instead of the app's own mark.
            c.drawBitmap(logo, null, dst, lp)
        }
    } catch (_: Throwable) {
    }
    return Pair(bmp, drew)
}

/** Small vector icons, drawn here so no icon font or drawable has to be bundled. */
/// The countdown is a Chronometer: the launcher redraws it every second on its own, in Latin
/// digits, so the widget neither wakes the app nor refreshes itself to keep time.
private fun countDown(rv: RemoteViews, id: Int, atMs: Long, fallback: String) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && atMs > 0L) {
        val left = (atMs - System.currentTimeMillis()).coerceAtLeast(0L)
        rv.setChronometerCountDown(id, true)
        rv.setChronometer(id, android.os.SystemClock.elapsedRealtime() + left, null, true)
    } else {
        rv.setTextViewText(id, fallback)
    }
}

/// The player widget's banner square: the surah's name on the app's green, drawn once per name
/// and kept, because the widget refreshes every couple of seconds while a surah plays.
private val artCache = HashMap<String, Bitmap>()

private fun artBitmap(title: String, accent: Int): Bitmap {
    val key = "$title|$accent"
    artCache[key]?.let { return it }
    if (artCache.size > 8) artCache.clear()
    val s = 108
    val bmp = Bitmap.createBitmap(s, s, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    val p = Paint(Paint.ANTI_ALIAS_FLAG)
    val rr = RectF(1f, 1f, s - 1f, s - 1f)
    p.shader = android.graphics.LinearGradient(
        0f, 0f, 0f, s.toFloat(),
        Color.parseColor("#164A42"), Color.parseColor("#09201D"),
        android.graphics.Shader.TileMode.CLAMP
    )
    c.drawRoundRect(rr, s * 0.24f, s * 0.24f, p)
    p.shader = null
    p.style = Paint.Style.STROKE
    p.strokeWidth = 2f
    p.color = accent
    c.drawRoundRect(rr, s * 0.24f, s * 0.24f, p)
    p.style = Paint.Style.FILL
    val tp = Paint(Paint.ANTI_ALIAS_FLAG)
    tp.color = Color.parseColor("#F6F1E7")
    tp.textAlign = Paint.Align.CENTER
    tp.typeface = android.graphics.Typeface.create("serif", android.graphics.Typeface.BOLD)
    var size = s * 0.34f
    tp.textSize = size
    while (size > 9f && tp.measureText(title) > s * 0.76f) {
        size -= 1f
        tp.textSize = size
    }
    val fm = tp.fontMetrics
    c.drawText(title, s / 2f, s / 2f - (fm.ascent + fm.descent) / 2f, tp)
    p.color = accent
    p.strokeWidth = 1.5f
    c.drawLine(s * 0.32f, s * 0.74f, s * 0.68f, s * 0.74f, p)
    artCache[key] = bmp
    return bmp
}

private fun seekIntent(ctx: Context, ms: Long, id: Int): PendingIntent {
    val i = Intent(ctx, MainActivity::class.java)
        .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        .putExtra("seekMs", ms)
    val flags = PendingIntent.FLAG_UPDATE_CURRENT or
        (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
    return PendingIntent.getActivity(ctx, id, i, flags)
}

private fun iconBitmap(ctx: Context, kind: String, color: Int, sizeDp: Int = 16): Bitmap {
    val s = (sizeDp * ctx.resources.displayMetrics.density).toInt().coerceAtLeast(8)
    val bmp = Bitmap.createBitmap(s, s, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    val p = Paint(Paint.ANTI_ALIAS_FLAG)
    p.color = color
    p.style = Paint.Style.STROKE
    p.strokeWidth = s * 0.09f
    p.strokeCap = Paint.Cap.ROUND
    val u = s.toFloat()
    fun sun(cx: Float, cy: Float, r: Float, rays: Boolean) {
        p.style = Paint.Style.FILL
        c.drawCircle(cx, cy, r, p)
        if (rays) {
            p.style = Paint.Style.STROKE
            for (i in 0 until 8) {
                val a = Math.toRadians((i * 45).toDouble())
                c.drawLine(
                    cx + (r * 1.5f * cos(a)).toFloat(), cy + (r * 1.5f * sin(a)).toFloat(),
                    cx + (r * 2.1f * cos(a)).toFloat(), cy + (r * 2.1f * sin(a)).toFloat(), p
                )
            }
        }
    }
    when (kind) {
        "sun" -> sun(u * 0.5f, u * 0.5f, u * 0.2f, true)
        "sunrise", "sunset" -> {
            p.style = Paint.Style.FILL
            c.drawCircle(u * 0.5f, u * 0.58f, u * 0.2f, p)
            p.style = Paint.Style.STROKE
            c.drawLine(u * 0.12f, u * 0.84f, u * 0.88f, u * 0.84f, p)
            val up = kind == "sunrise"
            val y1 = if (up) u * 0.30f else u * 0.12f
            val y2 = if (up) u * 0.12f else u * 0.30f
            c.drawLine(u * 0.5f, y1, u * 0.5f, y2, p)
            c.drawLine(u * 0.5f, y2, u * 0.36f, y2 + (if (up) u * 0.12f else -u * 0.12f), p)
            c.drawLine(u * 0.5f, y2, u * 0.64f, y2 + (if (up) u * 0.12f else -u * 0.12f), p)
        }
        "moon" -> {
            val path = Path()
            path.addCircle(u * 0.5f, u * 0.5f, u * 0.34f, Path.Direction.CW)
            val cut = Path()
            cut.addCircle(u * 0.66f, u * 0.38f, u * 0.3f, Path.Direction.CW)
            path.op(cut, Path.Op.DIFFERENCE)
            p.style = Paint.Style.FILL
            c.drawPath(path, p)
        }
        "bell" -> {
            val path = Path()
            path.moveTo(u * 0.24f, u * 0.7f)
            path.lineTo(u * 0.3f, u * 0.62f)
            path.lineTo(u * 0.3f, u * 0.44f)
            path.cubicTo(u * 0.3f, u * 0.2f, u * 0.7f, u * 0.2f, u * 0.7f, u * 0.44f)
            path.lineTo(u * 0.7f, u * 0.62f)
            path.lineTo(u * 0.76f, u * 0.7f)
            path.close()
            p.style = Paint.Style.FILL
            c.drawPath(path, p)
            c.drawCircle(u * 0.5f, u * 0.8f, u * 0.08f, p)
        }
        "cloud", "cloudSun" -> {
            if (kind == "cloudSun") sun(u * 0.3f, u * 0.32f, u * 0.14f, true)
            p.style = Paint.Style.FILL
            val cy = if (kind == "cloudSun") u * 0.62f else u * 0.52f
            c.drawCircle(u * 0.34f, cy, u * 0.18f, p)
            c.drawCircle(u * 0.55f, cy - u * 0.06f, u * 0.22f, p)
            c.drawCircle(u * 0.74f, cy, u * 0.16f, p)
            c.drawRect(u * 0.34f, cy, u * 0.74f, cy + u * 0.18f, p)
        }
        else -> {
            p.style = Paint.Style.FILL
            c.drawCircle(u * 0.5f, u * 0.5f, u * 0.22f, p)
        }
    }
    return bmp
}

private fun weatherKind(code: Int, night: Boolean): String = when {
    code <= 1 -> if (night) "moon" else "sun"
    code == 2 -> if (night) "moon" else "cloudSun"
    else -> "cloud"
}

object Widgets {
    fun openApp(ctx: Context): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java)
        i.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        return PendingIntent.getActivity(ctx, 0, i, flags)
    }

    private fun weather(ctx: Context, d: JSONObject?, l: Look, rv: RemoteViews) {
        val w = d?.optJSONObject("weather")
        val temp = w?.optInt("t", Int.MIN_VALUE) ?: Int.MIN_VALUE
        val code = w?.optInt("c", 0) ?: 0
        val city = d?.optString("city", "").orEmpty()
        val showTemp = l.showWeather && temp != Int.MIN_VALUE
        if (showTemp) {
            val hour = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY)
            rv.setImageViewBitmap(R.id.w_wicon, iconBitmap(ctx, weatherKind(code, hour < 6 || hour >= 18), l.iconColor(), 12))
        } else {
            rv.setViewVisibility(R.id.w_wicon, View.GONE)
        }
        val line = if (l.showCity) {
            if (showTemp) "$city · $temp°" else city
        } else if (showTemp) {
            "$temp°"
        } else ""
        rv.setTextViewText(R.id.w_city, line)
        if (line.isEmpty()) rv.setViewVisibility(R.id.w_city, View.GONE)
    }

    private fun dates(d: JSONObject?, l: Look, rv: RemoteViews) {
        val parts = ArrayList<String>()
        if (l.showGreg) d?.optString("greg", "").orEmpty().takeIf { it.isNotEmpty() }?.let { parts.add(it) }
        if (l.showHijri) {
            // The Hijri day starts at maghrib: after the instant the app computed, show the next day.
            val line = hijriLine(d)
            line.orEmpty().takeIf { it.isNotEmpty() }?.let { parts.add(it) }
        }
        val line = parts.joinToString("  •  ")
        rv.setTextViewText(R.id.w_hijri, line)
        if (line.isEmpty()) rv.setViewVisibility(R.id.w_hijri, View.GONE)
    }

    fun buildPrayer(ctx: Context): RemoteViews {
        val d = WidgetData.read(ctx)
        val l = Look(d)
        val rv = RemoteViews(ctx.packageName, layoutFor(l.font, true))
        val (bmp, photoDrawn) = cardBitmap(ctx, l, l.markBgHex, l.markRadius, 480, 256)
        rv.setImageViewBitmap(R.id.w_bg, bmp)
        val text = textColor(l, photoDrawn)
        val accent = parseColor(l.accentHex, Color.parseColor("#D9B36A"))

        dates(d, l, rv)
        weather(ctx, d, l, rv)
        val fresh = WidgetData.nextNow(d)
        val nextKey = fresh?.first ?: d?.optString("next")
        rv.setTextViewText(R.id.w_next_label, if (l.showDay) WidgetData.label(nextKey) else "")
        if (!l.showDay) rv.setViewVisibility(R.id.w_next_label, View.GONE)
        val nextTimeText = fresh?.third?.takeIf { it.isNotEmpty() } ?: d?.optString("nextTime") ?: "--:--"
        rv.setTextViewText(R.id.w_next_time, nextTimeText)
        // The countdown ticks on the widget's own clock: the system redraws it every second
        // without waking the app or refreshing the widget.
        val nextAt = fresh?.second ?: (d?.optLong("nextAt", 0L) ?: 0L)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && nextAt > 0L) {
            val left = (nextAt - System.currentTimeMillis()).coerceAtLeast(0L)
            rv.setChronometerCountDown(R.id.w_next_in, true)
            rv.setChronometer(
                R.id.w_next_in,
                android.os.SystemClock.elapsedRealtime() + left,
                null,
                true
            )
        } else {
            rv.setTextViewText(R.id.w_next_in, WidgetData.countdown(d?.optInt("nextIn", 0) ?: 0))
        }
        // One alarm at the prayer itself, so the widget turns to the next one even with the
        // app closed. The ticking in between costs nothing.
        if (nextAt > 0L) WidgetTick.arm(ctx, nextAt)

        if (l.iconsOn()) {
            rv.setImageViewBitmap(R.id.w_bell, iconBitmap(ctx, "bell", l.iconColor(), 14))
        } else {
            rv.setViewVisibility(R.id.w_bell, View.GONE)
        }

        rv.setTextColor(R.id.w_next_label, text)
        rv.setTextColor(R.id.w_next_time, text)
        rv.setTextColor(R.id.w_next_in, accent)
        rv.setTextColor(R.id.w_hijri, parseColor(l.textHex, TEXT_FALLBACK))
        rv.setTextColor(R.id.w_city, parseColor(l.textHex, TEXT_FALLBACK))
        rv.setOnClickPendingIntent(R.id.w_root, openApp(ctx))
        return rv
    }

    fun buildAll(ctx: Context): RemoteViews {
        val d = WidgetData.read(ctx)
        val l = Look(d)
        val rv = RemoteViews(ctx.packageName, layoutFor(l.font, false))
        val (bmp, photoDrawn) = cardBitmap(ctx, l, l.prayBgHex, l.prayRadius)
        rv.setImageViewBitmap(R.id.w_bg, bmp)
        val text = textColor(l, photoDrawn)
        val accent = parseColor(l.accentHex, Color.parseColor("#D9B36A"))
        val times = d?.optJSONObject("times")
        val nextKey = d?.optString("next", "") ?: ""
        val mins = d?.optInt("nextIn", 0) ?: 0

        dates(d, l, rv)
        weather(ctx, d, l, rv)
        rv.setTextViewText(R.id.w_next_label, WidgetData.label(nextKey))
        rv.setTextViewText(R.id.w_next_time, d?.optString("nextTime") ?: "--:--")

        val cols = listOf(
            Triple("fajr", R.id.w_col_fajr, R.id.w_fajr),
            Triple("dhuhr", R.id.w_col_dhuhr, R.id.w_dhuhr),
            Triple("asr", R.id.w_col_asr, R.id.w_asr),
            Triple("maghrib", R.id.w_col_maghrib, R.id.w_maghrib),
            Triple("isha", R.id.w_col_isha, R.id.w_isha)
        )
        val icons = mapOf(
            "fajr" to R.id.w_icon_fajr,
            "dhuhr" to R.id.w_icon_dhuhr,
            "asr" to R.id.w_icon_asr,
            "maghrib" to R.id.w_icon_maghrib,
            "isha" to R.id.w_icon_isha
        )
        val kinds = mapOf(
            "fajr" to "sunrise",
            "dhuhr" to "sun",
            "asr" to "sun",
            "maghrib" to "sunset",
            "isha" to "moon"
        )
        for ((key, colId, valueId) in cols) {
            if (!l.rowVisible(key)) {
                rv.setViewVisibility(colId, View.GONE)
                continue
            }
            val isNext = key == nextKey
            val value = if (isNext && l.countdown) WidgetData.shortCountdown(mins) else times?.optString(key) ?: "--:--"
            rv.setTextViewText(valueId, value)
            rv.setTextColor(valueId, if (isNext && l.highlight) accent else text)
            val iconId = icons[key]
            if (iconId != null && l.iconsOn()) {
                rv.setImageViewBitmap(iconId, iconBitmap(ctx, kinds[key] ?: "sun", l.iconColor(), 13))
            } else if (iconId != null) {
                rv.setViewVisibility(iconId, View.GONE)
            }
        }

        rv.setTextViewText(R.id.w_wird, d?.optString("wird") ?: "")
        rv.setTextColor(R.id.w_next_label, text)
        rv.setTextColor(R.id.w_next_time, text)
        rv.setTextColor(R.id.w_hijri, parseColor(l.textHex, TEXT_FALLBACK))
        rv.setTextColor(R.id.w_city, parseColor(l.textHex, TEXT_FALLBACK))
        rv.setTextColor(R.id.w_wird, accent)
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

    /** The one widget: countdown hero, one date line, one reciter line, five controls. */
    fun buildNow(ctx: Context): RemoteViews {
        val d = WidgetData.read(ctx)
        val rv = RemoteViews(ctx.packageName, R.layout.widget_now)
        val freshNow = WidgetData.nextNow(d)
        val nextKey = freshNow?.first ?: d?.optString("next", "") ?: ""
        val mins = d?.optInt("nextIn", 0) ?: 0
        // The home card's order: «الصلاة القادمة», the name big, the countdown, then the adhan
        // time and the day's times under it.
        rv.setTextViewText(R.id.w_now_label, "الصلاة القادمة")
        rv.setTextViewText(R.id.w_now_name, WidgetData.label(nextKey))
        countDown(
            rv,
            R.id.w_now_count,
            freshNow?.second ?: (d?.optLong("nextAt", 0L) ?: 0L),
            WidgetData.clockLatin(mins)
        )
        val nextTimeText = freshNow?.third?.takeIf { it.isNotEmpty() }
            ?: d?.optString("nextTime") ?: "--:--"
        rv.setTextViewText(R.id.w_now_adhan, "الأذان $nextTimeText")
        val times = d?.optJSONObject("times")
        if (times != null) {
            val parts = ArrayList<String>()
            for (k in arrayOf("fajr", "dhuhr", "asr", "maghrib", "isha")) {
                val t = times.optString(k, "")
                if (t.isNotEmpty()) parts.add("${WidgetData.label(k)} $t")
            }
            rv.setTextViewText(R.id.w_now_times, parts.joinToString(" · "))
        }

        arc(rv, R.id.w_now_ring, d)

        val q = d?.optJSONObject("quran")
        val playing = q?.optBoolean("playing", false) ?: false
        rv.setImageViewResource(
            R.id.w_now_toggle,
            if (playing) R.drawable.ic_w_pause else R.drawable.ic_w_play
        )
        if (playing) {
            rv.setProgressBar(R.id.w_now_progress, 100, q?.optInt("progress", 0) ?: 0, false)
            rv.setViewVisibility(R.id.w_now_progress, View.VISIBLE)
        } else {
            rv.setViewVisibility(R.id.w_now_progress, View.GONE)
        }
        rv.setOnClickPendingIntent(R.id.w_now_toggle, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, 21))
        rv.setOnClickPendingIntent(R.id.w_now_surah_next, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_NEXT, 22))
        rv.setOnClickPendingIntent(R.id.w_now_surah_prev, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_PREVIOUS, 23))
        rv.setOnClickPendingIntent(R.id.w_now_reciter_next, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_FAST_FORWARD, 24))
        rv.setOnClickPendingIntent(R.id.w_now_reciter_prev, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_REWIND, 25))
        // One alarm at the prayer itself, so the widget turns to the next one even with the app
        // closed. The ticking in between costs nothing.
        val nextAt = freshNow?.second ?: (d?.optLong("nextAt", 0L) ?: 0L)
        if (nextAt > 0L) WidgetTick.arm(ctx, nextAt)
        WidgetTick.armQuarter(ctx)
        rv.setOnClickPendingIntent(R.id.w_root, openApp(ctx))
        return rv
    }

    /** ودجت الهيرو: ساعة كبيرة واسم اليوم بخط الرقعة فوقها، ثم التاريخ، ثم المواقيت الستة
     *  والصلاة الجاية على بطاقة بنفسجية. من غير خلفية خالص: الحبر والظل بس. */
    fun buildHero(ctx: Context): RemoteViews {
        val d = WidgetData.read(ctx)
        val l = Look(d)
        // الخط من إعدادات الودجت في التطبيق: الواجهة، رقعة، أميري.
        val layout = when (l.font) {
            "ruqaa" -> R.layout.widget_hero_rakkas
            "amiri" -> R.layout.widget_hero_amiri
            else -> R.layout.widget_hero
        }
        val rv = RemoteViews(ctx.packageName, layout)
        val nextKey = WidgetData.nextNow(d)?.first ?: d?.optString("next", "") ?: ""
        // الحبر بيتظبط لوحده على ورق الحائط: بنقرا متوسط لون الخلفية ونختار أبيض ولا غامق،
        // والظل الثابت في الليّاوت بيكمّل الشغل. مفيش أي بانل ورا الكلام.
        val (autoInk, autoSub) = heroInk(ctx)
        val ink = if (l.auto) autoInk else parseColor(l.textHex, autoInk)
        val subInk = if (l.auto) autoSub else ink
        val accent = if (l.auto) Color.parseColor("#4F2CD8") else parseColor(l.accentHex, Color.parseColor("#4F2CD8"))
        rv.setTextColor(R.id.w_hero_clock, ink)
        rv.setTextColor(R.id.w_hero_date, ink)
        val dayName = if (l.showDay) d?.optString("weekday", "") ?: "" else ""
        val greg = if (l.showGreg) d?.optString("greg", "") ?: "" else ""
        val hijri = if (l.showHijri) hijriLine(d) else ""
        val head = listOf(dayName, greg).filter { it.isNotEmpty() }.joinToString(" ")
        val date = when {
            head.isEmpty() -> hijri
            hijri.isEmpty() -> head
            else -> "$head · $hijri"
        }
        rv.setTextViewText(R.id.w_hero_date, date)
        if (date.isEmpty()) rv.setViewVisibility(R.id.w_hero_date, View.GONE)

        val keys = arrayOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")
        val cells = intArrayOf(
            R.id.w_hero_c0, R.id.w_hero_c1, R.id.w_hero_c2,
            R.id.w_hero_c3, R.id.w_hero_c4, R.id.w_hero_c5
        )
        val names = intArrayOf(
            R.id.w_hero_n0, R.id.w_hero_n1, R.id.w_hero_n2,
            R.id.w_hero_n3, R.id.w_hero_n4, R.id.w_hero_n5
        )
        val times = intArrayOf(
            R.id.w_hero_t0, R.id.w_hero_t1, R.id.w_hero_t2,
            R.id.w_hero_t3, R.id.w_hero_t4, R.id.w_hero_t5
        )
        val day = d?.optJSONObject("times")
        for (i in keys.indices) {
            val k = keys[i]
            rv.setTextViewText(names[i], WidgetData.label(k))
            rv.setTextViewText(times[i], day?.optString(k, "") ?: "")
            if (!l.rowVisible(k)) {
                rv.setViewVisibility(cells[i], View.GONE)
                continue
            }
            if (k == nextKey && l.highlight) {
                // بطاقة الصلاة الجاية، بلون الأكسنت اللي في الإعدادات.
                rv.setInt(cells[i], "setBackgroundResource", R.drawable.widget_hero_pill)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    rv.setColorStateList(
                        cells[i],
                        "setBackgroundTintList",
                        android.content.res.ColorStateList.valueOf(accent)
                    )
                }
                rv.setTextColor(names[i], Color.parseColor("#E9E2FF"))
                rv.setTextColor(times[i], Color.WHITE)
            } else {
                rv.setInt(cells[i], "setBackgroundColor", Color.TRANSPARENT)
                rv.setTextColor(names[i], subInk)
                rv.setTextColor(times[i], ink)
            }
        }
        rv.setOnClickPendingIntent(R.id.w_root, openApp(ctx))
        return rv
    }

    /** The tiles style: the same data as [buildNow], drawn as joined tiles with a player rail. */
    fun buildNowTiles(ctx: Context): RemoteViews {
        val d = WidgetData.read(ctx)
        val l = Look(d)
        val rv = RemoteViews(ctx.packageName, R.layout.widget_now_tiles)
        val accent = parseColor(l.accentHex, Color.parseColor("#D9B36A"))
        val text = Color.parseColor("#F6F1E7")
        val muted = Color.parseColor("#8FA098")
        val nextKey = d?.optString("next", "") ?: ""
        val mins = d?.optInt("nextIn", 0) ?: 0
        rv.setTextViewText(R.id.w_t_label, WidgetData.label(nextKey))
        rv.setTextColor(R.id.w_t_label, accent)
        countDown(
            rv,
            R.id.w_t_count,
            WidgetData.nextNow(d)?.second ?: (d?.optLong("nextAt", 0L) ?: 0L),
            WidgetData.clockLatin(mins)
        )
        rv.setTextColor(R.id.w_t_count, text)
        rv.setTextViewText(R.id.w_t_city, d?.optString("city", "").orEmpty())
        arc(rv, R.id.w_t_ring, d)

        val q = d?.optJSONObject("quran")
        val names = listOf(
            q?.optString("reciter", "").orEmpty(),
            q?.optString("title", "").orEmpty()
        ).filter { it.isNotEmpty() }.joinToString(" · ")
        rv.setTextViewText(
            R.id.w_t_names,
            if (names.isEmpty()) "اختار سورة من التطبيق" else names
        )
        val dates = listOf(
            hijriLine(d),
            d?.optString("greg", "").orEmpty()
        ).filter { it.isNotEmpty() }.joinToString(" · ")
        rv.setTextViewText(R.id.w_t_dates, dates)

        val playing = q?.optBoolean("playing", false) ?: false
        rv.setImageViewResource(
            R.id.w_t_toggle,
            if (playing) R.drawable.ic_w_pause else R.drawable.ic_w_play
        )
        rv.setOnClickPendingIntent(R.id.w_t_toggle, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, 31))
        rv.setOnClickPendingIntent(R.id.w_t_surah_next, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_NEXT, 32))
        rv.setOnClickPendingIntent(R.id.w_t_surah_prev, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_PREVIOUS, 33))
        rv.setOnClickPendingIntent(R.id.w_t_reciter_next, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_FAST_FORWARD, 34))
        rv.setOnClickPendingIntent(R.id.w_t_reciter_prev, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_REWIND, 35))

        val times = d?.optJSONObject("times")
        val keys = listOf("fajr", "dhuhr", "asr", "maghrib", "isha")
        val labelIds = intArrayOf(R.id.w_t_l1, R.id.w_t_l2, R.id.w_t_l3, R.id.w_t_l4, R.id.w_t_l5)
        val valueIds = intArrayOf(R.id.w_t_v1, R.id.w_t_v2, R.id.w_t_v3, R.id.w_t_v4, R.id.w_t_v5)
        val dotIds = intArrayOf(R.id.w_t_d1, R.id.w_t_d2, R.id.w_t_d3, R.id.w_t_d4, R.id.w_t_d5)
        val bellIds = intArrayOf(R.id.w_t_b1, R.id.w_t_b2, R.id.w_t_b3, R.id.w_t_b4, R.id.w_t_b5)
        keys.forEachIndexed { i, key ->
            val isNext = key == nextKey
            rv.setTextViewText(labelIds[i], WidgetData.label(key))
            rv.setTextColor(labelIds[i], if (isNext) accent else muted)
            rv.setTextViewText(valueIds[i], times?.optString(key)?.takeIf { it.isNotEmpty() } ?: "--:--")
            rv.setTextColor(valueIds[i], if (isNext) accent else text)
            rv.setInt(
                dotIds[i],
                "setBackgroundResource",
                if (isNext) R.drawable.w_t_dot_on else R.drawable.w_t_dot
            )
            if (isNext) {
                rv.setImageViewBitmap(bellIds[i], iconBitmap(ctx, "bell", accent, 12))
                rv.setViewVisibility(bellIds[i], View.VISIBLE)
            } else {
                rv.setViewVisibility(bellIds[i], View.GONE)
            }
        }
        rv.setOnClickPendingIntent(R.id.w_root, openApp(ctx))
        WidgetTick.armQuarter(ctx)
        return rv
    }

    fun buildQuran(ctx: Context): RemoteViews {
        val rv = RemoteViews(ctx.packageName, R.layout.widget_quran)
        val d = WidgetData.read(ctx)
        val l = Look(d)
        val q = d?.optJSONObject("quran")
        val (bmp, photoDrawn) = cardBitmap(ctx, l, l.bgHex, l.radius, 480, 256)
        rv.setImageViewBitmap(R.id.w_bg, bmp)
        val text = textColor(l, photoDrawn)
        val accent = parseColor(l.accentHex, Color.parseColor("#D9B36A"))
        val title = q?.optString("title")?.takeIf { it.isNotEmpty() } ?: "تلاوة القرآن"
        val reciter = q?.optString("reciter")?.takeIf { it.isNotEmpty() } ?: "اختار سورة من التطبيق"
        rv.setImageViewBitmap(R.id.w_q_art, artBitmap(title, accent))
        rv.setTextViewText(R.id.w_q_title, title)
        rv.setTextViewText(R.id.w_q_reciter, reciter)
        rv.setProgressBar(R.id.w_q_progress, 100, q?.optInt("progress", 0) ?: 0, false)
        rv.setTextViewText(R.id.w_q_pos, q?.optString("elapsed") ?: "0:00")
        rv.setTextViewText(R.id.w_q_total, q?.optString("total") ?: "0:00")
        val playing = q?.optBoolean("playing", false) ?: false
        rv.setImageViewResource(
            R.id.w_q_toggle,
            if (playing) R.drawable.ic_w_pause else R.drawable.ic_w_play
        )
        rv.setTextColor(R.id.w_q_title, text)
        rv.setTextColor(R.id.w_q_reciter, accent)
        rv.setTextColor(R.id.w_q_pos, parseColor(l.textHex, TEXT_FALLBACK))
        rv.setTextColor(R.id.w_q_total, parseColor(l.textHex, TEXT_FALLBACK))
        rv.setOnClickPendingIntent(R.id.w_q_toggle, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, 11))
        rv.setOnClickPendingIntent(R.id.w_q_prev, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_PREVIOUS, 12))
        // A drag inside a RemoteViews progress bar is impossible, so the two steps are buttons.
        rv.setOnClickPendingIntent(R.id.w_q_back, seekIntent(ctx, -30_000L, 14))
        rv.setOnClickPendingIntent(R.id.w_q_fwd, seekIntent(ctx, 30_000L, 15))
        rv.setOnClickPendingIntent(R.id.w_q_next, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_NEXT, 13))
        rv.setOnClickPendingIntent(R.id.w_root, openApp(ctx))
        return rv
    }

    fun refreshAll(ctx: Context) {
        // Every refresh carries a fresh payload: re-arm the adhan alarms from it.
        try {
            AdhanAlarm.arm(ctx)
        } catch (_: Throwable) {
        }
        val mgr = AppWidgetManager.getInstance(ctx)
        val p = mgr.getAppWidgetIds(ComponentName(ctx, PrayerWidgetProvider::class.java))
        if (p.isNotEmpty()) mgr.updateAppWidget(p, buildPrayer(ctx))
        val a = mgr.getAppWidgetIds(ComponentName(ctx, AllWidgetProvider::class.java))
        if (a.isNotEmpty()) mgr.updateAppWidget(a, buildAll(ctx))
        val q = mgr.getAppWidgetIds(ComponentName(ctx, QuranWidgetProvider::class.java))
        if (q.isNotEmpty()) mgr.updateAppWidget(q, buildQuran(ctx))
        val n = mgr.getAppWidgetIds(ComponentName(ctx, NowWidgetProvider::class.java))
        if (n.isNotEmpty()) mgr.updateAppWidget(n, buildNow(ctx))
        val hero = mgr.getAppWidgetIds(ComponentName(ctx, HeroWidgetProvider::class.java))
        if (hero.isNotEmpty()) mgr.updateAppWidget(hero, buildHero(ctx))
        val t = mgr.getAppWidgetIds(ComponentName(ctx, NowTilesWidgetProvider::class.java))
        if (t.isNotEmpty()) mgr.updateAppWidget(t, buildNowTiles(ctx))
        // The standing notification is part of the same state: keep it in step.
        try {
            PrayerNotif.updateStatus(ctx)
        } catch (_: Throwable) {
        }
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


class HeroWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        mgr.updateAppWidget(ids, Widgets.buildHero(context))
    }
}

class NowWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        mgr.updateAppWidget(ids, Widgets.buildNow(context))
    }
}

class NowTilesWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        mgr.updateAppWidget(ids, Widgets.buildNowTiles(context))
    }
}


/// Keeps the widget alive on its own: one alarm at the next prayer, then it rebuilds itself
/// from the day's instants the app left behind. No app process, no polling.
object WidgetTick {
    private const val REQ = 7101
    private const val REQ_QUARTER = 7102

    /** The arc only moves when the widget is redrawn, so a cheap quarter-hour refresh keeps it
     *  honest between prayers. Inexact and not a wakeup: it costs nothing on battery. */
    fun armQuarter(ctx: Context) {
        val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
        val pi = PendingIntent.getBroadcast(
            ctx,
            REQ_QUARTER,
            Intent(ctx, WidgetTickReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            mgr.setInexactRepeating(
                android.app.AlarmManager.RTC,
                System.currentTimeMillis() + 900_000L,
                android.app.AlarmManager.INTERVAL_FIFTEEN_MINUTES,
                pi
            )
        } catch (_: Throwable) {
        }
    }

    fun arm(ctx: Context, at: Long) {
        val whenAt = at + 1_500
        if (whenAt <= System.currentTimeMillis()) return
        val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
        val pi = PendingIntent.getBroadcast(
            ctx,
            REQ,
            Intent(ctx, WidgetTickReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            mgr.setExactAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, whenAt, pi)
        } catch (_: SecurityException) {
            mgr.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, whenAt, pi)
        }
    }
}

class WidgetTickReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent?) {
        try {
            Widgets.refreshAll(ctx)
        } catch (_: Throwable) {
        }
        // A reboot or an app update wipes pending alarms: re-arm from the stored day.
        try {
            WidgetData.read(ctx)?.let { d -> WidgetData.nextNow(d)?.let { WidgetTick.arm(ctx, it.second) } }
        } catch (_: Throwable) {
        }
    }
}
