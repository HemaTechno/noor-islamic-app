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
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.Rect
import android.graphics.RadialGradient
import android.graphics.Shader
import android.graphics.RectF
import android.os.Build
import android.view.KeyEvent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar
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

    fun ar(s: String): String {
        val d = "٠١٢٣٤٥٦٧٨٩"
        return s.map { c -> if (c.isDigit()) d[c - '0'] else c }.joinToString("")
    }

    /** The countdown as the cards print it: "٠٥:٢٧" in Arabic digits, hours only when there
     *  are hours, and "دلوقتي" once it is under a minute. */
    fun clockHm(leftMs: Long): String {
        val mins = (leftMs / 60000L).toInt()
        if (mins <= 0) return "دلوقتي"
        val h = mins / 60
        val m = mins % 60
        return if (h > 0) ar("$h:${m.toString().padStart(2, '0')}")
        else ar("$m دقيقة")
    }

    /** The instant a prayer's adhan falls on, from the day tables the app left behind. */
    fun adhanAt(d: JSONObject?, key: String): Long {
        if (key.isEmpty()) return 0L
        for (name in arrayOf("timesMs", "timesTomorrow")) {
            val t = d?.optJSONObject(name) ?: continue
            val ms = t.optJSONObject(key)?.optLong("ms", 0L) ?: 0L
            if (ms > 0L) return ms
        }
        return 0L
    }

    /** The next iqama the card may count to: the first one still ahead whose own adhan has
     *  already gone. At midnight the iqama plan's first entry is fajr's 5:30, and counting to
     *  it before the 5:11 adhan is what made the card say «باقي على إقامة الفجر» at 12:02. */
    fun iqamaNext(d: JSONObject?, now: Long): Triple<String, Long, Boolean>? {
        val plan = d?.optJSONArray("iqamaPlan") ?: return null
        for (i in 0 until plan.length()) {
            val o = plan.optJSONObject(i) ?: continue
            val at = o.optLong("at", 0L)
            if (at <= now) continue
            val key = o.optString("key", "")
            val adhan = adhanAt(d, key)
            if (adhan <= 0L || adhan > now) return null
            return Triple(key, at, true)
        }
        return null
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

/** The card's own sky. The gradient and the disc follow the clock: rose at dawn, the app's
 *  green at noon, amber at sunset, deep navy at night, with the sun riding an arc and the moon
 *  out after dark. Redrawn on every refresh, so it moves through the day on its own. */
private fun skyBitmap(ctx: Context, l: Look, radiusDp: Int, w: Int = 600, h: Int = 320, d: JSONObject? = null): Bitmap {
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    val density = ctx.resources.displayMetrics.density
    val radius = radiusDp.toFloat() * density / 2f
    val path = Path()
    path.addRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), radius, radius, Path.Direction.CW)
    c.clipPath(path)

    val cal = Calendar.getInstance()
    val mins = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
    // The in-app banner's own greens, drifting with the hour instead of jumping: warm at dawn,
    // the banner's deep green at noon, amber at sunset, blue-green at night. Same family all
    // day, so the card never stops looking like the banner.
    val stops = listOf(
        Triple(0, 0xFF0E2430.toInt(), 0xFF081216.toInt()),
        Triple(270, 0xFF142430.toInt(), 0xFF0C1717.toInt()),
        Triple(300, 0xFF35281F.toInt(), 0xFF1A261C.toInt()),
        Triple(420, 0xFF2C4030.toInt(), 0xFF10251A.toInt()),
        Triple(780, 0xFF1B5A49.toInt(), 0xFF0C241C.toInt()),
        Triple(1020, 0xFF3E2A1E.toInt(), 0xFF201E16.toInt()),
        Triple(1140, 0xFF1A2620.toInt(), 0xFF0E1C16.toInt()),
        Triple(1260, 0xFF102A28.toInt(), 0xFF0A1815.toInt()),
        Triple(1440, 0xFF0E2430.toInt(), 0xFF081216.toInt())
    )
    var top = stops.first().second
    var bottom = stops.first().third
    for (i in 0 until stops.size - 1) {
        val a = stops[i]
        val b = stops[i + 1]
        if (mins >= a.first && mins <= b.first) {
            val f = if (b.first == a.first) 0f else (mins - a.first).toFloat() / (b.first - a.first)
            top = blend(a.second, b.second, f)
            bottom = blend(a.third, b.third, f)
            break
        }
    }
    val alpha = l.alpha.coerceIn(0, 255)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    // Top-right to bottom-left, the way the banner's card is lit.
    paint.shader = LinearGradient(
        w * 0.92f, 0f, w * 0.08f, h.toFloat(),
        withAlpha(top, alpha), withAlpha(bottom, alpha), Shader.TileMode.CLAMP
    )
    c.drawRect(0f, 0f, w.toFloat(), h.toFloat(), paint)
    // A corner light in the hour's own colour, so the card has depth instead of a flat wash.
    val light = Paint(Paint.ANTI_ALIAS_FLAG)
    light.shader = RadialGradient(
        w * 0.92f, -h * 0.10f, h * 1.05f,
        intArrayOf(withAlpha(top, (alpha * 0.55f).toInt()), withAlpha(top, 0)),
        floatArrayOf(0f, 1f),
        Shader.TileMode.CLAMP
    )
    c.drawRect(0f, 0f, w.toFloat(), h.toFloat(), light)

    // The faint concentric rings in two corners, the banner's quiet texture.
    val ring = Paint(Paint.ANTI_ALIAS_FLAG)
    ring.style = Paint.Style.STROKE
    ring.strokeWidth = h * 0.006f
    ring.color = withAlpha(0xFFD9B36A.toInt(), (alpha * 0.085f).toInt())
    for (i in 1..3) {
        c.drawCircle(w + h * 0.05f, -h * 0.05f, h * 0.12f * i, ring)
        c.drawCircle(-h * 0.05f, h + h * 0.05f, h * 0.10f * i, ring)
    }

    // The sun rides from the real sunrise to the real sunset; before sunrise and after sunset a
    // crescent takes its place, in the banner's gold. The app leaves both instants behind, so the
    // card is right in December when sunrise is late and in June when it is early.
    val sunrise = d?.optLong("sunriseAt", 0L) ?: 0L
    val sunset = d?.optLong("maghribAt", 0L) ?: 0L
    val nowMs = System.currentTimeMillis()
    val daylight = if (sunrise > 0L && sunset > sunrise) nowMs in sunrise until sunset
    else mins in 300..1140
    val f = if (sunrise > 0L && sunset > sunrise)
        ((nowMs - sunrise).toFloat() / (sunset - sunrise).toFloat()).coerceIn(0f, 1f)
    else if (daylight) (mins - 300) / 840f
    else (((mins + 1440 - 1200) % 1440) / 600f).coerceIn(0f, 1f)
    val cx = if (daylight) w * (0.78f + 0.10f * f) else w * (0.84f + 0.04f * f)
    val cy = if (daylight) h * (0.46f - 0.16f * sin(Math.PI * f).toFloat())
    else h * (0.30f + 0.03f * sin(Math.PI * f).toFloat())
    val disc = if (daylight) 0xFFF7DFA6.toInt() else 0xFFE8C97A.toInt()
    val glow = Paint(Paint.ANTI_ALIAS_FLAG)
    glow.shader = RadialGradient(
        cx, cy, h * 0.28f,
        intArrayOf(withAlpha(disc, (alpha * 0.18f).toInt()), withAlpha(disc, 0)),
        floatArrayOf(0f, 1f),
        Shader.TileMode.CLAMP
    )
    c.drawCircle(cx, cy, h * 0.32f, glow)
    val core = Paint(Paint.ANTI_ALIAS_FLAG)
    core.color = withAlpha(disc, (alpha * 0.80f).toInt())
    if (daylight) {
        // A lit disc with a soft edge and a halo ring, so it reads as a sun and not a dot.
        val r = h * 0.050f
        val sunPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        sunPaint.shader = RadialGradient(
            cx, cy, r,
            intArrayOf(
                withAlpha(0xFFFFF8E4.toInt(), alpha),
                withAlpha(0xFFF7DFA6.toInt(), (alpha * 0.55f).toInt())
            ),
            floatArrayOf(0.30f, 1f),
            Shader.TileMode.CLAMP
        )
        c.drawCircle(cx, cy, r, sunPaint)
        val halo = Paint(Paint.ANTI_ALIAS_FLAG)
        halo.style = Paint.Style.STROKE
        halo.strokeWidth = h * 0.007f
        halo.color = withAlpha(0xFFF7DFA6.toInt(), (alpha * 0.20f).toInt())
        c.drawCircle(cx, cy, r * 1.62f, halo)
    } else {
        // A crescent: the lit disk with a second disk bitten out of it, like the banner's moon.
        val r = h * 0.062f
        val outer = Path().apply { addCircle(cx, cy, r, Path.Direction.CW) }
        val bite = Path().apply { addCircle(cx + r * 0.62f, cy - r * 0.16f, r * 0.94f, Path.Direction.CW) }
        val cres = Path()
        cres.op(outer, bite, Path.Op.DIFFERENCE)
        c.drawPath(cres, core)
    }

    // A light floor under the text, so the numbers stay readable over the brightest hour.
    val floor = Paint(Paint.ANTI_ALIAS_FLAG)
    floor.color = Color.argb((44 * alpha / 255), 0, 0, 0)
    c.drawRect(0f, 0f, w.toFloat(), h.toFloat(), floor)
    return bmp
}

