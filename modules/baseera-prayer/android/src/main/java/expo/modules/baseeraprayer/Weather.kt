package expo.modules.baseeraprayer

import android.content.Context
import android.util.Log
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.Locale
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Current conditions for the city already saved in the app, from Open-Meteo (free, no key, no account).
 *
 * The widget never waits for the network: [cached] hands back the last stored reading and the card draws that.
 * [refresh] is fire-and-forget, throttled to one request per [MIN_GAP_MS], and silently keeps the old value
 * when the phone is offline or the answer is unusable. Nothing here can block a widget draw.
 *
 * Data: Open-Meteo.com, CC BY 4.0. The free endpoint is for non-commercial use only (see
 * LICENSES/Open-Meteo-CC-BY-4.0.txt).
 */
object Weather {
  private const val TAG = "BaseeraWeather"
  private const val PREFS = "baseera_weather"
  /** Never ask the service more often than this, however often the cards redraw. */
  private const val MIN_GAP_MS = 30L * 60 * 1000
  /** A reading older than this is not shown at all: a stale temperature is worse than none. */
  private const val SHOW_MS = 6L * 60 * 60 * 1000
  private const val ENDPOINT = "https://api.open-meteo.com/v1/forecast"

  private val busy = AtomicBoolean(false)
  private val pool = Executors.newSingleThreadExecutor()

  class Reading(val temp: Int, val code: Int, val at: Long)

  /** The last reading, or null when there is none or it is too old to be honest. Cheap: shared prefs only. */
  fun cached(ctx: Context): Reading? = try {
    val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    val at = sp.getLong("at", 0L)
    if (at <= 0L || System.currentTimeMillis() - at > SHOW_MS) null
    else Reading(sp.getInt("temp", 0), sp.getInt("code", -1), at)
  } catch (e: Throwable) { null }

  /** Ask for a fresh reading in the background. Returns at once, always. */
  fun refresh(ctx: Context, lat: Double, lon: Double) {
    if (lat.isNaN() || lon.isNaN()) return
    val app = ctx.applicationContext ?: ctx
    val sp = try { app.getSharedPreferences(PREFS, Context.MODE_PRIVATE) } catch (e: Throwable) { return }
    val now = System.currentTimeMillis()
    val tried = sp.getLong("tried", 0L)
    if (tried > 0 && now - tried < MIN_GAP_MS) return
    if (!busy.compareAndSet(false, true)) return
    try { sp.edit().putLong("tried", now).apply() } catch (e: Throwable) {}
    try {
      pool.execute {
        try { fetch(app, lat, lon) } catch (e: Throwable) { Log.w(TAG, "weather refresh failed", e) } finally { busy.set(false) }
      }
    } catch (e: Throwable) { busy.set(false) }
  }

  private fun fetch(ctx: Context, lat: Double, lon: Double) {
    val url = URL(ENDPOINT + "?latitude=" + String.format(Locale.US, "%.3f", lat) +
      "&longitude=" + String.format(Locale.US, "%.3f", lon) +
      "&current=temperature_2m,weather_code&timezone=auto")
    val c = url.openConnection() as HttpURLConnection
    val body = try {
      c.connectTimeout = 6000
      c.readTimeout = 6000
      c.setRequestProperty("User-Agent", "Baseera-Android")
      c.inputStream.bufferedReader().use { it.readText() }
    } finally { try { c.disconnect() } catch (e: Throwable) {} }
    val cur = JSONObject(body).optJSONObject("current") ?: return
    val t = cur.optDouble("temperature_2m", Double.NaN)
    if (t.isNaN()) return
    val code = cur.optInt("weather_code", -1)
    ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
      .putInt("temp", Math.round(t).toInt()).putInt("code", code)
      .putLong("at", System.currentTimeMillis()).apply()
    // redraw so the new reading shows without waiting for the next alarm
    try { ExtraWidgets.updateAll(ctx) } catch (e: Throwable) {}
  }

  /** WMO weather code -> a small original vector glyph, same style as the prayer icons. */
  fun icon(code: Int): Int {
    val night = try {
      val h = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY); h < 6 || h >= 18
    } catch (e: Throwable) { false }
    return when (code) {
      0 -> if (night) R.drawable.ic_wx_moon else R.drawable.ic_wx_sun
      1, 2 -> if (night) R.drawable.ic_wx_partly_night else R.drawable.ic_wx_partly
      3 -> R.drawable.ic_wx_cloud
      45, 48 -> R.drawable.ic_wx_fog
      51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82 -> R.drawable.ic_wx_rain
      71, 73, 75, 77, 85, 86 -> R.drawable.ic_wx_snow
      95, 96, 99 -> R.drawable.ic_wx_thunder
      else -> if (night) R.drawable.ic_wx_moon else R.drawable.ic_wx_sun
    }
  }
}
