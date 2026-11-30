package expo.modules.baseeraprayer

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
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
  const val ACTION_REFRESH = "expo.modules.baseeraprayer.REFRESH"
  const val ACTION_TOGGLE = "expo.modules.baseeraprayer.TOGGLE"
  const val STATUS_CHANNEL = "baseera_next_prayer"
  const val STATUS_ID = 7001
  const val ALERT_BASE_ID = 7100
  val KEYS = listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")

  class Entry(val k: String, val n: String, val t: Long, val alert: Boolean, val day: String, val hijri: String)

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

  fun launchIntent(ctx: Context): PendingIntent {
    val i = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
    return PendingIntent.getActivity(ctx, 0, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
  }

  fun hm(t: Long): String = SimpleDateFormat("h:mm", Locale.US).format(Date(t))

  fun canExact(ctx: Context): Boolean {
    if (Build.VERSION.SDK_INT < 31) return true
    return (ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()
  }

  fun alarmIntent(ctx: Context): PendingIntent {
    val i = Intent(ctx, PrayerReceiver::class.java).setAction(ACTION_ALARM)
    return PendingIntent.getBroadcast(ctx, 1, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
  }

  fun scheduleNext(ctx: Context, list: List<Entry>) {
    val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    val pi = alarmIntent(ctx)
    am.cancel(pi)
    val next = list.firstOrNull { it.t > System.currentTimeMillis() + 500 } ?: return
    try {
      if (canExact(ctx)) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.t, pi)
      else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.t, pi)
    } catch (e: SecurityException) {
      am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.t, pi)
    }
  }

  fun alertChannel(ctx: Context, sound: String): String {
    val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    val id = "baseera_alert_$sound"
    if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(id) == null) {
      val ch = NotificationChannel(id, "مواقيت الصلاة ($sound)", NotificationManager.IMPORTANCE_HIGH)
      val rid = ctx.resources.getIdentifier(sound, "raw", ctx.packageName)
      if (rid != 0 && sound != "default") {
        ch.setSound(
          Uri.parse("android.resource://${ctx.packageName}/$rid"),
          AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
        )
      }
      ch.enableVibration(true)
      ch.vibrationPattern = longArrayOf(0, 400, 200, 400)
      ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
      nm.createNotificationChannel(ch)
    }
    return id
  }

  fun postAlert(ctx: Context, e: Entry, sound: String) {
    val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    val ch = alertChannel(ctx, sound)
    val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, ch) else Notification.Builder(ctx)
    b.setSmallIcon(R.drawable.baseera_ic_moon)
      .setContentTitle("حان الآن موعد صلاة ${e.n}")
      .setContentText("حيّ على الصلاة")
      .setContentIntent(launchIntent(ctx))
      .setAutoCancel(true)
      .setCategory(Notification.CATEGORY_ALARM)
      .setVisibility(Notification.VISIBILITY_PUBLIC)
    if (Build.VERSION.SDK_INT < 26) {
      b.setPriority(Notification.PRIORITY_MAX)
      val rid = ctx.resources.getIdentifier(sound, "raw", ctx.packageName)
      if (rid != 0 && sound != "default") b.setSound(Uri.parse("android.resource://${ctx.packageName}/$rid"))
    }
    nm.notify(ALERT_BASE_ID + KEYS.indexOf(e.k), b.build())
  }

  fun updateStatus(ctx: Context, next: Entry?) {
    val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    if (next == null) { nm.cancel(STATUS_ID); return }
    if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(STATUS_CHANNEL) == null) {
      val ch = NotificationChannel(STATUS_CHANNEL, "الصلاة القادمة", NotificationManager.IMPORTANCE_LOW)
      ch.setShowBadge(false)
      ch.setSound(null, null)
      nm.createNotificationChannel(ch)
    }
    val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, STATUS_CHANNEL) else Notification.Builder(ctx)
    b.setSmallIcon(R.drawable.baseera_ic_moon)
      .setContentTitle("${next.n} خلال")
      .setContentText("الساعة ${hm(next.t)}")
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

  private fun selfPi(ctx: Context, action: String, code: Int): PendingIntent {
    val i = Intent(ctx, PrayerReceiver::class.java).setAction(action)
    return PendingIntent.getBroadcast(ctx, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
  }

  fun updateWidgets(ctx: Context, data: JSONObject?, list: List<Entry>) {
    val mgr = AppWidgetManager.getInstance(ctx)
    val ids = mgr.getAppWidgetIds(ComponentName(ctx, PrayerWidgetProvider::class.java))
    if (ids.isEmpty()) return
    val rv = RemoteViews(ctx.packageName, R.layout.baseera_widget)
    val now = System.currentTimeMillis()
    val next = list.firstOrNull { it.t > now }
    rv.setOnClickPendingIntent(R.id.root, launchIntent(ctx))
    rv.setOnClickPendingIntent(R.id.btn_refresh, selfPi(ctx, ACTION_REFRESH, 2))
    rv.setOnClickPendingIntent(R.id.btn_alarm, selfPi(ctx, ACTION_TOGGLE, 3))
    val enabled = data?.optBoolean("enabled", true) ?: true
    rv.setInt(R.id.btn_alarm, "setAlpha", if (enabled) 255 else 90)
    rv.setTextViewText(R.id.city, data?.optString("city", "") ?: "")
    if (next == null) {
      rv.setTextViewText(R.id.next_label, "افتح التطبيق للتحديث")
      rv.setTextViewText(R.id.hijri, "")
      rv.setViewVisibility(R.id.countdown, View.GONE)
    } else {
      rv.setViewVisibility(R.id.countdown, View.VISIBLE)
      rv.setTextViewText(R.id.next_label, "${next.n} خلال")
      rv.setTextViewText(R.id.hijri, next.hijri)
      val base = SystemClock.elapsedRealtime() + (next.t - now)
      rv.setChronometer(R.id.countdown, base, null, true)
      if (Build.VERSION.SDK_INT >= 24) rv.setChronometerCountDown(R.id.countdown, true)
      val day = list.filter { it.day == next.day }
      val nmIds = intArrayOf(R.id.nm0, R.id.nm1, R.id.nm2, R.id.nm3, R.id.nm4, R.id.nm5)
      val tmIds = intArrayOf(R.id.tm0, R.id.tm1, R.id.tm2, R.id.tm3, R.id.tm4, R.id.tm5)
      val icIds = intArrayOf(R.id.ic0, R.id.ic1, R.id.ic2, R.id.ic3, R.id.ic4, R.id.ic5)
      val colIds = intArrayOf(R.id.col0, R.id.col1, R.id.col2, R.id.col3, R.id.col4, R.id.col5)
      val icons = intArrayOf(R.drawable.baseera_ic_fajr, R.drawable.baseera_ic_sunrise, R.drawable.baseera_ic_sun, R.drawable.baseera_ic_sun, R.drawable.baseera_ic_sunset, R.drawable.baseera_ic_moon)
      for (i in 0 until 6) {
        val e = day.firstOrNull { it.k == KEYS[i] }
        rv.setTextViewText(nmIds[i], e?.n ?: "")
        rv.setTextViewText(tmIds[i], if (e != null) hm(e.t) else "")
        rv.setImageViewResource(icIds[i], icons[i])
        rv.setInt(colIds[i], "setBackgroundResource", if (e != null && e.k == next.k) R.drawable.baseera_active_bg else 0)
      }
    }
    for (id in ids) mgr.updateAppWidget(id, rv)
  }

  /** Re-render notification + widget and arm the next alarm. */
  fun refresh(ctx: Context) {
    val data = load(ctx)
    if (data == null) { updateWidgets(ctx, null, emptyList()); return }
    val list = entries(data)
    val enabled = data.optBoolean("enabled", true)
    val next = list.firstOrNull { it.t > System.currentTimeMillis() }
    updateStatus(ctx, if (enabled || true) next else null)
    updateWidgets(ctx, data, list)
    scheduleNext(ctx, list)
  }
}
