package expo.modules.baseeraprayer

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews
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

  fun updateAll(ctx: Context) {
    try { quran(ctx) } catch (e: Throwable) {}
    try { ayah(ctx) } catch (e: Throwable) {}
    try { dhikr(ctx) } catch (e: Throwable) {}
    try { streak(ctx) } catch (e: Throwable) {}
  }

  fun svc(ctx: Context, action: String, code: Int): PendingIntent {
    val i = Intent(ctx, QuranMediaService::class.java).setAction(action)
    return if (Build.VERSION.SDK_INT >= 26) PendingIntent.getForegroundService(ctx, 8100 + code, i, flags()) else PendingIntent.getService(ctx, 8100 + code, i, flags())
  }

  fun lastList(ctx: Context): Pair<List<QuranMedia.Track>, Int> {
    val sp = ctx.getSharedPreferences("baseera_quran_last", Context.MODE_PRIVATE)
    return Pair(QuranMedia.readTracks(sp.getString("payload", "") ?: ""), sp.getInt("index", 0))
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
    rv.setTextViewText(R.id.q_title, t?.title ?: "تلاوة القرآن")
    rv.setTextViewText(R.id.q_artist, t?.artist ?: "اختر سورة من التطبيق")
    val n1 = tracks.getOrNull(idx + 1)?.title
    val n2 = tracks.getOrNull(idx + 2)?.title
    rv.setTextViewText(R.id.q_queue, if (n1 == null) "" else "التالي: " + n1 + (if (n2 != null) " · " + n2 else ""))
    rv.setImageViewResource(R.id.q_play, if (QuranMedia.playing) R.drawable.baseera_mi_pause else R.drawable.baseera_mi_play)
    rv.setInt(R.id.q_play, "setColorFilter", 0xFF06231C.toInt())
    rv.setOnClickPendingIntent(R.id.q_prev, svc(ctx, QuranMediaService.ACTION_PREV, 1))
    rv.setOnClickPendingIntent(R.id.q_play, svc(ctx, QuranMediaService.ACTION_TOGGLE, 2))
    rv.setOnClickPendingIntent(R.id.q_next, svc(ctx, QuranMediaService.ACTION_NEXT, 3))
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv)
  }

  private fun dayOfYear(): Int = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)

  fun ayah(ctx: Context) {
    val all = ids(ctx, AyahWidgetProvider::class.java)
    if (all.isEmpty()) return
    val p = AdhanVerses.forPrayer(AYAH_KEYS[dayOfYear() % AYAH_KEYS.size])
    val rv = RemoteViews(ctx.packageName, R.layout.baseera_w_ayah)
    rv.setTextViewText(R.id.a_text, p.first)
    rv.setTextViewText(R.id.a_ref, p.second)
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv)
  }

  fun dhikr(ctx: Context, advance: Boolean = false) {
    val all = ids(ctx, DhikrWidgetProvider::class.java)
    if (all.isEmpty()) return
    val sp = ctx.getSharedPreferences("baseera_dhikr_w", Context.MODE_PRIVATE)
    var i = sp.getInt("i", dayOfYear() % DHIKR.size)
    if (advance) { i = (i + 1) % DHIKR.size; sp.edit().putInt("i", i).apply() }
    val rv = RemoteViews(ctx.packageName, R.layout.baseera_w_dhikr)
    rv.setTextViewText(R.id.d_text, DHIKR[i % DHIKR.size])
    val nx = PendingIntent.getBroadcast(ctx, 8200, Intent(ctx, DhikrWidgetProvider::class.java).setAction(ACTION_DHIKR_NEXT), flags())
    rv.setOnClickPendingIntent(R.id.d_next, nx)
    rv.setOnClickPendingIntent(R.id.d_text, Core.launchIntent(ctx))
    AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv)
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
    rv.setTextViewText(R.id.s_num, cur.toString())
    rv.setTextViewText(R.id.s_lbl, if (cur > 0) "يوم متتالي" else "ابدأ سلسلتك")
    rv.setTextViewText(R.id.s_sub, "اليوم " + ar(doneToday) + " من ٥" + (if (best > 0) " · الأفضل " + ar(best) else ""))
    rv.setOnClickPendingIntent(R.id.root, Core.launchIntent(ctx))
    AppWidgetManager.getInstance(ctx).updateAppWidget(all, rv)
  }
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