/// «٥:١٠ ص» — the same shape the app prints, for the instants the widget works out itself.
internal fun clockLabel(ms: Long): String {
    val c = java.util.Calendar.getInstance()
    c.timeInMillis = ms
    var h = c.get(java.util.Calendar.HOUR_OF_DAY)
    val m = c.get(java.util.Calendar.MINUTE)
    val pm = h >= 12
    if (h > 12) h -= 12
    if (h == 0) h = 12
    return WidgetData.ar("$h:" + m.toString().padStart(2, '0')) + if (pm) " م" else " ص"
}

private fun withAlpha(color: Int, alpha: Int): Int =
    Color.argb(alpha.coerceIn(0, 255), Color.red(color), Color.green(color), Color.blue(color))

private fun blend(a: Int, b: Int, f: Float): Int {
    val t = f.coerceIn(0f, 1f)
    return Color.rgb(
        (Color.red(a) + (Color.red(b) - Color.red(a)) * t).toInt(),
        (Color.green(a) + (Color.green(b) - Color.green(a)) * t).toInt(),
        (Color.blue(a) + (Color.blue(b) - Color.blue(a)) * t).toInt()
    )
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
/// The countdown, written by us in the app's own Arabic-Indic digits.
///
/// It used to be a system Chronometer so the launcher ticked it every second with the app shut,
/// and that is exactly what brought the English numerals back: Chronometer builds its digits
/// itself and prints 0-9 whatever the language is. The countdown is now a text we write, in
/// Arabic digits, and a one-shot alarm on the next minute boundary redraws it. The price is a
/// countdown in hours and minutes instead of seconds, and a refresh a minute while a card is on
/// screen; the gain is the numerals he asked for.
/**
 * شبكة أمان: لو بناء الودجت وقع لأي سبب (صورة، بيانات ناقصة، أي حاجة)، الودجت مايفضلش
 * شايل نص التخطيط الافتراضي. بنرسم نفس التخطيط ونكتب العدّاد لوحده.
 */
/** آخر مرة وقع فيها بناء ودجت: بنحفظها عشان تبان في شاشة التشخيص بدل ما تفضل مستخبية. */
/** خلفية بسيطة غامقة بحواف مدوّرة: بتتحط لو رسم الخلفية الأساسية وقع، عشان النص
 *  الأبيض مايفضلش قاعد على صورة الشاشة نفسها. */
internal fun fallbackCard(ctx: Context): Bitmap {
    val w = 480
    val h = 256
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    val radius = 26f * ctx.resources.displayMetrics.density / 2f
    val path = Path()
    path.addRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), radius, radius, Path.Direction.CW)
    c.clipPath(path)
    c.drawColor(Color.parseColor("#F21A231E"))
    return bmp
}

