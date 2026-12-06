package expo.modules.baseeraprayer

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class PrayerReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent) {
    try { handle(context, intent) } catch (t: Throwable) { try { Core.refresh(context) } catch (e: Throwable) {} }
  }

  private fun handle(context: Context, intent: Intent) {
    if (intent.action == Core.ACTION_DL_CANCEL) { Core.dlCancel = true; Core.downloadClear(context); return }
    if (intent.action == Core.ACTION_OPEN) {
      Core.openRoute(context, intent.getStringExtra("route") ?: "")
      return
    }
    val data = Core.load(context)
    when (intent.action) {
      Core.ACTION_ALARM -> {
        if (data != null && data.optBoolean("enabled", true)) {
          val now = System.currentTimeMillis()
          // fire every event that is due now (within the last 3 minutes)
          // the streak nudge is pointless once the whole day is marked: drop it at fire time, not at schedule time
          val st = data.optJSONObject("streak")
          val cal = java.util.Calendar.getInstance()
          val todayKey = "" + cal.get(java.util.Calendar.YEAR) + "-" + (cal.get(java.util.Calendar.MONTH) + 1) + "-" + cal.get(java.util.Calendar.DAY_OF_MONTH)
          val doneToday = if (st != null && st.optString("day") == todayKey) st.optInt("done", 0) else 0
          // the streak nudge and the "did you pray yet" nudges are pointless once the whole day is marked
          val dayDone = doneToday >= 5
          val due = Core.events(data).filter { it.t <= now + 1000 && it.t > now - 180000 && !(dayDone && (it.title.contains("سلسلتك") || it.title.startsWith("هل صلّيت"))) }
          val fp = context.getSharedPreferences(Core.PREFS, Context.MODE_PRIVATE)
          val seen = HashSet<String>(fp.getStringSet("firedKeys", emptySet()) ?: emptySet())
          due.forEach {
            val key = "" + it.t + "|" + it.title.hashCode()
            if (seen.add(key)) Core.postEvent(context, it)
          }
          if (seen.size > 60) { val keep = seen.sortedBy { k -> k.substringBefore("|").toLongOrNull() ?: 0L }.takeLast(40); seen.clear(); seen.addAll(keep) }
          fp.edit().putStringSet("firedKeys", seen).apply()
          try { Core.fireDueDhikr(context, data) } catch (e: Throwable) {}
          if (data.optBoolean("lock", false)) {
            val hit = Core.events(data).filter { it.t <= now + 1000 && it.t > now - 20 * 60000L && it.title.startsWith("حان الآن موعد صلاة") }.maxByOrNull { it.t }
            if (hit != null) {
              val prayer = hit.title.replace("حان الآن موعد صلاة", "").trim()
              val prefs = context.getSharedPreferences(Core.PREFS, Context.MODE_PRIVATE)
              val dayKey = "lock-" + (hit.t / 86400000L) + "-" + prayer
              if (!prefs.getBoolean(dayKey, false) && !Core.lockIsOff(context, prayer)) {
                prefs.edit().putBoolean(dayKey, true).apply()
                if (hit.iqama > 0) Core.scheduleLockAt(context, prayer, hit.t + hit.iqama * 60000L)
                else LockOverlay.show(context, prayer)
              }
            }
          }
        }
      }
      Core.ACTION_IQAMA_SND -> {
        val prayer = intent.getStringExtra("prayer") ?: ""
        try { AdhanService.start(context, "إقامة صلاة $prayer", "قد قامت الصلاة", "iqama_1", 0L) } catch (e: Throwable) {}
      }
      Core.ACTION_LOCK -> {
        val prayer = intent.getStringExtra("prayer") ?: ""
        try { context.getSharedPreferences(Core.PREFS, Context.MODE_PRIVATE).edit().remove("pendLockPrayer").remove("pendLockAt").commit() } catch (e: Throwable) {}
        if (prayer.isNotEmpty() && data != null && data.optBoolean("lock", false) && !Core.lockIsOff(context, prayer)) LockOverlay.show(context, prayer)
      }
      Core.ACTION_PRAYED -> {
        val prayer = intent.getStringExtra("prayer") ?: ""
        if (prayer.isNotEmpty()) {
          Core.markDone(context, prayer)
          try { (context.getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager).cancel(Core.IQAMA_ID) } catch (e: Throwable) {}
        }
      }
      Core.ACTION_PAGE -> { Core.nextPage(context, intent.getIntExtra("kind", 0)) }
      Core.ACTION_TOGGLE -> {
        if (data != null) {
          data.put("enabled", !data.optBoolean("enabled", true))
          Core.save(context, data.toString())
        }
      }
    }
    Core.refresh(context)
  }
}

class BootReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent) {
    Core.refresh(context)
  }
}

class PrayerWidgetProvider : android.appwidget.AppWidgetProvider() {
  override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
    Core.refresh(context)
  }
  override fun onEnabled(context: Context) {
    Core.refresh(context)
  }
}

class CompactWidgetProvider : android.appwidget.AppWidgetProvider() {
  override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) { Core.refresh(context) }
  override fun onEnabled(context: Context) { Core.refresh(context) }
}

class MiniWidgetProvider : android.appwidget.AppWidgetProvider() {
  override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) { Core.refresh(context) }
  override fun onEnabled(context: Context) { Core.refresh(context) }
}
