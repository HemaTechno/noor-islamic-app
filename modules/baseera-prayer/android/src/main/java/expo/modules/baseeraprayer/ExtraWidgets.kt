package expo.modules.baseeraprayer

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

/** Quran player, daily ayah, dhikr and streak widgets. Everything is computed natively (works with the app closed). */
object ExtraWidgets {
  const val ACTION_DHIKR_NEXT = "expo.modules.baseeraprayer.DHIKR_NEXT"
  private val DHIKR = listOf(
    "سُبْحَانَ ٱللَّهِ وَبِحَمْدِهِ",
    "سُبْحَانَ ٱللَّهِ ٱلْعَظِيمِ",
    "لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِٱللَّهِ",
    "أَسْتَغْفِرُ ٱللَّهَ وَأَتُوبُ إِلَيْهِ",
    "ٱللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ",
    "ٱلْحَمْدُ لِلَّهِ",
    "لَا إِلَٰهَ إِلَّا ٱللَّهُ"
  )
  private val AYAH_KEYS = listOf("الفجر", "الظهر", "العصر", "المغرب", "العشاء")

  private fun ids(ctx: Context, cls: Class<*>): IntArray = try { AppWidgetManager.getInstance(ctx).getAppWidgetIds(ComponentName(ctx, cls)) } catch (e: Throwable) { IntArray(0) }
  private fun flags() = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