internal fun noteWidgetFailure(ctx: Context, where: String, e: Throwable) {
    try {
        val msg = "$where: ${e.javaClass.simpleName}: ${e.message.orEmpty().take(180)}"
        ctx.getSharedPreferences("baseera_widget", Context.MODE_PRIVATE).edit()
            .putString("last_error", msg)
            .putLong("last_error_at", System.currentTimeMillis())
            .apply()
    } catch (_: Throwable) {
    }
}

internal fun safeCard(ctx: Context, layout: Int, countId: Int): RemoteViews {
    val rv = RemoteViews(ctx.packageName, layout)
    // حتى الكارت الاحتياطي له خلفية: النص الأبيض على صورة الشاشة مش مقروء.
    try {
        rv.setImageViewBitmap(R.id.w_bg, fallbackCard(ctx))
    } catch (_: Throwable) {
    }
    try {
        val d = WidgetData.read(ctx)
        val fresh = WidgetData.nextNow(d)
        val at = fresh?.second ?: (d?.optLong("nextAt", 0L) ?: 0L)
        val fallback = fresh?.third?.takeIf { it.isNotEmpty() }
            ?: d?.optString("nextTime", "").orEmpty()
        if (at > 0L) {
            countDown(ctx, rv, countId, at, fallback)
        } else {
            rv.setTextViewText(countId, fallback.ifEmpty { "—" })
        }
    } catch (_: Throwable) {
    }
    return rv
}

private fun countDown(ctx: Context, rv: RemoteViews, id: Int, atMs: Long, fallback: String) {
    if (atMs > 0L) {
        val left = (atMs - System.currentTimeMillis()).coerceAtLeast(0L)
        rv.setTextViewText(id, WidgetData.clockHm(left))
        WidgetTick.armMinute(ctx)
    } else {
        // بلا وقت معروف مفيش «00:00»: بنكتب اللي في البيانات أو شرطة، مش صفر إنجليزي.
        rv.setTextViewText(id, if (fallback.isEmpty()) "—" else fallback)
    }
}

/// The player widget's banner square: the surah's name on the app's green, drawn once per name
/// and kept, because the widget refreshes every couple of seconds while a surah plays.
private val artCache = HashMap<String, Bitmap>()

