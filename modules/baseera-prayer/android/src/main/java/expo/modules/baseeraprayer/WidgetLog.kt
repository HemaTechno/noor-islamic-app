package expo.modules.baseeraprayer

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * Widget diagnostics. Every draw that throws is kept here, newest first, with its exception, and the
 * time each widget last drew fine. When the launcher shows "Problem loading widget" it leaves no trace
 * of its own, so this is what tells us whether our code ran at all.
 */
object WidgetLog {
  private const val PREFS = "baseera_widget_log"
  private const val FAILS = "fails"
  private const val OKS = "oks"
  private const val MAX = 80

  fun fail(ctx: Context, tag: String, e: Throwable, w: Int = 0, h: Int = 0) {
    try {
      val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      val arr = try { JSONArray(sp.getString(FAILS, "[]") ?: "[]") } catch (t: Throwable) { JSONArray() }
      val o = JSONObject()
      o.put("t", System.currentTimeMillis())
      o.put("tag", tag)
      o.put("w", w)
      o.put("h", h)
      o.put("err", e.javaClass.simpleName + (if (e.message.isNullOrBlank()) "" else ": " + e.message))
      val next = JSONArray()
      next.put(o)
      val keep = minOf(arr.length(), MAX - 1)
      for (i in 0 until keep) next.put(arr.get(i))
      sp.edit().putString(FAILS, next.toString()).apply()
    } catch (t: Throwable) {}
  }

  fun ok(ctx: Context, tag: String, w: Int = 0, h: Int = 0) {
    try {
      val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      val o = try { JSONObject(sp.getString(OKS, "{}") ?: "{}") } catch (t: Throwable) { JSONObject() }
      val v = JSONObject()
      v.put("t", System.currentTimeMillis())
      v.put("w", w)
      v.put("h", h)
      o.put(tag, v)
      sp.edit().putString(OKS, o.toString()).apply()
    } catch (t: Throwable) {}
  }

  /** {"fails":[...],"oks":{...}} as text, for the in-app screen. */
  fun read(ctx: Context): String {
    return try {
      val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      val out = JSONObject()
      out.put("fails", try { JSONArray(sp.getString(FAILS, "[]") ?: "[]") } catch (t: Throwable) { JSONArray() })
      out.put("oks", try { JSONObject(sp.getString(OKS, "{}") ?: "{}") } catch (t: Throwable) { JSONObject() })
      out.toString()
    } catch (t: Throwable) { "{\"fails\":[],\"oks\":{}}" }
  }

  fun clear(ctx: Context) {
    try { ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear().apply() } catch (t: Throwable) {}
  }
}