  /** The size the launcher actually gave this widget, in dp. 0 when it is not placed yet. */
  fun sizeOf(ctx: Context, cls: Class<*>): Pair<Int, Int> {
    return try {
      val am = AppWidgetManager.getInstance(ctx)
      val id = ids(ctx, cls).firstOrNull() ?: return 0 to 0
      val o = am.getAppWidgetOptions(id)
      o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) to o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
    } catch (e: Throwable) { 0 to 0 }
  }

  private const val TAG = "BaseeraWidget"

  /** A widget that fails to draw used to keep its old picture with no trace. Now it is logged and a plain card is drawn. */
  fun safeDraw(ctx: Context, tag: String, provider: Class<*>, layout: Int, dayId: Int, draw: () -> Unit) {
    try {
      draw()
      val (ow, oh) = sizeOf(ctx, provider)
      WidgetLog.ok(ctx, tag, ow, oh)
      return
    } catch (e: Throwable) {
      android.util.Log.e(TAG, "draw failed: $tag", e)
      val (fw, fh) = sizeOf(ctx, provider)
      WidgetLog.fail(ctx, tag, e, fw, fh)
    }
    try {
      val all = ids(ctx, provider)
      if (all.isEmpty()) return
      val rv = RemoteViews(ctx.packageName, layout)
      rv.setTextViewText(dayId, dayName())
      rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
      AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv)
      android.util.Log.e(TAG, "fallback card drawn for $tag")
    } catch (e: Throwable) { android.util.Log.e(TAG, "fallback failed: $tag", e) }
  }

  fun updateAll(ctx: Context) {
    try { quran(ctx) } catch (e: Throwable) { android.util.Log.e(TAG, "quran widget", e); WidgetLog.fail(ctx, "updateAll:quran", e) }
    try { ayah(ctx) } catch (e: Throwable) { android.util.Log.e(TAG, "ayah widget", e); WidgetLog.fail(ctx, "updateAll:ayah", e) }
    try { dhikr(ctx) } catch (e: Throwable) { android.util.Log.e(TAG, "dhikr widget", e); WidgetLog.fail(ctx, "updateAll:dhikr", e) }
    try { streak(ctx) } catch (e: Throwable) { android.util.Log.e(TAG, "streak widget", e); WidgetLog.fail(ctx, "updateAll:streak", e) }
    try { count(ctx) } catch (e: Throwable) { android.util.Log.e(TAG, "count widget", e); WidgetLog.fail(ctx, "updateAll:count", e) }
    try { safeDraw(ctx, "day", DayWidgetProvider::class.java, R.layout.baseera_w_day2, R.id.d_day) { day(ctx) } } catch (e: Throwable) {}
    try { safeDraw(ctx, "dayBig", DayBigWidgetProvider::class.java, R.layout.baseera_w_dayb2, R.id.b_day) { dayBig(ctx) } } catch (e: Throwable) {}
    try { safeDraw(ctx, "dayMark", DayMarkWidgetProvider::class.java, R.layout.baseera_w_daym3, R.id.m_day) { dayMark(ctx) } } catch (e: Throwable) {}
    try { safeDraw(ctx, "ramadan", RamadanWidgetProvider::class.java, R.layout.baseera_w_ram2, R.id.r_head) { ramadan(ctx) } } catch (e: Throwable) {}
    try { safeDraw(ctx, "prayerCard", PrayerCardWidgetProvider::class.java, R.layout.baseera_w_pray2, R.id.p_big) { prayerCard(ctx) } } catch (e: Throwable) {}
  }

  private fun fontOf(w: JSONObject?): String = w?.optString("font", "almarai") ?: "almarai"

  /** The day-name face is a real font choice: Almarai, Aref Ruqaa or Amiri, each a bundled OFL face. */
  private fun dayLayout(w: JSONObject?, base: Int, ruqaa: Int, amiri: Int): Int = when (fontOf(w)) {
    "ruqaa" -> ruqaa
    "amiri" -> amiri
    else -> base
  }

  private fun dayName(): String = try { java.text.SimpleDateFormat("EEEE", java.util.Locale("ar")).format(java.util.Date()) } catch (e: Throwable) { "" }

  /** "Sun 07:00 AM": the weekday and the time the next prayer lands, the way the countdown card's top line reads. */
  private fun topLine(e: Core.Entry): String {
    return try {
      val day = java.text.SimpleDateFormat("EEE", java.util.Locale.US).format(java.util.Date(e.t))
      val time = java.text.SimpleDateFormat("hh:mm a", java.util.Locale.US).format(java.util.Date(e.t))
      day + " " + time
    } catch (t: Throwable) { e.n + "  " + hm(e.t) }
  }

  /** The reference cards use Latin digits: 25 فبراير | 6 رمضان 1447, 07:10. */
  private fun lat(v: String): String {
    val sb = StringBuilder(v.length)
    for (c in v) sb.append(if (c in '\u0660'..'\u0669') ('0' + (c - '\u0660')) else c)
    return sb.toString()
  }

  /** "25 فبراير | 6 رمضان", the line above the day name. */
  private fun dateLine(data: JSONObject): String {
    val greg = try { java.text.SimpleDateFormat("d MMMM", java.util.Locale("ar")).format(java.util.Date()) } catch (e: Throwable) { "" }
    val hij = try { Core.entries(data).firstOrNull()?.hijri ?: "" } catch (e: Throwable) { "" }
    return lat(listOf(greg, hij).filter { it.isNotEmpty() }.joinToString("  |  "))
  }

  private fun nextLine(data: JSONObject): String {
    val next = try { Core.entries(data).firstOrNull { it.t > System.currentTimeMillis() } } catch (e: Throwable) { null } ?: return ""
    return lat("باقي على " + next.n + " · " + hm(next.t))
  }

  fun svc(ctx: Context, action: String, code: Int): PendingIntent {
    val i = Intent(ctx, QuranMediaService::class.java).setAction(action)
    return if (Build.VERSION.SDK_INT >= 26) PendingIntent.getForegroundService(ctx, 8100 + code, i, flags()) else PendingIntent.getService(ctx, 8100 + code, i, flags())
  }

  fun lastList(ctx: Context): Pair<List<QuranMedia.Track>, Int> {
    val sp = ctx.getSharedPreferences("baseera_quran_last", Context.MODE_PRIVATE)
    return Pair(QuranMedia.readTracks(sp.getString("payload", "") ?: ""), sp.getInt("index", 0))
  }

  /** Bottom half of the all-in-one widget: streak line and the Quran player with a progress bar. */
  fun fillAll(ctx: Context, rv: RemoteViews) {
    try {
      val last = lastList(ctx)
      val live = QuranMedia.tracks.isNotEmpty()
      val tracks = if (live) QuranMedia.tracks else last.first
      val idx = if (live) QuranMedia.index else last.second
      val t = tracks.getOrNull(idx)
      rv.setTextViewText(R.id.u_title, t?.title ?: "تلاوة القرآن")
      rv.setTextViewText(R.id.u_artist, t?.artist ?: "اختر سورة من التطبيق")
      rv.setImageViewResource(R.id.u_play, if (QuranMedia.playing) R.drawable.baseera_mi_pause else R.drawable.baseera_mi_play)
      rv.setInt(R.id.u_play, "setColorFilter", 0xFF06231C.toInt())
      rv.setOnClickPendingIntent(R.id.u_prev, svc(ctx, QuranMediaService.ACTION_PREV, 21))
      rv.setOnClickPendingIntent(R.id.u_play, svc(ctx, QuranMediaService.ACTION_TOGGLE, 22))
      rv.setOnClickPendingIntent(R.id.u_next, svc(ctx, QuranMediaService.ACTION_NEXT, 23))
      val dur = if (live && QuranMedia.prepared) QuranMedia.durationMs else 0
      val pos = if (live && QuranMedia.prepared) (QuranMedia.player?.currentPosition ?: 0) else 0
      rv.setProgressBar(R.id.u_prog, 1000, if (dur > 0) (pos.toLong() * 1000L / dur).toInt().coerceIn(0, 1000) else 0, false)
      val so = Core.load(ctx)?.optJSONObject("streak")
      val cur = so?.optInt("cur", 0) ?: 0
      val best = so?.optInt("best", 0) ?: 0
      rv.setTextViewText(R.id.u_streak, if (cur > 0) "سلسلة الصلاة: " + cur + " يوم" + (if (best > 0) " · الأفضل " + best else "") else "ابدأ سلسلة الصلاة")
      rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    } catch (e: Throwable) {}
  }

  /** Once a second while playing and the screen is on: moves only the progress bars (cheap partial update). */
  fun tickProgress(ctx: Context) {
    val mgr = AppWidgetManager.getInstance(ctx)
    val live = QuranMedia.tracks.isNotEmpty() && QuranMedia.prepared
    val dur = if (live) QuranMedia.durationMs else 0
    val pos = if (live) (try { QuranMedia.player?.currentPosition ?: 0 } catch (e: Throwable) { 0 }) else 0
    val p = if (dur > 0) (pos.toLong() * 1000L / dur).toInt().coerceIn(0, 1000) else 0
    fun mmss(ms: Int): String { val sec = ms / 1000; return "" + (sec / 60) + ":" + (if (sec % 60 < 10) "0" else "") + (sec % 60) }
    val q = ids(ctx, QuranWidgetProvider::class.java)
    if (q.isNotEmpty()) try {
      val rv = RemoteViews(ctx.packageName, R.layout.baseera_w_quran)
    styled(ctx, rv, 0)
      rv.setProgressBar(R.id.q_prog, 1000, p, false)
      rv.setTextViewText(R.id.q_pos, mmss(pos))
      mgr.partiallyUpdateAppWidget(q, rv)
    } catch (e: Throwable) {}
    val a = ids(ctx, AllWidgetProvider::class.java)
    if (a.isNotEmpty()) try {
      val rv = RemoteViews(ctx.packageName, R.layout.baseera_widget_all)
      rv.setProgressBar(R.id.u_prog, 1000, p, false)
      mgr.partiallyUpdateAppWidget(a, rv)
    } catch (e: Throwable) {}
  }

  private fun styled(ctx: Context, rv: RemoteViews, kind: Int) {
    try { Core.styleBg(ctx, rv, Core.load(ctx)?.optJSONObject("widget"), kind) } catch (e: Throwable) {}
  }

  fun quran(ctx: Context) {
    try { Core.refreshPlayerPages(ctx) } catch (e: Throwable) {}
    val all = ids(ctx, QuranWidgetProvider::class.java)
    if (all.isEmpty()) return
    val last = lastList(ctx)
    val live = QuranMedia.tracks.isNotEmpty()
    val tracks = if (live) QuranMedia.tracks else last.first
    val idx = if (live) QuranMedia.index else last.second
    val t = tracks.getOrNull(idx)
    val rv = RemoteViews(ctx.packageName, R.layout.baseera_w_quran)
    val w = Core.load(ctx)?.optJSONObject("widget")
    val text = Core.widgetText(ctx, w)
    val soft = Core.softText(ctx, w, text, 0xB3)
    val accent = Core.readableAccent(ctx, w, Core.parseColor(w?.optString("accent", "#D9B36A"), 0xFFD9B36A.toInt()))
    rv.setTextColor(R.id.q_title, text)
    rv.setTextColor(R.id.q_artist, soft)
    rv.setTextColor(R.id.q_queue, soft)
    rv.setTextColor(R.id.q_pos, soft)
    rv.setTextColor(R.id.q_dur, soft)
    rv.setInt(R.id.q_play, "setColorFilter", accent)
    rv.setTextViewText(R.id.q_title, t?.title ?: "تلاوة القرآن")
    rv.setTextViewText(R.id.q_artist, t?.artist ?: "اختر سورة من التطبيق")
    val n1 = tracks.getOrNull(idx + 1)?.title
    val n2 = tracks.getOrNull(idx + 2)?.title
    rv.setTextViewText(R.id.q_queue, if (n1 == null) "" else "التالي: " + n1 + (if (n2 != null) " · " + n2 else ""))
    try {
      val dur = if (live && QuranMedia.prepared) QuranMedia.durationMs else 0
      val pos = if (live && QuranMedia.prepared) (QuranMedia.player?.currentPosition ?: 0) else 0
      fun mmss(ms: Int): String { val sec = ms / 1000; return "" + (sec / 60) + ":" + (if (sec % 60 < 10) "0" else "") + (sec % 60) }
      rv.setProgressBar(R.id.q_prog, 1000, if (dur > 0) (pos.toLong() * 1000L / dur).toInt().coerceIn(0, 1000) else 0, false)
      rv.setTextViewText(R.id.q_pos, mmss(pos)); rv.setTextViewText(R.id.q_dur, if (dur > 0) mmss(dur) else "")
    } catch (e: Throwable) {}
    rv.setImageViewResource(R.id.q_play, if (QuranMedia.playing) R.drawable.baseera_mi_pause else R.drawable.baseera_mi_play)
    rv.setOnClickPendingIntent(R.id.q_prev, svc(ctx, QuranMediaService.ACTION_PREV, 1))
    rv.setOnClickPendingIntent(R.id.q_play, svc(ctx, QuranMediaService.ACTION_TOGGLE, 2))
    rv.setOnClickPendingIntent(R.id.q_next, svc(ctx, QuranMediaService.ACTION_NEXT, 3))
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    try {
      val pk = PendingIntent.getActivity(ctx, 7613,
        Intent(ctx, QuranPickerActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
        flags())
      rv.setOnClickPendingIntent(R.id.q_title, pk)
    } catch (e: Throwable) {}
    try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
  }

  private fun hm(t: Long): String {
    val c = Calendar.getInstance()
    c.timeInMillis = t
    return String.format("%02d:%02d", c.get(Calendar.HOUR_OF_DAY), c.get(Calendar.MINUTE))
  }

  private fun prayerRow(ctx: Context, rv: RemoteViews, list: List<Core.Entry>, nmIds: IntArray, tmIds: IntArray, soft: Int, text: Int, accent: Int) {
    val now = System.currentTimeMillis()
    val next = list.firstOrNull { it.t > now }
    for (i in 0 until 6) {
      val e = list.getOrNull(i) ?: continue
      rv.setTextViewText(nmIds[i], e.n)
      rv.setTextViewText(tmIds[i], hm(e.t))
      val on = next != null && e.t == next.t
      rv.setTextColor(nmIds[i], if (on) accent else text)
      rv.setTextColor(tmIds[i], if (on) accent else text)
    }
  }

  /** Big day name + date + the whole day's times. */
  fun day(ctx: Context) {
    val all = ids(ctx, DayWidgetProvider::class.java)
    if (all.isEmpty()) return
    val data = Core.load(ctx) ?: return
    val list = Core.entries(data)
    val w = data.optJSONObject("widget")
    val rv = RemoteViews(ctx.packageName, dayLayout(w, R.layout.baseera_w_day2, R.layout.baseera_w_day2_ruqaa, R.layout.baseera_w_day2_amiri))
    try { Core.styleBg(ctx, rv, w, 0) } catch (e: Throwable) {}
    val text = Core.widgetText(ctx, w)
    val soft = Core.softText(ctx, w, text, 0xB3)
    val accent = Core.readableAccent(ctx, w, Core.parseColor(w?.optString("accent", "#D9B36A"), 0xFFD9B36A.toInt()))
    val dayName = try { java.text.SimpleDateFormat("EEEE", java.util.Locale("ar")).format(java.util.Date()) } catch (e: Throwable) { "" }
    val greg = try { java.text.SimpleDateFormat("d MMMM", java.util.Locale("ar")).format(java.util.Date()) } catch (e: Throwable) { "" }
    val hij = list.firstOrNull()?.hijri ?: ""
    rv.setTextViewText(R.id.d_date, lat(listOf(greg, hij).filter { it.isNotEmpty() }.joinToString("  |  ")))
    rv.setTextColor(R.id.d_date, soft)
    rv.setTextViewText(R.id.d_day, dayName)
    rv.setTextColor(R.id.d_day, text)
    prayerRow(ctx, rv, list, intArrayOf(R.id.d_nm0, R.id.d_nm1, R.id.d_nm2, R.id.d_nm3, R.id.d_nm4, R.id.d_nm5),
      intArrayOf(R.id.d_tm0, R.id.d_tm1, R.id.d_tm2, R.id.d_tm3, R.id.d_tm4, R.id.d_tm5), soft, text, accent)
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
  }

  /** The day name alone, filling the card: no times row. */
  fun dayBig(ctx: Context) {
    val all = ids(ctx, DayBigWidgetProvider::class.java)
    if (all.isEmpty()) return
    val data = Core.load(ctx) ?: return
    val w = data.optJSONObject("widget")
    val rv = RemoteViews(ctx.packageName, dayLayout(w, R.layout.baseera_w_dayb2, R.layout.baseera_w_dayb2_ruqaa, R.layout.baseera_w_dayb2_amiri))
    try { Core.styleBg(ctx, rv, w, 0) } catch (e: Throwable) {}
    val text = Core.widgetText(ctx, w)
    val soft = Core.softText(ctx, w, text, 0x99)
    rv.setTextViewText(R.id.b_date, dateLine(data))
    rv.setTextColor(R.id.b_date, soft)
    rv.setTextViewText(R.id.b_day, dayName())
    rv.setTextColor(R.id.b_day, text)
    val accent = Core.readableAccent(ctx, w, Core.parseColor(w?.optString("accent", "#D9B36A"), 0xFFD9B36A.toInt()))
    prayerRow(ctx, rv, Core.entries(data), intArrayOf(R.id.b_nm0, R.id.b_nm1, R.id.b_nm2, R.id.b_nm3, R.id.b_nm4, R.id.b_nm5),
      intArrayOf(R.id.b_tm0, R.id.b_tm1, R.id.b_tm2, R.id.b_tm3, R.id.b_tm4, R.id.b_tm5), text, text, accent)
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
  }

  /** The countdown card from his reference: full-bleed texture, huge faded countdown, the day name over it, meta line under. */
  fun dayMark(ctx: Context) {
    val all = ids(ctx, DayMarkWidgetProvider::class.java)
    if (all.isEmpty()) return
    val data = Core.load(ctx) ?: return
    val w = data.optJSONObject("widget")
    val now = System.currentTimeMillis()
    val next = try { Core.entries(data).firstOrNull { it.t > now } } catch (e: Throwable) { null }
    val (mww, mhh) = sizeOf(ctx, DayMarkWidgetProvider::class.java)
    val strip = mhh in 1..104
    val narrow = mww in 1..239
    val rv = RemoteViews(ctx.packageName, if (strip) R.layout.baseera_w_daym1 else R.layout.baseera_w_daym3)
    val wc = org.json.JSONObject(w?.toString() ?: "{}")
    val cardBg = w?.optString("markBg", "#1B3560") ?: "#1B3560"
    if (cardBg.isNotEmpty()) wc.put("bg", cardBg)
    wc.put("radius", w?.optInt("markRadius", 34) ?: 34)
    val transparent = (w?.optInt("alpha", 215) ?: 215) < 12
    if (transparent) {
      try { rv.setViewVisibility(R.id.bg, android.view.View.GONE) } catch (e: Throwable) {}
      try { rv.setViewVisibility(R.id.sheen, android.view.View.GONE) } catch (e: Throwable) {}
      try { rv.setViewVisibility(R.id.m_tex, android.view.View.GONE) } catch (e: Throwable) {}
      try { rv.setViewVisibility(R.id.m_fade, android.view.View.GONE) } catch (e: Throwable) {}
    } else {
      try { Core.styleBg(ctx, rv, wc, 0) } catch (e: Throwable) {}
    }
    val text = Core.widgetText(ctx, w)
    val soft = Core.softText(ctx, w, text, 0xD9)
    val accent = Core.readableAccent(ctx, w, Core.parseColor(w?.optString("accent", "#D9B36A"), 0xFFD9B36A.toInt()))
    val iconTint = Core.parseColor(w?.optString("iconTint", w?.optString("accent", "#D9B36A")), accent)
    val showIcons = w?.optBoolean("showIcons", true) ?: true
    val showGreg = w?.optBoolean("showGreg", true) ?: true
    val showHijri = w?.optBoolean("showHijri", true) ?: true
    val showCity = w?.optBoolean("showCity", true) ?: true
    val showDay = w?.optBoolean("showDay", true) ?: true
    val useCountdown = w?.optBoolean("countdown", true) ?: true
    if (strip) {
      rv.setTextColor(R.id.s_top, text)
      rv.setTextColor(R.id.s_big, text)
      rv.setTextColor(R.id.s_clock, text)
      rv.setTextColor(R.id.s_day, text)
      rv.setTextViewText(R.id.s_top, if (next != null) next.n + "  " + hm(next.t) else "")
      rv.setTextViewText(R.id.s_day, dayName())
      rv.setViewVisibility(R.id.s_day, if (showDay) android.view.View.VISIBLE else android.view.View.GONE)
      rv.setViewVisibility(R.id.s_alarm, if (showIcons) android.view.View.VISIBLE else android.view.View.GONE)
      if (next != null && useCountdown) {
        rv.setViewVisibility(R.id.s_big, android.view.View.VISIBLE)
        rv.setViewVisibility(R.id.s_clock, android.view.View.GONE)
        try {
          rv.setChronometer(R.id.s_big, android.os.SystemClock.elapsedRealtime() + Math.max(0L, next.t - now), null, true)
          rv.setChronometerCountDown(R.id.s_big, true)
        } catch (e: Throwable) {}
      } else if (next != null) {
        rv.setViewVisibility(R.id.s_big, android.view.View.GONE)
        rv.setViewVisibility(R.id.s_clock, android.view.View.VISIBLE)
        rv.setTextViewText(R.id.s_clock, hm(next.t))
      }
      rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
      try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
      return
    }
    rv.setTextColor(R.id.m_top, if (transparent) 0xFFFFFFFF.toInt() else text)
    rv.setTextViewText(R.id.m_top, if (next != null) topLine(next) else "")
    // The big word is the next prayer's name. الظهر ships as the traced wordmark (vector, with the PNG as
    // the fallback below API 24); the other four stay on Aref Ruqaa until their own traces arrive.
    val traced = next != null && next.k == "dhuhr"
    if (traced) {
      rv.setImageViewResource(R.id.m_dayimg, if (Build.VERSION.SDK_INT >= 24) R.drawable.baseera_name_dhuhr else R.drawable.baseera_name_dhuhr_png)
      try { rv.setInt(R.id.m_dayimg, "setColorFilter", if (transparent) 0xFFFFFFFF.toInt() else text) } catch (e: Throwable) {}
    }
    rv.setViewVisibility(R.id.m_dayimg, if (showDay && traced) android.view.View.VISIBLE else android.view.View.GONE)
    rv.setTextColor(R.id.m_day, if (transparent) 0xFFFFFFFF.toInt() else text)
    rv.setTextViewText(R.id.m_day, if (next != null) next.n else "")
    rv.setViewVisibility(R.id.m_day, if (showDay && !traced) android.view.View.VISIBLE else android.view.View.GONE)
    rv.setTextColor(R.id.m_big, if (transparent) 0xFFFFFFFF.toInt() else text)
    rv.setTextColor(R.id.m_clock, if (transparent) 0xFFFFFFFF.toInt() else text)
    if (next != null && useCountdown) {
      rv.setViewVisibility(R.id.m_big, android.view.View.VISIBLE)
      rv.setViewVisibility(R.id.m_clock, android.view.View.GONE)
      try {
        rv.setChronometer(R.id.m_big, android.os.SystemClock.elapsedRealtime() + Math.max(0L, next.t - now), null, true)
        rv.setChronometerCountDown(R.id.m_big, true)
      } catch (e: Throwable) {}
    } else if (next != null) {
      rv.setViewVisibility(R.id.m_big, android.view.View.GONE)
      rv.setViewVisibility(R.id.m_clock, android.view.View.VISIBLE)
      rv.setTextViewText(R.id.m_clock, hm(next.t))
    }
    val greg = try { java.text.SimpleDateFormat("d MMMM", java.util.Locale("ar")).format(java.util.Date()) } catch (e: Throwable) { "" }
    val hij = next?.hijri ?: ""
    val city = Core.cityLabel(ctx, data)
    // last weather reading for the saved city, straight from the cache so the draw never waits on the network
    val wx = if (w?.optBoolean("showWeather", true) ?: true) Weather.cached(ctx) else null
    // A narrow card used to lose the whole meta row. Now it loses the least important segment first, the
    // Hijri date and then the pin glyph, and the temperature stays: "—" until a reading lands.
    val showHij = showHijri && hij.isNotEmpty() && !narrow
    val showPin = showIcons && showCity && city.isNotEmpty() && !narrow
    val metaSp = if (narrow) 9.5f else 11.5f
    val parts = ArrayList<String>()
    if (showGreg && greg.isNotEmpty()) parts.add(greg)
    if (showHij) parts.add(hij)
    if (showCity && city.isNotEmpty()) parts.add(city)
    val metaColor = if (transparent) 0xFFFFFFFF.toInt() else soft
    rv.setTextViewText(R.id.m_meta, parts.joinToString("  ·  "))
    rv.setTextColor(R.id.m_meta, metaColor)
    try { rv.setTextViewTextSize(R.id.m_meta, android.util.TypedValue.COMPLEX_UNIT_SP, metaSp) } catch (e: Throwable) {}
    rv.setTextViewText(R.id.m_wtemp, if (wx != null) lat("" + wx.temp) + "\u00B0" else "\u2014")
    rv.setTextColor(R.id.m_wtemp, metaColor)
    try { rv.setTextViewTextSize(R.id.m_wtemp, android.util.TypedValue.COMPLEX_UNIT_SP, metaSp) } catch (e: Throwable) {}
    if (wx != null) {
      rv.setImageViewResource(R.id.m_wicon, Weather.icon(wx.code))
      try { rv.setInt(R.id.m_wicon, "setColorFilter", if (transparent) 0xFFFFFFFF.toInt() else iconTint) } catch (e: Throwable) {}
    }
    rv.setViewVisibility(R.id.m_wtemp, android.view.View.VISIBLE)
    rv.setViewVisibility(R.id.m_wicon, if (wx != null) android.view.View.VISIBLE else android.view.View.GONE)
    rv.setViewVisibility(R.id.m_metaRow, if (parts.isEmpty()) android.view.View.GONE else android.view.View.VISIBLE)
    rv.setViewVisibility(R.id.m_pin, if (showPin) android.view.View.VISIBLE else android.view.View.GONE)
    rv.setViewVisibility(R.id.m_alarm, if (showIcons) android.view.View.VISIBLE else android.view.View.GONE)
    if (showIcons) { try { rv.setInt(R.id.m_pin, "setColorFilter", iconTint) } catch (e: Throwable) {}; try { rv.setInt(R.id.m_alarm, "setColorFilter", iconTint) } catch (e: Throwable) {} }
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
  }

  /** Ramadan: the word رمضان, the countdown to imsak or iftar, and the day's times. */
  fun ramadan(ctx: Context) {
    val all = ids(ctx, RamadanWidgetProvider::class.java)
    if (all.isEmpty()) return
    val data = Core.load(ctx) ?: return
    val list = Core.entries(data)
    val now = System.currentTimeMillis()
    val fajr = list.firstOrNull { it.k == "fajr" && it.t > now }
    val maghrib = list.firstOrNull { it.k == "maghrib" && it.t > now }
    // before fajr the deadline is imsak, until maghrib it is iftar, after that the next adhan
    val label: String
    var target = now
    if (fajr != null && now < fajr.t) { label = "باقي على الإمساك"; target = fajr.t }
    else if (maghrib != null) { label = "باقي على الإفطار"; target = maghrib.t }
    else if (fajr != null) { label = "باقي على أذان الفجر"; target = fajr.t }
    else label = "رمضان كريم"
    val w = data.optJSONObject("widget")
    val rv = RemoteViews(ctx.packageName, dayLayout(w, R.layout.baseera_w_ram2, R.layout.baseera_w_ram2_ruqaa, R.layout.baseera_w_ram2_amiri))
    try { Core.styleBg(ctx, rv, w, 0) } catch (e: Throwable) {}
    val text = Core.widgetText(ctx, w)
    val soft = Core.softText(ctx, w, text, 0xB3)
    val accent = Core.readableAccent(ctx, w, Core.parseColor(w?.optString("accent", "#F59E3B"), 0xFFF59E3B.toInt()))
    rv.setTextColor(R.id.r_head, text)
    rv.setTextViewText(R.id.r_lbl, label)
    rv.setTextColor(R.id.r_lbl, accent)
    rv.setTextColor(R.id.r_time, accent)
    try { rv.setInt(R.id.r_div, "setBackgroundColor", (text and 0x00FFFFFF) or 0x33000000) } catch (e: Throwable) {}
    rv.setTextViewText(R.id.r_city, Core.cityLabel(ctx, data))
    rv.setTextColor(R.id.r_city, soft)
    try {
      rv.setChronometer(R.id.r_time, android.os.SystemClock.elapsedRealtime() + Math.max(0L, target - now), null, true)
      rv.setChronometerCountDown(R.id.r_time, true)
    } catch (e: Throwable) {}
    prayerRow(ctx, rv, list, intArrayOf(R.id.r_nm0, R.id.r_nm1, R.id.r_nm2, R.id.r_nm3, R.id.r_nm4, R.id.r_nm5),
      intArrayOf(R.id.r_tm0, R.id.r_tm1, R.id.r_tm2, R.id.r_tm3, R.id.r_tm4, R.id.r_tm5), soft, text, accent)
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
  }

  /** Countdown to the next prayer with the day's times underneath. */
  /**
   * The card from his KWGT reference: next prayer as the big left element with its icon, the Hijri and
   * Gregorian dates on the right, and the five prayers along the bottom. Every part is switchable from settings.
   */
  fun prayerCard(ctx: Context) {
    val all = ids(ctx, PrayerCardWidgetProvider::class.java)
    if (all.isEmpty()) return
    val data = Core.load(ctx) ?: return
    val list = Core.entries(data)
    val w = data.optJSONObject("widget")
    val (ww, hh) = sizeOf(ctx, PrayerCardWidgetProvider::class.java)
    val strip = hh in 1..104
    val narrow = ww in 1..239
    val rv = RemoteViews(ctx.packageName, if (strip) R.layout.baseera_w_pray1 else R.layout.baseera_w_pray2)
    val wc = org.json.JSONObject(w?.toString() ?: "{}")
    val cardBg = w?.optString("prayBg", "#0B0B0E") ?: "#0B0B0E"
    if (cardBg.isNotEmpty()) wc.put("bg", cardBg)
    wc.put("radius", w?.optInt("prayRadius", 36) ?: 36)
    val transparent = (w?.optInt("alpha", 215) ?: 215) < 12
    if (transparent) {
      rv.setViewVisibility(R.id.bg, android.view.View.GONE)
      rv.setViewVisibility(R.id.sheen, android.view.View.GONE)
    } else {
      try { Core.styleBg(ctx, rv, wc, 0) } catch (e: Throwable) {}
    }
    val text = Core.widgetText(ctx, w)
    val soft = Core.softText(ctx, w, text, 0xB3)
    val accent = Core.readableAccent(ctx, w, Core.parseColor(w?.optString("accent", "#D9B36A"), 0xFFD9B36A.toInt()))
    val iconTint = Core.parseColor(w?.optString("iconTint", w?.optString("accent", "#D9B36A")), accent)
    val showIcons = w?.optBoolean("showIcons", true) ?: true
    val useCountdown = w?.optBoolean("countdown", true) ?: true
    val highlight = w?.optBoolean("highlight", true) ?: true
    val showGreg = w?.optBoolean("showGreg", true) ?: true
    val showHijri = w?.optBoolean("showHijri", true) ?: true
    val now = System.currentTimeMillis()
    val next = list.firstOrNull { it.t > now }
    if (strip) {
      rv.setTextColor(R.id.s_big, text)
      rv.setTextColor(R.id.s_clock, text)
      rv.setTextColor(R.id.s_name, accent)
      rv.setTextColor(R.id.s_meta, soft)
      if (next != null) {
        rv.setTextViewText(R.id.s_name, next.n)
        rv.setTextViewText(R.id.s_meta, hm(next.t))
        if (useCountdown) {
          rv.setViewVisibility(R.id.s_big, android.view.View.VISIBLE)
          rv.setViewVisibility(R.id.s_clock, android.view.View.GONE)
          try {
            rv.setChronometer(R.id.s_big, android.os.SystemClock.elapsedRealtime() + Math.max(0L, next.t - now), null, true)
            rv.setChronometerCountDown(R.id.s_big, true)
          } catch (e: Throwable) {}
        } else {
          rv.setViewVisibility(R.id.s_big, android.view.View.GONE)
          rv.setViewVisibility(R.id.s_clock, android.view.View.VISIBLE)
          rv.setTextViewText(R.id.s_clock, hm(next.t))
        }
        val ic = when (next.k) {
          "fajr", "sunrise" -> R.drawable.ic_pray_fajr
          "dhuhr" -> R.drawable.ic_pray_dhuhr
          "asr" -> R.drawable.ic_pray_asr
          "maghrib" -> R.drawable.ic_pray_maghrib
          else -> R.drawable.ic_pray_isha
        }
        rv.setImageViewResource(R.id.s_icon, ic)
        try { rv.setInt(R.id.s_icon, "setColorFilter", iconTint) } catch (e: Throwable) {}
      }
      rv.setViewVisibility(R.id.s_icon, if (showIcons) android.view.View.VISIBLE else android.view.View.GONE)
      rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
      try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
      return
    }
    val icons = mapOf(
      "fajr" to R.drawable.ic_pray_fajr, "sunrise" to R.drawable.ic_pray_fajr,
      "dhuhr" to R.drawable.ic_pray_dhuhr, "asr" to R.drawable.ic_pray_asr,
      "maghrib" to R.drawable.ic_pray_maghrib, "isha" to R.drawable.ic_pray_isha
    )
    rv.setTextColor(R.id.p_big, text)
    rv.setTextColor(R.id.p_clock, text)
    rv.setTextViewText(R.id.p_l1, next?.n ?: "")
    rv.setTextColor(R.id.p_l1, accent)
    rv.setTextViewText(R.id.p_l2, if (showHijri) (next?.hijri ?: "") else "")
    rv.setTextColor(R.id.p_l2, soft)
    val greg = try { java.text.SimpleDateFormat("d MMMM", java.util.Locale("ar")).format(java.util.Date()) } catch (e: Throwable) { "" }
    rv.setTextViewText(R.id.p_l3, if (showGreg) greg else "")
    rv.setTextColor(R.id.p_l3, soft)
    rv.setViewVisibility(R.id.p_l1, if (next != null && !narrow) android.view.View.VISIBLE else android.view.View.GONE)
    rv.setViewVisibility(R.id.p_l2, if (showHijri && !narrow) android.view.View.VISIBLE else android.view.View.GONE)
    rv.setViewVisibility(R.id.p_l3, if (showGreg && !narrow) android.view.View.VISIBLE else android.view.View.GONE)
    rv.setViewVisibility(R.id.p_icon, if (showIcons) android.view.View.VISIBLE else android.view.View.GONE)
    if (next != null) {
      rv.setImageViewResource(R.id.p_icon, icons[next.k] ?: R.drawable.ic_pray_dhuhr)
      try { rv.setInt(R.id.p_icon, "setColorFilter", iconTint) } catch (e: Throwable) {}
      if (useCountdown) {
        rv.setViewVisibility(R.id.p_big, android.view.View.VISIBLE)
        rv.setViewVisibility(R.id.p_clock, android.view.View.GONE)
        try {
          rv.setChronometer(R.id.p_big, android.os.SystemClock.elapsedRealtime() + Math.max(0L, next.t - now), null, true)
          rv.setChronometerCountDown(R.id.p_big, true)
        } catch (e: Throwable) {}
      } else {
        rv.setViewVisibility(R.id.p_big, android.view.View.GONE)
        rv.setViewVisibility(R.id.p_clock, android.view.View.VISIBLE)
        rv.setTextViewText(R.id.p_clock, hm(next.t))
      }
    }
    val nmI = intArrayOf(R.id.p_nm0, R.id.p_nm1, R.id.p_nm2, R.id.p_nm3, R.id.p_nm4)
    val icI = intArrayOf(R.id.p_ic0, R.id.p_ic1, R.id.p_ic2, R.id.p_ic3, R.id.p_ic4)
    val tmI = intArrayOf(R.id.p_tm0, R.id.p_tm1, R.id.p_tm2, R.id.p_tm3, R.id.p_tm4)
    val colI = intArrayOf(R.id.p_c0, R.id.p_c1, R.id.p_c2, R.id.p_c3, R.id.p_c4)
    val rowOn = w?.optJSONObject("rowOn")
    val fard = list.filter { it.k != "sunrise" }
    for (i in 0 until 5) {
      val e = fard.getOrNull(i)
      if (e == null) { rv.setViewVisibility(colI[i], android.view.View.GONE); continue }
      val on = rowOn?.optBoolean(e.k, true) ?: true
      rv.setViewVisibility(colI[i], if (on) android.view.View.VISIBLE else android.view.View.GONE)
      val isNext = next != null && e.t == next.t
      rv.setTextViewText(nmI[i], e.n)
      rv.setTextColor(nmI[i], if (highlight && isNext) accent else soft)
      rv.setTextViewText(tmI[i], hm(e.t))
      rv.setTextColor(tmI[i], if (highlight && isNext) accent else text)
      rv.setImageViewResource(icI[i], icons[e.k] ?: R.drawable.ic_pray_dhuhr)
      try { rv.setInt(icI[i], "setColorFilter", if (highlight && isNext) accent else iconTint) } catch (e2: Throwable) {}
      rv.setViewVisibility(icI[i], if (showIcons) android.view.View.VISIBLE else android.view.View.GONE)
    }
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
  }

  fun count(ctx: Context) {
    val all = ids(ctx, CountdownWidgetProvider::class.java)
    if (all.isEmpty()) return
    val data = Core.load(ctx) ?: return
    val list = Core.entries(data)
    val now = System.currentTimeMillis()
    val next = list.firstOrNull { it.t > now }
    val w = data.optJSONObject("widget")
    val rv = RemoteViews(ctx.packageName, R.layout.baseera_w_count)
    try { Core.styleBg(ctx, rv, w, 0) } catch (e: Throwable) {}
    val text = Core.widgetText(ctx, w)
    val soft = Core.softText(ctx, w, text, 0xB3)
    val accent = Core.readableAccent(ctx, w, Core.parseColor(w?.optString("accent", "#D9B36A"), 0xFFD9B36A.toInt()))
    rv.setTextViewText(R.id.c_lbl, if (next != null) "باقي على " + next.n else "باقي على الأذان")
    rv.setTextColor(R.id.c_lbl, accent)
    rv.setTextColor(R.id.c_time, text)
    rv.setTextColor(R.id.c_next, soft)
    if (next != null) {
      val left = Math.max(0L, next.t - now)
      try { rv.setChronometer(R.id.c_time, android.os.SystemClock.elapsedRealtime() + left, null, true) } catch (e: Throwable) {}
      try { rv.setChronometerCountDown(R.id.c_time, true) } catch (e: Throwable) {}
      rv.setTextViewText(R.id.c_next, next.n + " · " + hm(next.t))
    }
    prayerRow(ctx, rv, list, intArrayOf(R.id.c_nm0, R.id.c_nm1, R.id.c_nm2, R.id.c_nm3, R.id.c_nm4, R.id.c_nm5),
      intArrayOf(R.id.c_tm0, R.id.c_tm1, R.id.c_tm2, R.id.c_tm3, R.id.c_tm4, R.id.c_tm5), soft, text, accent)
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
  }

  private fun dayOfYear(): Int = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)

  fun ayah(ctx: Context) {
    val all = ids(ctx, AyahWidgetProvider::class.java)
    if (all.isEmpty()) return
    val p = AdhanVerses.forPrayer(AYAH_KEYS[dayOfYear() % AYAH_KEYS.size])
    val rv = RemoteViews(ctx.packageName, R.layout.baseera_w_ayah)
    styled(ctx, rv, 0)
    val w = Core.load(ctx)?.optJSONObject("widget")
    val text = Core.widgetText(ctx, w)
    val soft = Core.softText(ctx, w, text, 0xB3)
    val accent = Core.readableAccent(ctx, w, Core.parseColor(w?.optString("accent", "#D9B36A"), 0xFFD9B36A.toInt()))
    rv.setTextColor(R.id.a_text, text)
    rv.setTextColor(R.id.a_title, soft)
    rv.setTextColor(R.id.a_ref, accent)
    rv.setTextViewText(R.id.a_text, p.first)
    rv.setTextViewText(R.id.a_ref, p.second)
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
  }

  fun dhikr(ctx: Context, advance: Boolean = false) {
    val all = ids(ctx, DhikrWidgetProvider::class.java)
    if (all.isEmpty()) return
    val sp = ctx.getSharedPreferences("baseera_dhikr_w", Context.MODE_PRIVATE)
    var i = sp.getInt("i", dayOfYear() % DHIKR.size)
    if (advance) { i = (i + 1) % DHIKR.size; sp.edit().putInt("i", i).apply() }
    val rv = RemoteViews(ctx.packageName, R.layout.baseera_w_dhikr)
    styled(ctx, rv, 0)
    val w = Core.load(ctx)?.optJSONObject("widget")
    val text = Core.widgetText(ctx, w)
    val soft = Core.softText(ctx, w, text, 0xB3)
    val accent = Core.readableAccent(ctx, w, Core.parseColor(w?.optString("accent", "#D9B36A"), 0xFFD9B36A.toInt()))
    rv.setTextColor(R.id.d_text, text)
    rv.setTextColor(R.id.d_title, soft)
    rv.setInt(R.id.d_next, "setColorFilter", accent)
    rv.setTextViewText(R.id.d_text, DHIKR[i % DHIKR.size])
    val nx = PendingIntent.getBroadcast(ctx, 8200, Intent(ctx, DhikrWidgetProvider::class.java).setAction(ACTION_DHIKR_NEXT), flags())
    rv.setOnClickPendingIntent(R.id.d_next, nx)
    rv.setOnClickPendingIntent(R.id.d_text, Core.launchIntent(ctx))
    try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
  }

  fun streak(ctx: Context) {
    val all = ids(ctx, StreakWidgetProvider::class.java)
    if (all.isEmpty()) return
    val so = Core.load(ctx)?.optJSONObject("streak")
    val cur = so?.optInt("cur", 0) ?: 0
    val best = so?.optInt("best", 0) ?: 0
    val c = Calendar.getInstance()
    val todayKey = "" + c.get(Calendar.YEAR) + "-" + (c.get(Calendar.MONTH) + 1) + "-" + c.get(Calendar.DAY_OF_MONTH)
    val doneToday = if (so?.optString("day", "") == todayKey) (so?.optInt("done", 0) ?: 0) else 0
    fun ar(n: Int): String = n.toString().map { ch -> "٠١٢٣٤٥٦٧٨٩"[ch - '0'] }.joinToString("")
    val rv = RemoteViews(ctx.packageName, R.layout.baseera_w_streak)
    styled(ctx, rv, 2)
    val w = Core.load(ctx)?.optJSONObject("widget")
    val text = Core.widgetText(ctx, w)
    val soft = Core.softText(ctx, w, text, 0xB3)
    val accent = Core.readableAccent(ctx, w, Core.parseColor(w?.optString("accent", "#D9B36A"), 0xFFD9B36A.toInt()))
    rv.setTextColor(R.id.s_num, text)
    rv.setTextColor(R.id.s_lbl, accent)
    rv.setTextColor(R.id.s_sub, soft)
    rv.setTextViewText(R.id.s_num, cur.toString())
    rv.setTextViewText(R.id.s_lbl, if (cur > 0) "يوم متتالي" else "ابدأ سلسلتك")
    rv.setTextViewText(R.id.s_sub, "اليوم " + ar(doneToday) + " من ٥" + (if (best > 0) " · الأفضل " + ar(best) else ""))
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    try { AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv) } catch (e: Throwable) {}
  }
}

class AllWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) { try { Core.refresh(context) } catch (e: Throwable) {} }
  override fun onEnabled(context: Context) { try { Core.refresh(context) } catch (e: Throwable) {} }
}
class QuranWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) { ExtraWidgets.quran(context) }
  override fun onEnabled(context: Context) { ExtraWidgets.quran(context) }
}
class AyahWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) { ExtraWidgets.ayah(context) }
}
class DhikrWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) { ExtraWidgets.dhikr(context) }
  override fun onReceive(context: Context, intent: Intent) {
    super.onReceive(context, intent)
    if (intent.action == ExtraWidgets.ACTION_DHIKR_NEXT) ExtraWidgets.dhikr(context, true)
  }
}
class StreakWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) { ExtraWidgets.streak(context) }
}

class DayWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) {
    ExtraWidgets.safeDraw(context, "day.onUpdate", DayWidgetProvider::class.java, R.layout.baseera_w_day2, R.id.d_day) { ExtraWidgets.day(context) }
  }
  override fun onEnabled(context: Context) {
    ExtraWidgets.safeDraw(context, "day.onEnabled", DayWidgetProvider::class.java, R.layout.baseera_w_day2, R.id.d_day) { ExtraWidgets.day(context) }
  }
}
class CountdownWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) { ExtraWidgets.count(context) }
  override fun onEnabled(context: Context) { ExtraWidgets.count(context) }
}
class DayBigWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) {
    ExtraWidgets.safeDraw(context, "dayBig.onUpdate", DayBigWidgetProvider::class.java, R.layout.baseera_w_dayb2, R.id.b_day) { ExtraWidgets.dayBig(context) }
  }
  override fun onEnabled(context: Context) {
    ExtraWidgets.safeDraw(context, "dayBig.onEnabled", DayBigWidgetProvider::class.java, R.layout.baseera_w_dayb2, R.id.b_day) { ExtraWidgets.dayBig(context) }
  }
}
class DayMarkWidgetProvider : AppWidgetProvider() {
  override fun onAppWidgetOptionsChanged(context: Context, m: AppWidgetManager, id: Int, o: android.os.Bundle) {
    ExtraWidgets.safeDraw(context, "dayMark.resize", DayMarkWidgetProvider::class.java, R.layout.baseera_w_daym3, R.id.m_day) { ExtraWidgets.dayMark(context) }
  }
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) {
    ExtraWidgets.safeDraw(context, "dayMark.onUpdate", DayMarkWidgetProvider::class.java, R.layout.baseera_w_daym3, R.id.m_day) { ExtraWidgets.dayMark(context) }
  }
  override fun onEnabled(context: Context) {
    ExtraWidgets.safeDraw(context, "dayMark.onEnabled", DayMarkWidgetProvider::class.java, R.layout.baseera_w_daym3, R.id.m_day) { ExtraWidgets.dayMark(context) }
  }
}
class RamadanWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) {
    ExtraWidgets.safeDraw(context, "ramadan.onUpdate", RamadanWidgetProvider::class.java, R.layout.baseera_w_ram2, R.id.r_head) { ExtraWidgets.ramadan(context) }
  }
  override fun onEnabled(context: Context) {
    ExtraWidgets.safeDraw(context, "ramadan.onEnabled", RamadanWidgetProvider::class.java, R.layout.baseera_w_ram2, R.id.r_head) { ExtraWidgets.ramadan(context) }
  }
}

class PrayerCardWidgetProvider : AppWidgetProvider() {
  override fun onAppWidgetOptionsChanged(context: Context, m: AppWidgetManager, id: Int, o: android.os.Bundle) {
    ExtraWidgets.safeDraw(context, "prayerCard.resize", PrayerCardWidgetProvider::class.java, R.layout.baseera_w_pray2, R.id.p_big) { ExtraWidgets.prayerCard(context) }
  }
  override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) {
    ExtraWidgets.safeDraw(context, "prayerCard.onUpdate", PrayerCardWidgetProvider::class.java, R.layout.baseera_w_pray2, R.id.p_big) { ExtraWidgets.prayerCard(context) }
  }
  override fun onEnabled(context: Context) {
    ExtraWidgets.safeDraw(context, "prayerCard.onEnabled", PrayerCardWidgetProvider::class.java, R.layout.baseera_w_pray2, R.id.p_big) { ExtraWidgets.prayerCard(context) }
  }
}
