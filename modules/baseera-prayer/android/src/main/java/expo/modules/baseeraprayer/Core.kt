package expo.modules.baseeraprayer

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.ContentValues
import android.provider.MediaStore
import android.os.Environment
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import java.io.File
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object Core {
  const val PREFS = "baseera_prayer"
  const val KEY = "data"
  const val ACTION_ALARM = "expo.modules.baseeraprayer.ALARM"
  const val ACTION_LOCK = "expo.modules.baseeraprayer.LOCK"
  const val ACTION_PAGE = "expo.modules.baseeraprayer.PAGE"
  const val ACTION_REFRESH = "expo.modules.baseeraprayer.REFRESH"
  const val ACTION_LOCK_DONE = "expo.modules.baseeraprayer.LOCK_DONE"
  const val LOCK_NOTIF_ID = 7061
  const val ACTION_PRAYED = "expo.modules.baseeraprayer.PRAYED"
  const val ACTION_TOGGLE = "expo.modules.baseeraprayer.TOGGLE"
  const val ACTION_DL_CANCEL = "expo.modules.baseeraprayer.DL_CANCEL"
  const val ACTION_OPEN = "expo.modules.baseeraprayer.OPEN"

  /** Remembers which screen a tapped notification wants, then opens the app. */
  fun openRoute(ctx: Context, route: String) {
    try {
      ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString("pendingRoute", route).apply()
    } catch (e: Throwable) {}
    try {
      val i = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: return
      i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
      ctx.startActivity(i)
    } catch (e: Throwable) {}
  }

  /** The screen the last tapped notification asked for; cleared once the app has used it. */
  fun takeRoute(ctx: Context): String {
    return try {
      val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      val r = sp.getString("pendingRoute", "") ?: ""
      if (r.isNotEmpty()) sp.edit().remove("pendingRoute").apply()
      r
    } catch (e: Throwable) { "" }
  }

  fun routeIntent(ctx: Context, route: String): PendingIntent {
    val i = Intent(ctx, PrayerReceiver::class.java).setAction(ACTION_OPEN).putExtra("route", route)
    val code = 7500 + (route.hashCode() and 0xFF)
    return PendingIntent.getBroadcast(ctx, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
  }
  const val DL_CHANNEL = "baseera_download"
  const val DL_ID = 7002
  @Volatile var dlCancel = false
  const val STATUS_CHANNEL = "baseera_next_prayer"
  const val STATUS_ID = 7001
  const val ALERT_BASE_ID = 7100
  val KEYS = listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")

  class Entry(val k: String, val n: String, val t: Long, val alert: Boolean, val day: String, val hijri: String)
  class Event(val t: Long, val title: String, val body: String, val sound: String, val iqama: Int = 0, val iqamaSnd: Boolean = false, val route: String = "")

  fun events(o: JSONObject): List<Event> {
    val a = o.optJSONArray("events") ?: JSONArray()
    val out = ArrayList<Event>()
    for (i in 0 until a.length()) {
      val e = a.getJSONObject(i)
      out.add(Event(e.getLong("t"), e.optString("title"), e.optString("body"), e.optString("sound", "default"), e.optInt("iqama", 0), e.optBoolean("iqamaSnd", false), e.optString("route", "")))
    }
    return out.sortedBy { it.t }
  }

  /** Raw sound files are bundled as "assets_sounds_<name>" (path based) by newer Expo; older builds used "<name>". Find whichever exists. */
  fun rawName(ctx: Context, sound: String): String? {
    for (n in listOf(sound, "assets_sounds_$sound")) {
      if (ctx.resources.getIdentifier(n, "raw", ctx.packageName) != 0) return n
    }
    return null
  }

  class DhikrRule(val clip: String, val text: String, val everyMin: Int, val loud: Boolean)

  fun dhikrRules(o: JSONObject): List<DhikrRule> {
    val a = o.optJSONArray("dhikr") ?: return emptyList()
    val out = ArrayList<DhikrRule>()
    for (i in 0 until a.length()) {
      val e = a.getJSONObject(i)
      out.add(DhikrRule(e.optString("clip"), e.optString("text"), maxOf(5, e.optInt("everyMin", 60)), e.optBoolean("loud", true)))
    }
    return out
  }

  /** Slots are every N minutes between 07:00 and 22:00 local time; computed here so they keep going while the app stays closed. */
  fun dhikrSlots(r: DhikrRule, around: Long, daysBack: Int, daysFwd: Int): List<Long> {
    val out = ArrayList<Long>()
    for (d in -daysBack..daysFwd) {
      val cal = java.util.Calendar.getInstance()
      cal.timeInMillis = around
      cal.add(java.util.Calendar.DAY_OF_YEAR, d)
      cal.set(java.util.Calendar.HOUR_OF_DAY, 0); cal.set(java.util.Calendar.MINUTE, 0); cal.set(java.util.Calendar.SECOND, 0); cal.set(java.util.Calendar.MILLISECOND, 0)
      val base = cal.timeInMillis
      var m = 6 * 60
      while (m <= 23 * 60 + 30) {
        val c2 = java.util.Calendar.getInstance(); c2.timeInMillis = base
        c2.add(java.util.Calendar.MINUTE, m)
        out.add(c2.timeInMillis)
        m += r.everyMin
      }
    }
    return out
  }

  fun nextDhikr(o: JSONObject, after: Long): Long? {
    var best: Long? = null
    for (r in dhikrRules(o)) {
      val t = dhikrSlots(r, after, 0, 1).filter { it > after }.minOrNull() ?: continue
      if (best == null || t < best!!) best = t
    }
    return best
  }

  /** Posts every dhikr slot that is due right now (within the last 3 minutes) once. */
  fun fireDueDhikr(ctx: Context, o: JSONObject) {
    val now = System.currentTimeMillis()
    val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    for (r in dhikrRules(o)) {
      val slot = dhikrSlots(r, now, 0, 0).filter { it <= now + 1000 && it > now - 900000 }.maxOrNull() ?: continue
      val key = "dh-" + r.clip + "-" + slot
      if (prefs.getBoolean(key, false)) continue
      prefs.edit().putBoolean(key, true).apply()
      try { postEvent(ctx, Event(slot, r.text, "", if (r.loud) r.clip else "none")) } catch (e: Throwable) {}
    }
  }

  /**
   * Luminance of the band the widget text sits on: average, darkest and brightest sample (0..1).
   * Sampling only the top 65% matters: a bright sky over a dark ground would otherwise average out
   * to a mid tone that matches neither.
   */
  fun bgRange(ctx: Context, w: JSONObject?): DoubleArray {
    try {
      val photo = (w?.optString("photo", "") ?: "").removePrefix("file://")
      if (photo.isNotEmpty()) {
        val f = java.io.File(photo)
        if (f.exists()) {
          val o = android.graphics.BitmapFactory.Options()
          o.inSampleSize = 16
          val bmp = android.graphics.BitmapFactory.decodeFile(photo, o)
          if (bmp != null) {
            var sum = 0.0
            var n = 0
            var mn = 1.0
            var mx = 0.0
            val stepX = Math.max(1, bmp.width / 12)
            val stepY = Math.max(1, bmp.height / 12)
            val bandH = Math.max(1, (bmp.height * 0.65).toInt())
            var y = 0
            while (y < bandH) {
              var x = 0
              while (x < bmp.width) {
                val c = bmp.getPixel(x, y)
                // drawBg lays a 125/255 black scrim over the photo: the text sits on the darkened result
                val l = (0.2126 * android.graphics.Color.red(c) + 0.7152 * android.graphics.Color.green(c) + 0.0722 * android.graphics.Color.blue(c)) / 255.0 * (1.0 - 125.0 / 255.0)
                sum += l
                if (l < mn) mn = l
                if (l > mx) mx = l
                n++
                x += stepX
              }
              y += stepY
            }
            try { bmp.recycle() } catch (e: Throwable) {}
            if (n > 0) return doubleArrayOf(sum / n, mn, mx)
          }
        }
      }
    } catch (e: Throwable) {}
    val c = parseColor(w?.optString("bg", "#0F1D3A"), 0xFF0F1D3A.toInt())
    val l = (0.2126 * android.graphics.Color.red(c) + 0.7152 * android.graphics.Color.green(c) + 0.0722 * android.graphics.Color.blue(c)) / 255.0
    return doubleArrayOf(l, l, l)
  }

  fun bgBrightness(ctx: Context, w: JSONObject?): Double = bgRange(ctx, w)[0]

  fun grey(l: Double): Int {
    val v = (l * 255.0).toInt().coerceIn(0, 255)
    return android.graphics.Color.rgb(v, v, v)
  }

  /** WCAG contrast ratio between two colours, 1..21. */
  fun contrastRatio(a: Int, b: Int): Double {
    fun ch(v: Int): Double { val s = v / 255.0; return if (s <= 0.03928) s / 12.92 else Math.pow((s + 0.055) / 1.055, 2.4) }
    fun lum(c: Int): Double = 0.2126 * ch(android.graphics.Color.red(c)) + 0.7152 * ch(android.graphics.Color.green(c)) + 0.0722 * ch(android.graphics.Color.blue(c))
    val l1 = lum(a)
    val l2 = lum(b)
    return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05)
  }

  /** A grey standing for the background behind the text, so contrast can be computed from the sampled brightness. */
  fun bgGrey(ctx: Context, w: JSONObject?): Int {
    val v = (bgBrightness(ctx, w) * 255.0).toInt().coerceIn(0, 255)
    return android.graphics.Color.rgb(v, v, v)
  }

  /**
   * Auto: whichever text colour reads better across the whole band behind it. The worst sample
   * decides, so a bright window in one corner cannot make white text vanish; when no single colour
   * can clear 3:1 everywhere (a photo with both a bright sky and a dark ground), the average decides.
   */
  fun widgetText(ctx: Context, w: JSONObject?): Int {
    val manual = parseColor(w?.optString("text", "#FFFFFF"), 0xFFFFFFFF.toInt())
    if (w == null || !w.optBoolean("auto", true)) return manual
    val r = bgRange(ctx, w)
    val dark = 0xFF0B1014.toInt()
    val light = 0xFFFFFFFF.toInt()
    val worstDark = Math.min(contrastRatio(dark, grey(r[1])), contrastRatio(dark, grey(r[2])))
    val worstLight = Math.min(contrastRatio(light, grey(r[1])), contrastRatio(light, grey(r[2])))
    val pick = if (worstDark >= worstLight) dark else light
    val best = Math.max(worstDark, worstLight)
    if (best >= 3.0) return pick
    val bg = grey(r[0])
    return if (contrastRatio(dark, bg) >= contrastRatio(light, bg)) dark else light
  }

  /**
   * Secondary text keeps the main colour but at reduced weight, unless that would drop it under
   * 4.5:1 on the background behind it, in which case it stays at full strength.
   */
  fun softText(ctx: Context, w: JSONObject?, text: Int, alpha: Int = 0xB3): Int {
    if (w == null || !w.optBoolean("auto", true)) return (text and 0x00FFFFFF) or (alpha shl 24)
    val bg = grey(bgRange(ctx, w)[0])
    val af = alpha / 255.0
    fun mix(c: Int): Int {
      val r = (android.graphics.Color.red(c) * af + android.graphics.Color.red(bg) * (1 - af)).toInt()
      val g = (android.graphics.Color.green(c) * af + android.graphics.Color.green(bg) * (1 - af)).toInt()
      val b = (android.graphics.Color.blue(c) * af + android.graphics.Color.blue(bg) * (1 - af)).toInt()
      return android.graphics.Color.rgb(r, g, b)
    }
    return if (contrastRatio(mix(text), bg) >= 4.5) (text and 0x00FFFFFF) or (alpha shl 24) else text
  }

  /** The accent keeps its hue but moves in lightness until it reads on the background (3:1, the large-text floor). */
  fun readableAccent(ctx: Context, w: JSONObject?, accent: Int): Int {
    if (w == null || !w.optBoolean("auto", true)) return accent
    val bg = bgGrey(ctx, w)
    if (contrastRatio(accent, bg) >= 3.0) return accent
    val hsv = FloatArray(3)
    android.graphics.Color.colorToHSV(accent, hsv)
    var best = accent
    var bestC = contrastRatio(accent, bg)
    for (dl in floatArrayOf(-0.12f, 0.12f, -0.24f, 0.24f, -0.36f, 0.36f)) {
      val c = android.graphics.Color.HSVToColor(floatArrayOf(hsv[0], hsv[1], (hsv[2] + dl).coerceIn(0.10f, 1.0f)))
      val r = contrastRatio(c, bg)
      if (r > bestC) { best = c; bestC = r }
      if (bestC >= 3.0) break
    }
    return best
  }

  fun parseColor(s: String?, def: Int): Int = try { android.graphics.Color.parseColor(s) } catch (e: Exception) { def }

  fun save(ctx: Context, json: String) {
    ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, json).apply()
  }

  fun load(ctx: Context): JSONObject? {
    val s = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null) ?: return null
    return try { JSONObject(s) } catch (e: Exception) { null }
  }

  fun entries(o: JSONObject): List<Entry> {
    val a = o.optJSONArray("entries") ?: JSONArray()
    val out = ArrayList<Entry>()
    for (i in 0 until a.length()) {
      val e = a.getJSONObject(i)
      out.add(Entry(e.getString("k"), e.getString("n"), e.getLong("t"), e.optBoolean("alert", true), e.optString("day"), e.optString("hijri")))
    }
    return out.sortedBy { it.t }
  }

  /** Between the adhan and the iqama: a synthetic entry whose time is the iqama, so notification and widgets count down to it. */
  fun iqamaEntry(data: JSONObject, now: Long): Entry? {
    val e = events(data).filter { it.iqama > 0 && it.title.startsWith("حان الآن موعد صلاة") && it.t <= now && now < it.t + it.iqama * 60000L }.maxByOrNull { it.t } ?: return null
    val prayer = e.title.replace("حان الآن موعد صلاة", "").trim()
    return Entry("iqama", "إقامة $prayer", e.t + e.iqama * 60000L, false, "", "")
  }

  fun launchIntent(ctx: Context): PendingIntent {
    val i = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
    return PendingIntent.getActivity(ctx, 0, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
  }

  fun hm(t: Long): String = SimpleDateFormat("h:mm", Locale.US).format(Date(t))

  fun canExact(ctx: Context): Boolean {
    if (Build.VERSION.SDK_INT < 31) return true
    return (ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()
  }

  fun alarmIntent(ctx: Context, code: Int = 1): PendingIntent {
    val i = Intent(ctx, PrayerReceiver::class.java).setAction(ACTION_ALARM)
    return PendingIntent.getBroadcast(ctx, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
  }

  /**
   * Arms the next alarm as a system "alarm clock" (the most reliable kind on phones that kill background apps,
   * exempt from battery saving), plus safety alarms for the next few events so one missed alarm cannot stop the chain.
   */
  fun scheduleNext(ctx: Context, list: List<Entry>, evs: List<Event>, data: JSONObject? = null) {
    val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    for (c in 1..7) { try { am.cancel(alarmIntent(ctx, c)) } catch (e: Throwable) {} }
    val lim = System.currentTimeMillis() + 500
    val times = java.util.TreeSet<Long>()
    list.filter { it.t > lim }.take(8).forEach { times.add(it.t) }
    evs.filter { it.t > lim }.take(12).forEach { times.add(it.t) }
    evs.filter { it.iqama > 0 && it.t + it.iqama * 60000L > lim }.take(6).forEach { times.add(it.t + it.iqama * 60000L) }
    val dh = java.util.TreeSet<Long>()
    if (data != null && data.optBoolean("enabled", true)) {
      var a = lim
      for (k in 0 until 2) { val n = nextDhikr(data, a) ?: break; dh.add(n); a = n }
    }
    val ordered = (times.filter { it !in dh }.take(7 - dh.size) + dh.toList()).sorted().take(7)
    if (ordered.isEmpty()) return
    ordered.forEachIndexed { idx, at ->
      val pi = alarmIntent(ctx, idx + 1)
      try {
        if (idx == 0) {
          try { am.setAlarmClock(AlarmManager.AlarmClockInfo(at, launchIntent(ctx)), pi) }
          catch (e: Throwable) {
            if (canExact(ctx)) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi) else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
          }
        } else {
          if (canExact(ctx)) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi) else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
      } catch (e: Throwable) {
        try { am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi) } catch (e2: Throwable) {}
      }
    }
  }

  /** Copies a user-picked audio file into the system sound store so notification channels can play it. */
  fun importSound(ctx: Context, src: String, title: String): String {
    val cr = ctx.contentResolver
    val input = cr.openInputStream(Uri.parse(src)) ?: throw IllegalStateException("cannot open file")
    val mime = cr.getType(Uri.parse(src)) ?: when {
      src.endsWith(".ogg", true) -> "audio/ogg"
      src.endsWith(".m4a", true) || src.endsWith(".aac", true) -> "audio/mp4"
      src.endsWith(".wav", true) -> "audio/x-wav"
      else -> "audio/mpeg"
    }
    val ext = when (mime) { "audio/ogg" -> "ogg"; "audio/mp4" -> "m4a"; "audio/x-wav" -> "wav"; else -> "mp3" }
    val name = "baseera_" + System.currentTimeMillis() + "." + ext
    if (Build.VERSION.SDK_INT >= 29) {
      val v = ContentValues()
      v.put(MediaStore.Audio.Media.DISPLAY_NAME, name)
      v.put(MediaStore.Audio.Media.TITLE, title)
      v.put(MediaStore.Audio.Media.MIME_TYPE, mime)
      v.put(MediaStore.Audio.Media.RELATIVE_PATH, "Notifications/Baseera")
      v.put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
      val uri = cr.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, v) ?: throw IllegalStateException("insert failed")
      cr.openOutputStream(uri)!!.use { o -> input.use { it.copyTo(o) } }
      return uri.toString()
    }
    val dir = ctx.getExternalFilesDir(Environment.DIRECTORY_NOTIFICATIONS) ?: ctx.filesDir
    val f = java.io.File(dir, name)
    f.outputStream().use { o -> input.use { it.copyTo(o) } }
    return Uri.fromFile(f).toString()
  }

  fun alertChannel(ctx: Context, sound: String): String {
    val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    val isUri = sound.startsWith("uri:")
    // the DND bypass is the user's choice, and a channel keeps the settings it was created with,
    // so the two states get their own channel id
    val bypass = try { load(ctx)?.optBoolean("dndBypass", true) ?: true } catch (e: Throwable) { true }
    val id = (if (isUri) "baseera_alert4_u" + (sound.hashCode().toLong() and 0xFFFFFFFFL) else "baseera_alert4_$sound") + (if (bypass) "d" else "p")
    if (Build.VERSION.SDK_INT >= 26) {
      // old channels stored a numeric resource id that moved between builds, so sounds got swapped
      try { nm.notificationChannels.filter { it.id.startsWith("baseera_alert_") || it.id.startsWith("baseera_alert2_") || it.id.startsWith("baseera_alert3_") }.forEach { nm.deleteNotificationChannel(it.id) } } catch (e: Throwable) {}
      // a channel keeps the DND setting it was born with: drop the other variant of this same sound
      try {
        val other = if (id.endsWith("d")) id.dropLast(1) + "p" else id.dropLast(1) + "d"
        nm.deleteNotificationChannel(other)
      } catch (e: Throwable) {}
    }
    if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(id) == null) {
      val label = when {
        sound.startsWith("dhikr") -> "أصوات الذكر"
        sound.startsWith("adhan") -> "الأذان"
        sound == "success" -> "تنبيهات بصيرة"
        sound == "none" -> "تنبيهات صامتة"
        else -> "تنبيهات بصيرة"
      }
      val ch = NotificationChannel(id, label, if (sound == "none") NotificationManager.IMPORTANCE_DEFAULT else NotificationManager.IMPORTANCE_HIGH)
      val rawN = rawName(ctx, sound)
      val attrs = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
      if (sound == "none") ch.setSound(null, null)
      else if (isUri) {
        ch.setSound(Uri.parse(sound.substring(4)), attrs)
      } else if (rawN != null && sound != "default") {
        ch.setSound(Uri.parse("android.resource://${ctx.packageName}/raw/$rawN"), attrs)
      }
      // opt-in per-app bypass: this channel is the only thing Baseera asks DND to let through.
      // The phone's own DND state and volume are never touched.
      if (sound != "none") {
        try { ch.setBypassDnd(bypass) } catch (e: Throwable) {}
      }
      ch.enableVibration(true)
      ch.vibrationPattern = longArrayOf(0, 400, 200, 400)
      ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
      nm.createNotificationChannel(ch)
    }
    return id
  }

  const val ACTION_IQAMA_SND = "expo.modules.baseeraprayer.IQAMA_SND"

  /** The iqama recording, played by the adhan service at the iqama time (an exact alarm, independent of the lock feature). */
  fun armIqamaSound(ctx: Context, prayer: String, at: Long) {
    try {
      if (at <= System.currentTimeMillis()) return
      val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
      val i = Intent(ctx, PrayerReceiver::class.java).setAction(ACTION_IQAMA_SND).putExtra("prayer", prayer)
      val pi = PendingIntent.getBroadcast(ctx, 7713, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
      if (Build.VERSION.SDK_INT >= 23) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi) else am.setExact(AlarmManager.RTC_WAKEUP, at, pi)
    } catch (e: Throwable) {}
  }

  fun postEvent(ctx: Context, e: Event) {
    var adhanStarted = false
    if (e.iqama > 0 && e.iqamaSnd && e.title.startsWith("حان الآن موعد صلاة")) armIqamaSound(ctx, e.title.replace("حان الآن موعد صلاة", "").trim(), e.t + e.iqama * 60000L)
    if (e.title.startsWith("حان الآن موعد صلاة") && (e.sound.startsWith("adhan_") || e.sound.startsWith("uri:"))) {
      adhanStarted = try { AdhanService.start(ctx, e.title, e.body, e.sound, if (e.iqama > 0) e.t + e.iqama * 60000L else 0L); true } catch (t: Throwable) { false }
      if (adhanStarted) return
    }
    val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    val ch = alertChannel(ctx, e.sound)
    val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, ch) else Notification.Builder(ctx)
    b.setSmallIcon(R.drawable.baseera_ic_notif).setLargeIcon(logoBmp(ctx))
      .setContentTitle(e.title)
      .setContentText(e.body)
      .setStyle(Notification.BigTextStyle().bigText(e.body))
      .setContentIntent(if (e.route.isEmpty()) launchIntent(ctx) else routeIntent(ctx, e.route))
      .setAutoCancel(true)
      .setCategory(if (adhanStarted) Notification.CATEGORY_ALARM else Notification.CATEGORY_REMINDER)
      .setVisibility(Notification.VISIBILITY_PUBLIC)
    // Android 12+ can refuse to start the sound service from the background. In that case the full-screen
    // alarm notification opens the adhan screen, and the screen starts the sound itself.
    if (!adhanStarted && e.title.startsWith("حان الآن موعد صلاة")) {
      try {
        val fi = Intent(ctx, AdhanActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
          .putExtra("prayer", e.title.replace("حان الآن موعد صلاة", "").trim())
          .putExtra("body", e.body).putExtra("sound", e.sound)
          .putExtra("iqamaAt", if (e.iqama > 0) e.t + e.iqama * 60000L else 0L)
        b.setFullScreenIntent(PendingIntent.getActivity(ctx, 5, fi, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE), true)
        b.setOngoing(true)
      } catch (t: Throwable) {}
    }
    if (Build.VERSION.SDK_INT < 26) {
      b.setPriority(Notification.PRIORITY_MAX)
      val rawN = rawName(ctx, e.sound)
      if (e.sound.startsWith("uri:")) b.setSound(Uri.parse(e.sound.substring(4)))
      else if (rawN != null && e.sound != "default" && e.sound != "none") b.setSound(Uri.parse("android.resource://${ctx.packageName}/raw/$rawN"))
    }
    nm.notify(ALERT_BASE_ID + (("${e.t}${e.title}").hashCode() and 0xFFFFF), b.build())
    if (e.iqama > 0 && e.title.startsWith("حان الآن موعد صلاة")) iqamaNotify(ctx, e.title.replace("حان الآن موعد صلاة", "").trim(), e.t + e.iqama * 60000L)
  }

  const val IQAMA_CHANNEL = "baseera_iqama"
  const val IQAMA_ID = 7060

  /** After the adhan: "it is now prayer time" with a live countdown to the iqama. */
  fun iqamaNotify(ctx: Context, prayer: String, iqamaAt: Long) {
    val left = iqamaAt - System.currentTimeMillis()
    if (left <= 0) return
    try {
      val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
      if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(IQAMA_CHANNEL) == null) {
        val ch = NotificationChannel(IQAMA_CHANNEL, "الإقامة", NotificationManager.IMPORTANCE_HIGH)
        ch.setSound(null, null)
        try { ch.setBypassDnd(true) } catch (e: Throwable) {}
        ch.enableVibration(true)
        ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        nm.createNotificationChannel(ch)
      }
      val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, IQAMA_CHANNEL) else Notification.Builder(ctx)
      b.setSmallIcon(R.drawable.baseera_ic_notif).setLargeIcon(logoBmp(ctx))
        .setContentTitle("حان الآن وقت الصلاة")
        .setContentText("صلاة $prayer، الإقامة بعد")
        .setContentIntent(launchIntent(ctx))
        .setOnlyAlertOnce(true)
        .setCategory(Notification.CATEGORY_REMINDER)
        .setVisibility(Notification.VISIBILITY_PUBLIC)
        .setShowWhen(true)
        .setWhen(iqamaAt)
        .setUsesChronometer(true)
        .addAction(Notification.Action.Builder(android.graphics.drawable.Icon.createWithResource(ctx, R.drawable.baseera_mi_check), "صليتها",
          PendingIntent.getBroadcast(ctx, 7720, Intent(ctx, PrayerReceiver::class.java).setAction(ACTION_PRAYED).putExtra("prayer", prayer), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)).build())
      if (Build.VERSION.SDK_INT >= 24) b.setChronometerCountDown(true)
      if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(left + 60000L)
      nm.notify(IQAMA_ID, b.build())
    } catch (e: Throwable) {}
  }

  /** Arms the prayer question for a given moment. The pending time is stored so it can be re-armed after a reboot. */
  fun scheduleLockAt(ctx: Context, prayer: String, at: Long) {
    try {
      ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString("pendLockPrayer", prayer).putLong("pendLockAt", at).commit()
      armLock(ctx, prayer, at)
    } catch (e: Throwable) {}
  }

  private fun armLock(ctx: Context, prayer: String, at: Long) {
    try {
      val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
      val i = Intent(ctx, PrayerReceiver::class.java).setAction(ACTION_LOCK).putExtra("prayer", prayer)
      val pi = PendingIntent.getBroadcast(ctx, 7712, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
      if (Build.VERSION.SDK_INT >= 23) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
      else am.setExact(AlarmManager.RTC_WAKEUP, at, pi)
    } catch (e: Throwable) {}
  }

  private fun clearPendLock(ctx: Context) {
    try { ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().remove("pendLockPrayer").remove("pendLockAt").commit() } catch (e: Throwable) {}
  }

  fun lockMinutes(ctx: Context): Int = (load(ctx)?.optInt("lockMin", 10) ?: 10).coerceIn(1, 120)
  private fun lockSnoozeMax(ctx: Context): Int = (load(ctx)?.optInt("lockSnooze", 2) ?: 2).coerceIn(0, 10)

  private fun normKey(p: String): String = prayerKey(p) ?: p.trim()
  private fun dayStamp(k: String): String {
    val cal = java.util.Calendar.getInstance()
    if (k == "isha" && cal.get(java.util.Calendar.HOUR_OF_DAY) < 5) cal.add(java.util.Calendar.DAY_OF_YEAR, -1)
    return "" + cal.get(java.util.Calendar.YEAR) + "-" + (cal.get(java.util.Calendar.MONTH) + 1) + "-" + cal.get(java.util.Calendar.DAY_OF_MONTH)
  }
  fun lockIsOff(ctx: Context, prayer: String): Boolean {
    val k = normKey(prayer)
    return ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean("lockoff-" + dayStamp(k) + "-" + k, false)
  }
  fun snoozesLeft(ctx: Context, prayer: String): Int {
    val k = normKey(prayer)
    return lockSnoozeMax(ctx) - ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt("lsnz-" + dayStamp(k) + "-" + k, 0)
  }
  fun useSnooze(ctx: Context, prayer: String) {
    val k = normKey(prayer)
    val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    val key = "lsnz-" + dayStamp(k) + "-" + k
    prefs.edit().putInt(key, prefs.getInt(key, 0) + 1).commit()
    scheduleLockAt(ctx, prayer, System.currentTimeMillis() + 5 * 60 * 1000)
  }
  /** "Not now": close without asking again. */
  fun dismissLock(ctx: Context) {
    clearPendLock(ctx)
    try { (ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(PendingIntent.getBroadcast(ctx, 7712, Intent(ctx, PrayerReceiver::class.java).setAction(ACTION_LOCK), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)) } catch (e: Throwable) {}
    try { (ctx.getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager).cancel(LOCK_NOTIF_ID) } catch (e: Throwable) {}
  }
  /** The prayer was confirmed (lock screen, notification or in the app): stop any armed or visible question for it. */
  fun cancelLock(ctx: Context, prayer: String) {
    val k = normKey(prayer)
    ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean("lockoff-" + dayStamp(k) + "-" + k, true).commit()
    dismissLock(ctx)
    try { ctx.sendBroadcast(Intent(ACTION_LOCK_DONE).setPackage(ctx.packageName)) } catch (e: Throwable) {}
  }
  /** Re-arms a pending question after a reboot, or shows it if its time passed while the phone was off. Also drops old day marks. */
  fun restoreLock(ctx: Context) {
    try {
      val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      val p = prefs.getString("pendLockPrayer", null)
      val at = prefs.getLong("pendLockAt", 0L)
      val now = System.currentTimeMillis()
      if (p != null && at > 0L) {
        if (at > now) armLock(ctx, p, at)
        else {
          clearPendLock(ctx)
          if (now - at < 15 * 60000L && !lockIsOff(ctx, p) && load(ctx)?.optBoolean("lock", false) == true) LockOverlay.show(ctx, p)
        }
      }
      val today = now / 86400000L
      val old = prefs.all.keys.filter { it.startsWith("lock-") && (it.split("-").getOrNull(1)?.toLongOrNull() ?: today) < today - 3 }
      if (old.isNotEmpty()) { val e = prefs.edit(); old.forEach { e.remove(it) }; e.apply() }
    } catch (e: Throwable) {}
  }

  fun logoBmp(ctx: Context): Bitmap? = try { BitmapFactory.decodeResource(ctx.resources, R.drawable.baseera_logo) } catch (e: Throwable) { null }

  fun updateStatus(ctx: Context, next: Entry?, data: JSONObject? = null, list: List<Entry> = emptyList()) {
    val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    if (next == null) { nm.cancel(STATUS_ID); return }
    if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(STATUS_CHANNEL) == null) {
      val ch = NotificationChannel(STATUS_CHANNEL, "الصلاة القادمة", NotificationManager.IMPORTANCE_LOW)
      ch.setShowBadge(false)
      ch.setSound(null, null)
      nm.createNotificationChannel(ch)
    }
    val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, STATUS_CHANNEL) else Notification.Builder(ctx)
    b.setSmallIcon(R.drawable.baseera_ic_notif).setLargeIcon(logoBmp(ctx))
      .setContentTitle("${next.n} بعد")
      .setContentText("الساعة ${hm(next.t)}")
      .setCustomContentView(statusViews(ctx, next))
      .setStyle(Notification.DecoratedCustomViewStyle())
      .setContentIntent(launchIntent(ctx))
      .setOngoing(true)
      .setOnlyAlertOnce(true)
      .setShowWhen(true)
      .setWhen(next.t)
      .setUsesChronometer(true)
      .setVisibility(Notification.VISIBILITY_PUBLIC)
    if (Build.VERSION.SDK_INT >= 24) b.setChronometerCountDown(true)
    nm.notify(STATUS_ID, b.build())
  }

  fun downloadNotify(ctx: Context, text: String, done: Int, total: Int) {
    val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(DL_CHANNEL) == null) {
      val ch = NotificationChannel(DL_CHANNEL, "تحميل التلاوات", NotificationManager.IMPORTANCE_LOW)
      ch.setShowBadge(false); ch.setSound(null, null)
      nm.createNotificationChannel(ch)
    }
    val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, DL_CHANNEL) else Notification.Builder(ctx)
    b.setSmallIcon(android.R.drawable.stat_sys_download)
      .setContentTitle("تحميل المصحف")
      .setContentText(text)
      .setContentIntent(launchIntent(ctx))
      .setOngoing(true).setOnlyAlertOnce(true).setShowWhen(false)
      .setProgress(total, done, total <= 0)
      .addAction(Notification.Action.Builder(android.graphics.drawable.Icon.createWithResource(ctx, R.drawable.baseera_mi_close), "إيقاف", selfPi(ctx, ACTION_DL_CANCEL, 9)).build())
    nm.notify(DL_ID, b.build())
  }

  fun downloadClear(ctx: Context) {
    (ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(DL_ID)
  }

  /** Notification body with a live countdown (counts down by itself, no refresh needed). */
  private fun statusViews(ctx: Context, next: Entry): RemoteViews {
    val rv = RemoteViews(ctx.packageName, R.layout.baseera_status)
    rv.setTextViewText(R.id.st_title, "${next.n} بعد")
    rv.setTextViewText(R.id.st_sub, "الساعة ${hm(next.t)}")
    val base = SystemClock.elapsedRealtime() + (next.t - System.currentTimeMillis())
    rv.setChronometer(R.id.st_timer, base, null, true)
    if (Build.VERSION.SDK_INT >= 24) rv.setChronometerCountDown(R.id.st_timer, true)
    return rv
  }

  private fun pageCount(kind: Int) = if (kind == 0) 4 else 6
  private fun pageOf(ctx: Context, kind: Int): Int = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt("wpage$kind", 0).coerceIn(0, pageCount(kind) - 1)
  fun nextPage(ctx: Context, kind: Int) {
    val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    sp.edit().putInt("wpage$kind", (pageOf(ctx, kind) + 1) % pageCount(kind)).commit()
  }
  private fun playerPage(ctx: Context, rv: RemoteViews, kind: Int) {
    val live = QuranMedia.tracks.isNotEmpty()
    val last = ExtraWidgets.lastList(ctx)
    val tracks = if (live) QuranMedia.tracks else last.first
    val idx = if (live) QuranMedia.index else last.second
    val t = tracks.getOrNull(idx)
    if (kind == 0) { rv.setViewVisibility(R.id.top, View.GONE); rv.setViewVisibility(R.id.row, View.GONE) } else rv.setViewVisibility(R.id.blk, View.GONE)
    rv.setViewVisibility(R.id.pl_box, View.VISIBLE)
    rv.setTextViewText(R.id.pl_title, t?.title ?: "تلاوة القرآن")
    rv.setTextViewText(R.id.pl_artist, t?.artist ?: "اختر سورة من التطبيق")
    rv.setImageViewResource(R.id.pl_play, if (QuranMedia.playing) R.drawable.baseera_mi_pause else R.drawable.baseera_mi_play)
    rv.setInt(R.id.pl_play, "setColorFilter", 0xFF06231C.toInt())
    rv.setOnClickPendingIntent(R.id.pl_prev, ExtraWidgets.svc(ctx, QuranMediaService.ACTION_PREV, 11))
    rv.setOnClickPendingIntent(R.id.pl_play, ExtraWidgets.svc(ctx, QuranMediaService.ACTION_TOGGLE, 12))
    rv.setOnClickPendingIntent(R.id.pl_next, ExtraWidgets.svc(ctx, QuranMediaService.ACTION_NEXT, 13))
  }

  /** Re-draw the prayer widgets when one of them is showing the player page (called when playback changes). */
  fun refreshPlayerPages(ctx: Context) {
    val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    val hasAll = try { AppWidgetManager.getInstance(ctx).getAppWidgetIds(ComponentName(ctx, AllWidgetProvider::class.java)).isNotEmpty() } catch (e: Throwable) { false }
    val on = hasAll || (sp.getInt("wpage0", 0) == 3) || (sp.getInt("wpage1", 0) == 5) || (sp.getInt("wpage2", 0) == 5)
    if (!on) return
    val data = load(ctx) ?: return
    val list = entries(data)
    updateWidgets(ctx, data, list, try { iqamaEntry(data, System.currentTimeMillis()) } catch (e: Throwable) { null })
  }

  private fun pagePi(ctx: Context, kind: Int): PendingIntent {
    val i = Intent(ctx, PrayerReceiver::class.java).setAction(ACTION_PAGE).putExtra("kind", kind)
    return PendingIntent.getBroadcast(ctx, 7300 + kind, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
  }

  private fun selfPi(ctx: Context, action: String, code: Int): PendingIntent {
    val i = Intent(ctx, PrayerReceiver::class.java).setAction(action)
    return PendingIntent.getBroadcast(ctx, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
  }

  /**
   * Draws the whole widget background as one bitmap: solid colour or the user's photo (cropped the way
   * they chose), exact corner radius, soft glass sheen and a thin border. Returns false on any failure so
   * the caller can fall back to the plain drawable.
   */
  private fun drawBg(ctx: Context, rv: RemoteViews, w: JSONObject?, kind: Int): Boolean {
    return try {
      val bw = if (kind == 2) 300 else 600
      val bh = when (kind) { 0 -> 300; 1 -> 190; else -> 300 }
      val density = bw / 320f
      val radius = (w?.optInt("radius", 28) ?: 28).coerceIn(0, 60)
      val rad = (radius * density).coerceAtMost(minOf(bw, bh) / 2f)
      val out = Bitmap.createBitmap(bw, bh, Bitmap.Config.ARGB_8888)
      val canvas = Canvas(out)
      val rect = RectF(0f, 0f, bw.toFloat(), bh.toFloat())
      val shape = Path().apply { addRoundRect(rect, rad, rad, Path.Direction.CW) }
      var drewPhoto = false
      val raw = (w?.optString("photo", "") ?: "").removePrefix("file://")
      if (raw.isNotEmpty() && File(raw).exists()) {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(raw, bounds)
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= 1400 && bounds.outHeight / (sample * 2) >= 1400) sample *= 2
        val src = BitmapFactory.decodeFile(raw, BitmapFactory.Options().apply { inSampleSize = sample })
        if (src != null) {
          val zoom = (w?.optDouble("photoZoom", 1.0) ?: 1.0).coerceIn(1.0, 4.0).toFloat()
          val cx = (w?.optDouble("photoX", 0.5) ?: 0.5).coerceIn(0.0, 1.0).toFloat()
          val cy = (w?.optDouble("photoY", 0.5) ?: 0.5).coerceIn(0.0, 1.0).toFloat()
          val aspect = bw.toFloat() / bh
          var cw = minOf(src.width.toFloat(), src.height * aspect) / zoom
          var ch = cw / aspect
          var x = cx * src.width - cw / 2
          var y = cy * src.height - ch / 2
          x = x.coerceIn(0f, (src.width - cw).coerceAtLeast(0f))
          y = y.coerceIn(0f, (src.height - ch).coerceAtLeast(0f))
          canvas.save()
          canvas.clipPath(shape)
          canvas.drawBitmap(src, android.graphics.Rect(x.toInt(), y.toInt(), (x + cw).toInt(), (y + ch).toInt()), rect, Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG))
          canvas.restore()
          val scrim = Paint(Paint.ANTI_ALIAS_FLAG)
          scrim.color = android.graphics.Color.argb(125, 0, 0, 0)
          canvas.drawPath(shape, scrim)
          src.recycle()
          drewPhoto = true
        }
      }
      if (!drewPhoto) {
        val bg = parseColor(w?.optString("bg", "#0F1D3A"), 0xFF0F1D3A.toInt())
        val alpha = (w?.optInt("alpha", 215) ?: 215).coerceIn(150, 255)
        // dark base under the tint so a busy wallpaper does not show through the text
        val base = Paint(Paint.ANTI_ALIAS_FLAG)
        base.color = android.graphics.Color.argb((alpha * 0.55f).toInt(), 6, 10, 20)
        canvas.drawPath(shape, base)
        val fill = Paint(Paint.ANTI_ALIAS_FLAG)
        fill.color = (bg and 0x00FFFFFF) or (alpha shl 24)
        canvas.drawPath(shape, fill)
      }
      val sheen = Paint(Paint.ANTI_ALIAS_FLAG)
      sheen.shader = android.graphics.LinearGradient(0f, 0f, 0f, bh * 0.6f, 0x2EFFFFFF, 0x00FFFFFF, Shader.TileMode.CLAMP)
      canvas.drawPath(shape, sheen)
      val border = Paint(Paint.ANTI_ALIAS_FLAG)
      border.style = Paint.Style.STROKE
      border.strokeWidth = 3f
      border.color = 0x66FFFFFF
      val inset = 1.5f
      canvas.drawRoundRect(RectF(inset, inset, bw - inset, bh - inset), (rad - inset).coerceAtLeast(0f), (rad - inset).coerceAtLeast(0f), border)
      val inner = Paint(Paint.ANTI_ALIAS_FLAG)
      inner.style = Paint.Style.STROKE
      inner.strokeWidth = 2f
      inner.color = 0x14FFFFFF
      canvas.drawRoundRect(RectF(6f, 6f, bw - 6f, bh - 6f), (rad - 6f).coerceAtLeast(0f), (rad - 6f).coerceAtLeast(0f), inner)
      rv.setImageViewBitmap(R.id.bg, out)
      rv.setInt(R.id.bg, "setColorFilter", 0)
      rv.setInt(R.id.bg, "setImageAlpha", 255)
      try { rv.setViewVisibility(R.id.sheen, View.GONE) } catch (e: Throwable) {}
      true
    } catch (e: Throwable) {
      false
    }
  }

  /**
   * The place the cards show: the name saved with the schedule, else the last name we ever resolved,
   * else the coordinates the schedule carries. Before this, a card with no saved name lost the whole
   * city segment and the pin, which read as a broken card.
   */
  fun cityLabel(ctx: Context, data: JSONObject?): String {
    val saved = (data?.optString("city", "") ?: "").trim()
    val sp = try { ctx.getSharedPreferences("baseera_city", Context.MODE_PRIVATE) } catch (e: Throwable) { null }
    if (saved.isNotEmpty()) {
      try { if (sp != null && sp.getString("name", "") != saved) sp.edit().putString("name", saved).apply() } catch (e: Throwable) {}
      return saved
    }
    val last = try { sp?.getString("name", "").orEmpty() } catch (e: Throwable) { "" }
    if (last.isNotEmpty()) return last
    val lat = data?.optDouble("lat", Double.NaN) ?: Double.NaN
    val lon = data?.optDouble("lon", Double.NaN) ?: Double.NaN
    if (lat.isNaN() || lon.isNaN()) return ""
    return String.format(java.util.Locale.US, "%.2f, %.2f", lat, lon)
  }

  fun styleBg(ctx: Context, rv: RemoteViews, w: JSONObject?, kind: Int) {
    // alpha 0 means a truly transparent card: draw no fill at all, leave the wallpaper visible
    if ((w?.optInt("alpha", 215) ?: 215) < 12) {
      try { rv.setViewVisibility(R.id.bg, android.view.View.GONE) } catch (e: Throwable) {}
      try { rv.setViewVisibility(R.id.sheen, android.view.View.GONE) } catch (e: Throwable) {}
      return
    }
    if (drawBg(ctx, rv, w, kind)) return
    val bg = parseColor(w?.optString("bg", "#0F1D3A"), 0xFF0F1D3A.toInt())
    val alpha = (w?.optInt("alpha", 215) ?: 215).coerceIn(0, 255)
    val radius = w?.optInt("radius", 28) ?: 28
    val res = when {
      radius <= 0 -> R.drawable.baseera_bg_r0
      radius <= 16 -> R.drawable.baseera_bg_r16
      radius <= 28 -> R.drawable.baseera_bg_r28
      else -> R.drawable.baseera_bg_r44
    }
    try { rv.setImageViewResource(R.id.sheen, when { radius <= 0 -> R.drawable.baseera_sheen_r0; radius <= 16 -> R.drawable.baseera_sheen_r16; radius <= 28 -> R.drawable.baseera_sheen_r28; else -> R.drawable.baseera_sheen_r44 }) } catch (e: Throwable) {}
    rv.setImageViewResource(R.id.bg, res)
    rv.setInt(R.id.bg, "setColorFilter", bg)
    rv.setInt(R.id.bg, "setImageAlpha", alpha)
  }

  private fun render(ctx: Context, layout: Int, kind: Int, data: JSONObject?, list: List<Entry>, iq: Entry? = null): RemoteViews {
    val rv = RemoteViews(ctx.packageName, layout)
    val w = data?.optJSONObject("widget")
    val textC = widgetText(ctx, w)
    val accent = readableAccent(ctx, w, parseColor(w?.optString("accent", "#D9B36A"), 0xFFD9B36A.toInt()))
    val soft = softText(ctx, w, textC)
    val showCity = w?.optBoolean("showCity", true) ?: true
    val showHijri = w?.optBoolean("showHijri", true) ?: true
    val now = System.currentTimeMillis()
    val realNext = list.firstOrNull { it.t > now }
    val next = iq ?: realNext
    styleBg(ctx, rv, w, kind)
    val iconMode = w?.optString("iconStyle", "accent") ?: "accent"
    val streakObj = data?.optJSONObject("streak")
    val curStreak = streakObj?.optInt("cur", 0) ?: 0
    if (kind == 1) {
      rv.setTextViewText(R.id.streak_txt, "")
      rv.setViewVisibility(R.id.streak_txt, View.GONE)
    }
    rv.setOnClickPendingIntent(R.id.root, pagePi(ctx, kind))
    if (kind == 0) rv.setOnClickPendingIntent(R.id.city, launchIntent(ctx))
    if (kind == 1) rv.setOnClickPendingIntent(R.id.ic0, launchIntent(ctx)) else rv.setOnClickPendingIntent(R.id.wlogo, launchIntent(ctx))
    val page = if (layout == R.layout.baseera_widget_all) 0 else pageOf(ctx, kind)
    // Some launchers (Huawei) re-apply an update on top of the old view, so anything a previous page hid or showed
    // must be reset explicitly here, otherwise pages draw on top of each other.
    try {
      if (kind == 0) {
        rv.setViewVisibility(R.id.top, View.VISIBLE); rv.setViewVisibility(R.id.row, View.VISIBLE)
        rv.setViewVisibility(R.id.pg_txt, View.GONE); rv.setViewVisibility(R.id.pl_box, View.GONE)
      } else {
        rv.setViewVisibility(R.id.blk, View.VISIBLE); rv.setViewVisibility(R.id.pl_box, View.GONE)
        rv.setViewVisibility(R.id.tm0, View.VISIBLE)
      }
      rv.setViewVisibility(R.id.countdown, View.VISIBLE)
    } catch (e: Throwable) {}
    rv.setTextColor(R.id.next_label, accent)
    rv.setTextColor(R.id.countdown, textC)
    if (kind == 0) {
      rv.setOnClickPendingIntent(R.id.btn_refresh, selfPi(ctx, ACTION_REFRESH, 2))
      rv.setOnClickPendingIntent(R.id.btn_alarm, selfPi(ctx, ACTION_TOGGLE, 3))
      val enabled = data?.optBoolean("enabled", true) ?: true
      rv.setInt(R.id.btn_alarm, "setAlpha", if (enabled) 255 else 90)
      rv.setInt(R.id.btn_alarm, "setColorFilter", accent)
      rv.setInt(R.id.btn_refresh, "setColorFilter", soft)
      rv.setTextViewText(R.id.city, if (showCity) cityLabel(ctx, data) else "")
      rv.setTextColor(R.id.city, textC)
      rv.setTextColor(R.id.hijri, soft)
    } else if (kind == 2) {
      rv.setTextColor(R.id.hijri, soft)
    }
    rv.setTextColor(R.id.tm0, soft)
    if (next == null) {
      rv.setTextViewText(R.id.next_label, "افتح التطبيق للتحديث")
      rv.setViewVisibility(R.id.countdown, View.GONE)
      return rv
    }
    rv.setViewVisibility(R.id.countdown, View.VISIBLE)
    rv.setTextViewText(R.id.next_label, if (kind == 1) "${next.n} · ${hm(next.t)}" else "${next.n} خلال")
    if (kind != 1) rv.setTextViewText(R.id.hijri, if (showHijri) (realNext ?: next).hijri else "")
    val base = SystemClock.elapsedRealtime() + (next.t - now)
    rv.setChronometer(R.id.countdown, base, null, true)
    if (Build.VERSION.SDK_INT >= 24) rv.setChronometerCountDown(R.id.countdown, true)
    val icons = intArrayOf(R.drawable.baseera_ic_fajr, R.drawable.baseera_ic_sunrise, R.drawable.baseera_ic_sun, R.drawable.baseera_ic_sun, R.drawable.baseera_ic_sunset, R.drawable.baseera_ic_moon)
    if (kind == 0 && page >= 2) {
      rv.setViewVisibility(R.id.top, View.GONE)
      rv.setViewVisibility(R.id.row, View.GONE)
      if (page == 3) { playerPage(ctx, rv, 0); return rv }
      val dt = try { java.text.SimpleDateFormat("EEEE d MMMM", Locale("ar")).format(Date(now)) } catch (e: Throwable) { "" }
      val st = if (curStreak > 0) "" + curStreak + " يوم متتالي" else "ابدأ سلسلتك"
      rv.setViewVisibility(R.id.pg_txt, View.VISIBLE)
      rv.setTextViewText(R.id.pg_txt, (realNext ?: next).hijri + "\n" + dt + "\n" + st)
      rv.setTextColor(R.id.pg_txt, textC)
      return rv
    }
    if (kind != 0 && page == 5) { playerPage(ctx, rv, kind); return rv }
    if (kind != 0 && page > 0) {
      // pages: 1-2 today's times, 3 date, 4 streak (tap the widget to flip, tap the logo to open the app)
      val curDay = (realNext ?: next).day
      val dl = list.filter { it.day == curDay }
      fun tt(k: String): String = dl.firstOrNull { it.k == k }?.let { it.n + " " + hm(it.t) } ?: ""
      val sep = " · "
      var title = ""; var l1 = ""; var l2 = ""
      when (page) {
        1 -> { title = "مواقيت اليوم"; if (kind == 1) { l1 = tt("fajr") + sep + tt("sunrise"); l2 = tt("dhuhr") + sep + tt("asr") } else { l1 = tt("fajr") + "\n" + tt("sunrise") + "\n" + tt("dhuhr") } }
        2 -> { title = "مواقيت اليوم"; if (kind == 1) { l1 = tt("maghrib") + sep + tt("isha"); l2 = "" } else { l1 = tt("asr") + "\n" + tt("maghrib") + "\n" + tt("isha") } }
        3 -> { title = (realNext ?: next).hijri; l1 = try { java.text.SimpleDateFormat("EEEE d MMMM", Locale("ar")).format(Date(now)) } catch (e: Throwable) { "" }; l2 = if (showCity) cityLabel(ctx, data) else "" }
        else -> { title = "سلسلة الصلاة"; l1 = if (curStreak > 0) "" + curStreak + " يوم متتالي" else "ابدأ سلسلتك"; l2 = "" }
      }
      rv.setTextViewText(R.id.next_label, title)
      rv.setViewVisibility(R.id.countdown, View.GONE)
      rv.setTextViewText(R.id.tm0, l1)
      if (kind == 1) { rv.setTextViewText(R.id.streak_txt, l2); rv.setTextColor(R.id.streak_txt, soft); rv.setViewVisibility(R.id.streak_txt, if (l2.isEmpty()) View.GONE else View.VISIBLE) } else rv.setTextViewText(R.id.hijri, "")
      rv.setTextColor(R.id.tm0, textC)
      rv.setImageViewResource(R.id.ic0, R.drawable.baseera_ic_notif)
      rv.setInt(R.id.ic0, "setColorFilter", if (iconMode == "text") textC else accent)
      rv.setViewVisibility(R.id.ic0, if (iconMode == "none") View.GONE else View.VISIBLE)
      return rv
    }
    if (kind == 0 && page == 1) {
      val days = list.map { it.day }.distinct()
      val nd = days.getOrNull(days.indexOf((realNext ?: next).day) + 1)
      val dayN = list.filter { it.day == nd }
      rv.setTextViewText(R.id.next_label, "مواقيت غدًا")
      rv.setViewVisibility(R.id.countdown, View.GONE)
      rv.setTextViewText(R.id.hijri, if (showHijri) (dayN.firstOrNull()?.hijri ?: "") else "")
      val nmI = intArrayOf(R.id.nm0, R.id.nm1, R.id.nm2, R.id.nm3, R.id.nm4, R.id.nm5)
      val tmI = intArrayOf(R.id.tm0, R.id.tm1, R.id.tm2, R.id.tm3, R.id.tm4, R.id.tm5)
      val icI = intArrayOf(R.id.ic0, R.id.ic1, R.id.ic2, R.id.ic3, R.id.ic4, R.id.ic5)
      val coI = intArrayOf(R.id.col0, R.id.col1, R.id.col2, R.id.col3, R.id.col4, R.id.col5)
      for (i in 0 until 6) {
        val e = dayN.firstOrNull { it.k == KEYS[i] }
        rv.setTextViewText(nmI[i], e?.n ?: ""); rv.setTextViewText(tmI[i], if (e != null) hm(e.t) else "")
        rv.setTextColor(nmI[i], soft); rv.setTextColor(tmI[i], textC)
        rv.setImageViewResource(icI[i], icons[i]); rv.setInt(icI[i], "setColorFilter", if (iconMode == "text") textC else accent)
        rv.setViewVisibility(icI[i], if (iconMode == "none") View.GONE else View.VISIBLE)
        rv.setInt(coI[i], "setBackgroundResource", 0)
      }
      return rv
    }
    if (kind != 0) {
      if (kind == 1) rv.setViewVisibility(R.id.tm0, View.GONE) else rv.setTextViewText(R.id.tm0, "الساعة ${hm(next.t)}")
      rv.setImageViewResource(R.id.ic0, if (kind == 1) R.drawable.baseera_ic_notif else icons[if (iq != null) 5 else KEYS.indexOf(next.k).coerceAtLeast(0)])
      rv.setInt(R.id.ic0, "setColorFilter", if (iconMode == "text") textC else accent)
      rv.setViewVisibility(R.id.ic0, if (iconMode == "none") View.GONE else View.VISIBLE)
      return rv
    }
    val day = list.filter { it.day == (realNext ?: next).day }
    val nmIds = intArrayOf(R.id.nm0, R.id.nm1, R.id.nm2, R.id.nm3, R.id.nm4, R.id.nm5)
    val tmIds = intArrayOf(R.id.tm0, R.id.tm1, R.id.tm2, R.id.tm3, R.id.tm4, R.id.tm5)
    val icIds = intArrayOf(R.id.ic0, R.id.ic1, R.id.ic2, R.id.ic3, R.id.ic4, R.id.ic5)
    val colIds = intArrayOf(R.id.col0, R.id.col1, R.id.col2, R.id.col3, R.id.col4, R.id.col5)
    for (i in 0 until 6) {
      val e = day.firstOrNull { it.k == KEYS[i] }
      rv.setTextViewText(nmIds[i], e?.n ?: "")
      rv.setTextViewText(tmIds[i], if (e != null) hm(e.t) else "")
      rv.setTextColor(nmIds[i], soft)
      rv.setTextColor(tmIds[i], textC)
      rv.setImageViewResource(icIds[i], icons[i])
      rv.setInt(icIds[i], "setColorFilter", if (iconMode == "text") textC else if (e != null && realNext != null && e.k == realNext.k) accent else textC)
      rv.setViewVisibility(icIds[i], if (iconMode == "none") View.GONE else View.VISIBLE)
      rv.setInt(colIds[i], "setBackgroundResource", if (e != null && realNext != null && e.k == realNext.k) R.drawable.baseera_active_bg else 0)
    }
    return rv
  }

  fun updateWidgets(ctx: Context, data: JSONObject?, list: List<Entry>, iq: Entry? = null) {
    val mgr = AppWidgetManager.getInstance(ctx)
    val defs = listOf(
      Triple(PrayerWidgetProvider::class.java, R.layout.baseera_widget, 0),
      Triple(CompactWidgetProvider::class.java, R.layout.baseera_widget_compact, 1),
      Triple(MiniWidgetProvider::class.java, R.layout.baseera_widget_mini, 2),
      Triple(AllWidgetProvider::class.java, R.layout.baseera_widget_all, 0),
    )
    for ((cls, layout, kind) in defs) {
      // A provider that is no longer in the manifest has no ids and must not throw here.
      val ids = try { mgr.getAppWidgetIds(ComponentName(ctx, cls)) } catch (e: Throwable) { IntArray(0) }
      if (ids.isEmpty()) continue
      val rv = render(ctx, layout, kind, data, list, iq)
      if (cls == AllWidgetProvider::class.java) ExtraWidgets.fillAll(ctx, rv)
      for (id in ids) { try { mgr.updateAppWidget(id, rv) } catch (e: Throwable) {} }
    }
  }

  private fun prayerKey(ar: String): String? = when (ar.trim()) {
    "الفجر" -> "fajr"; "الظهر" -> "dhuhr"; "العصر" -> "asr"; "المغرب" -> "maghrib"; "العشاء" -> "isha"; else -> null
  }

  /** Records "I prayed" from the lock screen. The app merges these into its prayer log the next time it runs. */
  fun markDone(ctx: Context, prayer: String) {
    val k = prayerKey(prayer) ?: return
    val cal = java.util.Calendar.getInstance()
    if (k == "isha" && cal.get(java.util.Calendar.HOUR_OF_DAY) < 5) cal.add(java.util.Calendar.DAY_OF_YEAR, -1)
    val key = "" + cal.get(java.util.Calendar.YEAR) + "-" + (cal.get(java.util.Calendar.MONTH) + 1) + "-" + cal.get(java.util.Calendar.DAY_OF_MONTH) + "-" + k
    val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    val set = HashSet<String>(prefs.getStringSet("pendingDone", emptySet()) ?: emptySet())
    set.add(key)
    prefs.edit().putStringSet("pendingDone", set).commit()
    cancelLock(ctx, prayer)
  }

  fun takePendingDone(ctx: Context): String {
    val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    val set = prefs.getStringSet("pendingDone", emptySet()) ?: emptySet()
    val arr = org.json.JSONArray()
    set.forEach { arr.put(it) }
    if (set.isNotEmpty()) prefs.edit().remove("pendingDone").commit()
    return arr.toString()
  }

  fun launchApp(ctx: Context) {
    try {
      val i = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: return
      i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      ctx.startActivity(i)
    } catch (e: Throwable) {}
  }

  /** Re-render notification + widget and arm the next alarm. */
  fun refresh(ctx: Context) {
    val data = load(ctx)
    if (data == null) { updateWidgets(ctx, null, emptyList()); return }
    val list = entries(data)
    val enabled = data.optBoolean("enabled", true)
    val nowMs = System.currentTimeMillis()
    val next = list.firstOrNull { it.t > nowMs }
    val iq = try { iqamaEntry(data, nowMs) } catch (e: Throwable) { null }
    updateStatus(ctx, if (data.optBoolean("statusNotif", true)) (iq ?: next) else null, data, list)
    updateWidgets(ctx, data, list, iq)
    scheduleNext(ctx, list, events(data), data)
    restoreLock(ctx)
    // weather: background, throttled to one request per 30 min, and a no-op when the reading is fresh
    try { Weather.refresh(ctx, data.optDouble("lat", Double.NaN), data.optDouble("lon", Double.NaN)) } catch (e: Throwable) {}
    try { ExtraWidgets.updateAll(ctx) } catch (e: Throwable) {}
  }
}