/// The reciter's photo, decoded out of the app's own assets and cut into a circle. Kept per
/// path and size, because the widget rebuilds itself every minute while a surah plays.
private val faceCache = HashMap<String, Bitmap?>()

private fun reciterFace(ctx: Context, asset: String?, sizePx: Int): Bitmap? {
    if (asset.isNullOrEmpty() || sizePx <= 0) return null
    val key = "$asset|$sizePx"
    if (faceCache.containsKey(key)) return faceCache[key]
    val out = try {
        ctx.assets.open("flutter_assets/$asset").use { ins ->
            val src = android.graphics.BitmapFactory.decodeStream(ins)
            if (src == null) null else {
                val side = minOf(src.width, src.height).toFloat()
                val sx = ((src.width - side) / 2f).toInt()
                val sy = ((src.height - side) / 2f).toInt()
                val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
                val c = Canvas(bmp)
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { isFilterBitmap = true }
                val rect = RectF(0f, 0f, sizePx.toFloat(), sizePx.toFloat())
                c.clipPath(Path().apply {
                    addRoundRect(rect, sizePx / 2f, sizePx / 2f, Path.Direction.CW)
                })
                c.drawBitmap(
                    src,
                    Rect(sx, sy, sx + side.toInt(), sy + side.toInt()),
                    rect,
                    paint
                )
                bmp
            }
        }
    } catch (_: Throwable) {
        null
    }
    faceCache[key] = out
    return out
}

/// The player's banner: the same shape the app's playing card wears, drawn here so a widget can
/// show it with the app closed — the surah's name, the reciter under it, and his photo.
private fun playerBanner(
    ctx: Context,
    title: String,
    reciter: String,
    asset: String?,
    widthPx: Int,
    heightPx: Int,
    textColor: Int,
    accent: Int
): Bitmap {
    val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    val r = heightPx / 2.4f
    val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = android.graphics.LinearGradient(
            0f, 0f, 0f, heightPx.toFloat(),
            intArrayOf(0xFF10403A.toInt(), 0xFF0A2523.toInt()),
            null,
            android.graphics.Shader.TileMode.CLAMP
        )
    }
    c.drawRoundRect(RectF(0f, 0f, widthPx.toFloat(), heightPx.toFloat()), r, r, bg)
    val edge = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = 1.5f
        color = (accent and 0x00FFFFFF) or 0x55000000
    }
    c.drawRoundRect(
        RectF(0.75f, 0.75f, widthPx - 0.75f, heightPx - 0.75f), r, r, edge
    )
    val faceSize = (heightPx * 0.72f).toInt()
    val pad = (heightPx - faceSize) / 2f
    val face = reciterFace(ctx, asset, faceSize)
    val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = 2f
        color = (accent and 0x00FFFFFF) or 0x99000000.toInt()
    }
    val faceRect = RectF(
        widthPx - pad - faceSize,
        pad,
        widthPx - pad,
        pad + faceSize
    )
    if (face != null) {
        c.drawBitmap(face, null, faceRect, Paint(Paint.ANTI_ALIAS_FLAG).apply { isFilterBitmap = true })
    } else {
        c.drawCircle(faceRect.centerX(), faceRect.centerY(), faceSize / 2f, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0xFF14312D.toInt() })
    }
    c.drawCircle(faceRect.centerX(), faceRect.centerY(), faceSize / 2f, ring)
    val textRight = widthPx - pad - faceSize - (heightPx * 0.22f)
    val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = textColor
        textSize = heightPx * 0.34f
        typeface = android.graphics.Typeface.create("sans-serif-medium", android.graphics.Typeface.BOLD)
        textAlign = Paint.Align.RIGHT
        isSubpixelText = true
    }
    val subPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = accent
        textSize = heightPx * 0.22f
        textAlign = Paint.Align.RIGHT
        isSubpixelText = true
    }
    c.drawText(title, textRight, heightPx * 0.46f, titlePaint)
    if (reciter.isNotEmpty()) c.drawText(reciter, textRight, heightPx * 0.76f, subPaint)
    return bmp
}

