package com.hematechno.baseera

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * ودجت بصيرة — مبني من الأول.
 *
 * مزوّد جديد باسم جديد (`BaseeraWidget`) وتخطيط جديد (`widget_bp`)، ومفيش أي حاجة مشتركة مع
 * الودجتات القديمة: لا نفس الـcomponent ولا نفس الـRemoteViews. السبب إن الشاشة الرئيسية عند
 * المستخدم ممكن تكون ماسكة نسخة قديمة من المزوّد القديم، فمزوّد جديد بيتجاوز ده من الأول.
 *
 * البيانات من نفس المخزن اللي التطبيق بيكتب فيه المواقيت (`WidgetData.read`)، مفيش بلوب تاني.
 * ومفيش Chronometer: النص بنكتبه إحنا بأرقام عربية، وبيتحدّث على منبّه كل دقيقة وعلى كل مرة
 * التطبيق بيكتب مواقيت جديدة.
 */
class BaseeraWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        val rv = try {
            BaseeraWidgetBuild.build(context)
        } catch (e: Throwable) {
            BaseeraWidgetBuild.note(context, "onUpdate", e)
            BaseeraWidgetBuild.empty(context)
        }
        try {
            mgr.updateAppWidget(ids, rv)
        } catch (e: Throwable) {
            BaseeraWidgetBuild.note(context, "updateAppWidget", e)
        }
        BaseeraWidgetBuild.armMinute(context)
    }
}

object BaseeraWidgetBuild {

    fun build(ctx: Context): RemoteViews {
        val d = WidgetData.read(ctx)
        val rv = RemoteViews(ctx.packageName, R.layout.widget_bp)
        val now = System.currentTimeMillis()
        val next = WidgetData.nextNow(d)
        val key = next?.first ?: d?.optString("next", "") ?: ""
        val at = next?.second ?: (d?.optLong("nextAt", 0L) ?: 0L)
        val name = WidgetData.label(key)
        val timeText = next?.third?.takeIf { it.isNotEmpty() }
            ?: d?.optString("nextTime", "").orEmpty()
        rv.setTextViewText(
            R.id.bp_next_label,
            if (timeText.isEmpty()) name else "$name · $timeText"
        )
        rv.setTextViewText(R.id.bp_count, countText(at, now))
        rv.setTextViewText(R.id.bp_after, afterLine(d, key))
        rv.setOnClickPendingIntent(R.id.bp_root, open(ctx))
        return rv
    }

    fun empty(ctx: Context): RemoteViews = RemoteViews(ctx.packageName, R.layout.widget_bp)

    /** العدّاد: «دلوقتي» تحت الدقيقة، وبعدها ساعات:دقايق بأرقام عربية. */
    fun countText(at: Long, now: Long): String {
        if (at <= 0L) return "—"
        val left = at - now
        if (left <= 60_000L) return "دلوقتي"
        val h = left / 3_600_000L
        val m = (left % 3_600_000L) / 60_000L
        return WidgetData.ar("$h:${m.toString().padStart(2, '0')}")
    }

    /** الصلاة اللي بعد الجاية، سطر صغير تحت: «المغرب ٤:٥٨ م». */
    fun afterLine(d: JSONObject?, key: String): String {
        if (key.isEmpty()) return ""
        var seen = false
        for (table in arrayOf("timesMs", "timesTomorrow")) {
            val t = d?.optJSONObject(table) ?: continue
            val rows = ArrayList<Pair<String, Pair<Long, String>>>()
            val it = t.keys()
            while (it.hasNext()) {
                val k = it.next()
                val o = t.optJSONObject(k) ?: continue
                val ms = o.optLong("ms", 0L)
                if (ms > 0L) rows.add(k to (ms to o.optString("label", "")))
            }
            rows.sortBy { it.second.first }
            for ((k, v) in rows) {
                if (!seen) {
                    if (k == key) seen = true
                    continue
                }
                val label = v.second.ifEmpty { WidgetData.clockHm(v.first) }
                return WidgetData.label(k) + " " + label
            }
        }
        return ""
    }

    fun armMinute(ctx: Context) {
        try {
            WidgetTick.armMinute(ctx)
        } catch (_: Throwable) {
        }
    }

    fun note(ctx: Context, where: String, e: Throwable) {
        try {
            ctx.getSharedPreferences("baseera_widget", Context.MODE_PRIVATE).edit()
                .putString("last_error", "$where: ${e.javaClass.simpleName}: ${e.message.orEmpty().take(160)}")
                .putLong("last_error_at", System.currentTimeMillis())
                .apply()
        } catch (_: Throwable) {
        }
    }

    private fun open(ctx: Context): PendingIntent = PendingIntent.getActivity(
        ctx,
        0,
        Intent(ctx, MainActivity::class.java),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
    )
}