private fun artBitmap(title: String, accent: Int, face: Bitmap? = null): Bitmap {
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
        // العدّاد نص بتاعنا مش ساعة النظام: العنصر بقى TextView، و`setChronometer` على
        // TextView مش بيكتب حاجة — وده اللي كان بيسيب مكان العدّاد فاضي أو 00:00.
        val nextAt = fresh?.second ?: (d?.optLong("nextAt", 0L) ?: 0L)
        if (nextAt > 0L) {
            countDown(ctx, rv, R.id.w_next_in, nextAt, nextTimeText)
        } else {
            rv.setTextViewText(R.id.w_next_in, nextTimeText.takeIf { it.isNotEmpty() } ?: "—")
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

    /** Which face the card is showing: 0 the countdown, 1 the Hijri date, 2 Ramadan, 3 the
     *  Qur'an player. Kept in the widget's own preferences so a tap turns it even when the app
     *  has not been opened. */
    fun page(ctx: Context): Int =
        ctx.getSharedPreferences("widget-page", Context.MODE_PRIVATE).getInt("page", 0) and 3

    fun nextPage(ctx: Context) {
        val p = (page(ctx) + 1) and 3
        ctx.getSharedPreferences("widget-page", Context.MODE_PRIVATE).edit().putInt("page", p).apply()
    }

    fun buildAll(ctx: Context): RemoteViews {
        val d = WidgetData.read(ctx)
        val l = Look(d)
        val rv = RemoteViews(ctx.packageName, R.layout.widget_all)
        val photo = l.photo
        val hasPhoto = photo != null && File(photo).exists()
        val (bmp, photoDrawn) = if (hasPhoto) cardBitmap(ctx, l, l.prayBgHex, l.prayRadius)
        else Pair(skyBitmap(ctx, l, l.prayRadius, d = d), false)
        rv.setImageViewBitmap(R.id.w_bg, bmp)
        val text = textColor(l, photoDrawn)
        val accent = parseColor(l.accentHex, Color.parseColor("#D9B36A"))
        val muted = 0xFF9FAFA8.toInt()

        dates(d, l, rv)
        weather(ctx, d, l, rv)

        // One countdown, always to the next thing that will really happen: the adhan, then the
        // iqama of that same prayer once its adhan has gone, then the next prayer's adhan. The
        // label and the line under the number say which of the three it is counting to, so the
        // card is never counting to something it does not name.
        val nowMs = System.currentTimeMillis()
        var nextKey = ""
        var nextAt = 0L
        var nextTime = "--:--"
        var forIqama = false

        // The nearest adhan still ahead, from the instants the app left behind, today's five
        // then tomorrow's. Not the payload's own «next»: after the last prayer of the day that
        // field is hours old, and the card used to sit on a frozen countdown.
        val fresh = WidgetData.nextNow(d)
        if (fresh != null) {
            nextKey = fresh.first
            nextAt = fresh.second
            nextTime = fresh.third.takeIf { it.isNotEmpty() } ?: clockLabel(fresh.second)
        }
        // The nearest iqama still ahead whose adhan has already gone. Before that adhan the
        // card counts to the adhan itself, not to an iqama that is still hours away.
        val iq = WidgetData.iqamaNext(d, nowMs)
        if (iq != null && (nextAt == 0L || iq.second < nextAt)) {
            nextKey = iq.first
            nextAt = iq.second
            nextTime = clockLabel(iq.second)
            forIqama = true
        }
        if (nextAt == 0L) {
            nextKey = d?.optString("next", "") ?: ""
            nextAt = d?.optLong("nextAt", 0L) ?: 0L
            nextTime = d?.optString("nextTime") ?: "--:--"
        }
        val mins = if (nextAt > 0L) ((nextAt - nowMs) / 60000L).toInt() else 0

        val shown = page(ctx)
        rv.setViewVisibility(R.id.w_page_now, if (shown == 0) View.VISIBLE else View.GONE)
        rv.setViewVisibility(R.id.w_page_hijri, if (shown == 1) View.VISIBLE else View.GONE)
        rv.setViewVisibility(R.id.w_page_ramadan, if (shown == 2) View.VISIBLE else View.GONE)
        rv.setViewVisibility(R.id.w_page_quran, if (shown == 3) View.VISIBLE else View.GONE)

        // ① the countdown
        val name = WidgetData.label(nextKey)
        rv.setTextViewText(
            R.id.w_now_label,
            when {
                name == "الصلاة القادمة" -> name
                forIqama -> "باقي على إقامة $name"
                else -> "باقي على $name"
            }
        )
        rv.setTextColor(R.id.w_now_label, muted)
        countDown(
            ctx,
            rv,
            R.id.w_now_count,
            nextAt,
            d?.optString("nextTime")?.takeIf { it.isNotEmpty() } ?: "—"
        )
        rv.setTextColor(R.id.w_now_count, text)
        rv.setTextViewText(
            R.id.w_now_adhan,
            if (forIqama) "الإقامة $nextTime" else "الأذان $nextTime"
        )
        rv.setTextColor(R.id.w_now_adhan, accent)

        // The day's five: name, icon and time, in the app's own order, the next one lit.
        val times = d?.optJSONObject("times")
        val todayMs = d?.optJSONObject("timesMs")
        val tomorrowMs = d?.optJSONObject("timesTomorrow")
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
        val names = mapOf(
            "fajr" to R.id.w_name_fajr,
            "dhuhr" to R.id.w_name_dhuhr,
            "asr" to R.id.w_name_asr,
            "maghrib" to R.id.w_name_maghrib,
            "isha" to R.id.w_name_isha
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
            val todayAt = todayMs?.optJSONObject(key)?.optLong("ms", 0L) ?: 0L
            // After isha the next fajr is tomorrow's: show tomorrow's time, not a stale one.
            val value = if (isNext && todayAt in 1L until System.currentTimeMillis())
                tomorrowMs?.optJSONObject(key)?.optString("label", "")
                    ?.takeIf { it.isNotEmpty() } ?: times?.optString(key, "--:--")
            else times?.optString(key, "--:--") ?: "--:--"
            rv.setTextViewText(valueId, value)
            rv.setTextColor(valueId, if (isNext) accent else text)
            names[key]?.let { rv.setTextColor(it, if (isNext) accent else muted) }
            val iconId = icons[key]
            if (iconId != null && l.iconsOn()) {
                rv.setViewVisibility(iconId, View.VISIBLE)
                rv.setImageViewBitmap(
                    iconId,
                    iconBitmap(ctx, kinds[key] ?: "sun", if (isNext) accent else muted, 11)
                )
            } else if (iconId != null) {
                rv.setViewVisibility(iconId, View.GONE)
            }
        }

        // ② the Hijri date, laid out like the banner card: label, day and month big, the year in
        // gold, a hairline, then the Gregorian line.
        val hijriLine = hijriLine(d).orEmpty()
        val words = hijriLine.split(" ").filter { it.isNotEmpty() }
        val hYear = if (words.size >= 3) words.takeLast(2).joinToString(" ") else ""
        val hDayMonth = when {
            words.size >= 3 -> words.dropLast(2).joinToString(" ")
            words.isNotEmpty() -> hijriLine
            else -> ""
        }
        rv.setTextViewText(R.id.w_hijri_big, hDayMonth)
        rv.setTextViewText(R.id.w_hijri_year, hYear)
        rv.setTextViewText(
            R.id.w_hijri_greg,
            listOfNotNull(
                d?.optString("greg")?.takeIf { it.isNotEmpty() },
                d?.optString("city")?.takeIf { it.isNotEmpty() }
            ).joinToString(" · ")
        )
        rv.setTextColor(R.id.w_hijri_big, text)
        rv.setTextColor(R.id.w_hijri_year, accent)
        rv.setTextColor(R.id.w_hijri_greg, text)

        // ③ the countdown to Ramadan
        val ramIn = d?.optInt("ramadanIn", -1) ?: -1
        if (ramIn >= 0) {
            rv.setTextViewText(R.id.w_ram_label, if (ramIn == 0) "رمضان كريم" else "باقي على رمضان")
            rv.setTextViewText(
                R.id.w_ram_days,
                if (ramIn == 0) "الشهر الكريم" else if (ramIn == 1) "يوم واحد" else "${WidgetData.ar("$ramIn")} يوم"
            )
            rv.setTextViewText(R.id.w_ram_date, d?.optString("ramadanDate") ?: "")
        } else {
            rv.setTextViewText(R.id.w_ram_label, "باقي على رمضان")
            rv.setTextViewText(R.id.w_ram_days, "--")
            rv.setTextViewText(R.id.w_ram_date, "")
        }
        rv.setTextColor(R.id.w_ram_label, muted)
        rv.setTextColor(R.id.w_ram_days, text)
        rv.setTextColor(R.id.w_ram_date, accent)
        // How much of the Hijri year has gone, worked out here from the year's own start, so it
        // keeps counting with the app shut.
        val yearStart = d?.optLong("hijriYearStartAt", 0L) ?: 0L
        val yearLen = (d?.optInt("hijriYearLen", 354) ?: 354).coerceAtLeast(1)
        val gone = if (yearStart > 0L)
            ((System.currentTimeMillis() - yearStart) / 86400000L).toInt().coerceIn(0, yearLen) else 0
        rv.setProgressBar(R.id.w_ram_bar, yearLen, gone, false)
        rv.setTextViewText(R.id.w_ram_elapsed, "مضى ${WidgetData.ar("$gone")} يوم")
        rv.setTextColor(R.id.w_ram_elapsed, muted)

        // ④ the Qur'an player
        val q = d?.optJSONObject("quran")
        val playing = q?.optBoolean("playing", false) ?: false
        val qTitle = q?.optString("title")?.takeIf { it.isNotEmpty() } ?: "تلاوة القرآن"
        val qReciter = q?.optString("reciter")?.takeIf { it.isNotEmpty() } ?: ""
        // The banner carries the name and the reciter, with his photo in it: the same header the
        // app's playing card wears, so the widget is not a bare line of text.
        rv.setImageViewBitmap(
            R.id.w_q_banner,
            playerBanner(
                ctx,
                qTitle,
                qReciter,
                q?.optString("photo"),
                (220 * ctx.resources.displayMetrics.density).toInt(),
                (48 * ctx.resources.displayMetrics.density).toInt(),
                text,
                accent
            )
        )
        rv.setViewVisibility(R.id.w_q_surah, View.GONE)
        rv.setViewVisibility(R.id.w_q_reciter, View.GONE)
        // The bar and its two times: the card says where the recitation is, not only what plays.
        val qProg = (q?.optInt("progress", 0) ?: 0).coerceIn(0, 100)
        rv.setProgressBar(R.id.w_q_bar, 100, qProg, false)
        rv.setTextViewText(R.id.w_q_pos, q?.optString("elapsed", "٠:٠٠") ?: "٠:٠٠")
        rv.setTextViewText(R.id.w_q_total, q?.optString("total", "٠:٠٠") ?: "٠:٠٠")
        rv.setTextColor(R.id.w_q_pos, accent)
        rv.setTextColor(R.id.w_q_total, muted)
        rv.setImageViewResource(R.id.w_q_toggle, if (playing) R.drawable.ic_w_pause else R.drawable.ic_w_play)
        rv.setOnClickPendingIntent(R.id.w_q_toggle, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, 21))
        rv.setOnClickPendingIntent(R.id.w_q_next, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_NEXT, 22))
        rv.setOnClickPendingIntent(R.id.w_q_prev, mediaButton(ctx, KeyEvent.KEYCODE_MEDIA_PREVIOUS, 23))

        // A tap on the card turns to the next face.
        rv.setOnClickPendingIntent(R.id.w_root, nextPageIntent(ctx))

        if (nextAt > 0L) WidgetTick.arm(ctx, nextAt)
        WidgetTick.armQuarter(ctx)
        return rv
    }

    /** A tap anywhere on the card that is not a button: turn to the next face and redraw. */
    fun nextPageIntent(ctx: Context): PendingIntent {
        val i = Intent(ctx, PageReceiver::class.java)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        return PendingIntent.getBroadcast(ctx, 71, i, flags)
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
            ctx,
            rv,
            R.id.w_now_count,
            freshNow?.second ?: (d?.optLong("nextAt", 0L) ?: 0L),
            d?.optString("nextTime")?.takeIf { it.isNotEmpty() } ?: "—"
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
            ctx,
            rv,
            R.id.w_t_count,
            WidgetData.nextNow(d)?.second ?: (d?.optLong("nextAt", 0L) ?: 0L),
            d?.optString("nextTime")?.takeIf { it.isNotEmpty() } ?: "—"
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
        val face = reciterFace(ctx, q?.optString("photo"), 96)
        rv.setImageViewBitmap(R.id.w_q_art, artBitmap(title, accent, face))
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

    fun refreshAll(ctx: Context, rearmAdhan: Boolean = true) {
        // The adhan alarms are re-armed from the same payload — except on the once-a-minute
        // tick, which is only there to move the countdown.
        if (rearmAdhan) try {
            AdhanAlarm.arm(ctx)
        } catch (_: Throwable) {
        }
        val mgr = AppWidgetManager.getInstance(ctx)
        // كل ودجت في try لوحده: لو واحد فيهم وقع، الباقي لازم يتحدّث برضه.
        fun put(cls: Class<*>, layout: Int, countId: Int, build: () -> RemoteViews) {
            try {
                val ids = mgr.getAppWidgetIds(ComponentName(ctx, cls))
                if (ids.isEmpty()) return
                val rv = try {
                    build()
                } catch (e: Throwable) {
                    // الودجت مايفضلش على نص التخطيط الافتراضي لو البناء وقع.
                    noteWidgetFailure(ctx, cls.simpleName.orEmpty(), e)
                    safeCard(ctx, layout, countId)
                }
                mgr.updateAppWidget(ids, rv)
            } catch (_: Throwable) {
            }
        }
        put(PrayerWidgetProvider::class.java, R.layout.widget_prayer, R.id.w_next_in) { buildPrayer(ctx) }
        put(AllWidgetProvider::class.java, R.layout.widget_all, R.id.w_now_count) { buildAll(ctx) }
        put(QuranWidgetProvider::class.java, R.layout.widget_quran, R.id.w_q_title) { buildQuran(ctx) }
        put(NowWidgetProvider::class.java, R.layout.widget_now, R.id.w_now_count) { buildNow(ctx) }
        put(HeroWidgetProvider::class.java, R.layout.widget_hero, R.id.w_hero_clock) { buildHero(ctx) }
        put(NowTilesWidgetProvider::class.java, R.layout.widget_now_tiles, R.id.w_now_count) { buildNowTiles(ctx) }
        // The standing notification is part of the same state: keep it in step.
        try {
            PrayerNotif.updateStatus(ctx)
        } catch (_: Throwable) {
        }
    }
}

/** Turns the card to its next face. A plain receiver, so it runs with the app closed. */
class PageReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent?) {
        try {
            Widgets.nextPage(ctx)
            Widgets.refreshAll(ctx)
        } catch (_: Throwable) {
        }
    }
}

class PrayerWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        // نفس شبكة الأمان: لو البناء وقع، الرقم بيظهر برضه بدل نص التخطيط الافتراضي.
        val rv = try {
            Widgets.buildPrayer(context)
        } catch (e: Throwable) {
            noteWidgetFailure(context, "PrayerWidgetProvider", e)
            safeCard(context, R.layout.widget_prayer, R.id.w_next_in)
        }
        mgr.updateAppWidget(ids, rv)
    }
}

class QuranWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        // نفس شبكة الأمان: لو البناء وقع، الرقم بيظهر برضه بدل نص التخطيط الافتراضي.
        val rv = try {
            Widgets.buildQuran(context)
        } catch (e: Throwable) {
            noteWidgetFailure(context, "QuranWidgetProvider", e)
            safeCard(context, R.layout.widget_quran, R.id.w_q_title)
        }
        mgr.updateAppWidget(ids, rv)
    }
}

class AllWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        // نفس شبكة الأمان: لو البناء وقع، الرقم بيظهر برضه بدل نص التخطيط الافتراضي.
        val rv = try {
            Widgets.buildAll(context)
        } catch (e: Throwable) {
            noteWidgetFailure(context, "AllWidgetProvider", e)
            safeCard(context, R.layout.widget_all, R.id.w_now_count)
        }
        mgr.updateAppWidget(ids, rv)
    }
}


class HeroWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        // نفس شبكة الأمان: لو البناء وقع، الرقم بيظهر برضه بدل نص التخطيط الافتراضي.
        val rv = try {
            Widgets.buildHero(context)
        } catch (e: Throwable) {
            noteWidgetFailure(context, "HeroWidgetProvider", e)
            safeCard(context, R.layout.widget_hero, R.id.w_hero_clock)
        }
        mgr.updateAppWidget(ids, rv)
    }
}

class NowWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        // نفس شبكة الأمان: لو البناء وقع، الرقم بيظهر برضه بدل نص التخطيط الافتراضي.
        val rv = try {
            Widgets.buildNow(context)
        } catch (e: Throwable) {
            noteWidgetFailure(context, "NowWidgetProvider", e)
            safeCard(context, R.layout.widget_now, R.id.w_now_count)
        }
        mgr.updateAppWidget(ids, rv)
    }
}

class NowTilesWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        // نفس شبكة الأمان: لو البناء وقع، الرقم بيظهر برضه بدل نص التخطيط الافتراضي.
        val rv = try {
            Widgets.buildNowTiles(context)
        } catch (e: Throwable) {
            noteWidgetFailure(context, "NowTilesWidgetProvider", e)
            safeCard(context, R.layout.widget_now_tiles, R.id.w_now_count)
        }
        mgr.updateAppWidget(ids, rv)
    }
}


/// Keeps the widget alive on its own: one alarm at the next prayer, then it rebuilds itself
/// from the day's instants the app left behind. No app process, no polling.
object WidgetTick {
    private const val REQ = 7101
    private const val REQ_QUARTER = 7102
    private const val REQ_HOUR = 7103
    private const val REQ_MIN = 7104
    const val ACTION_MINUTE = "com.hematechno.baseera.MINUTE"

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

    /// A second one-shot on its own request code, so arming it never replaces the tick at the
    /// next prayer. Used for the hour boundary, where the countdown's format has to change.
    fun armHour(ctx: Context, at: Long) {
        val whenAt = at + 1_500
        if (whenAt <= System.currentTimeMillis()) return
        val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
        val pi = PendingIntent.getBroadcast(
            ctx,
            REQ_HOUR,
            Intent(ctx, WidgetTickReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            mgr.setExactAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, whenAt, pi)
        } catch (_: SecurityException) {
            mgr.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, whenAt, pi)
        }
    }

    /** One shot on the next minute boundary: the countdown is our own text now, so it only
     *  moves when we redraw it. Each fire arms the next one, and it stops when no card shows a
     *  countdown any more. */
    fun armMinute(ctx: Context) {
        val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
        val i = Intent(ctx, WidgetTickReceiver::class.java).setAction(ACTION_MINUTE)
        val pi = PendingIntent.getBroadcast(
            ctx,
            REQ_MIN,
            i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val next = (System.currentTimeMillis() / 60_000L + 1L) * 60_000L + 900L
        try {
            mgr.setExactAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, next, pi)
        } catch (_: SecurityException) {
            mgr.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, next, pi)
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
        // The minute tick is only there to move the countdown: re-arming the whole adhan plan
        // once a minute would be a lot of alarms for a number on a card.
        val minute = intent?.action == WidgetTick.ACTION_MINUTE
        try {
            Widgets.refreshAll(ctx, rearmAdhan = !minute)
        } catch (_: Throwable) {
        }
        // A reboot or an app update wipes pending alarms: re-arm from the stored day.
        try {
            WidgetData.read(ctx)?.let { d -> WidgetData.nextNow(d)?.let { WidgetTick.arm(ctx, it.second) } }
        } catch (_: Throwable) {
        }
    }
}
