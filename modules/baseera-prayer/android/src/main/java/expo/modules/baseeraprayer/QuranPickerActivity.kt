package expo.modules.baseeraprayer

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.BaseAdapter
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ListView
import android.widget.TextView

/**
 * The reciter and surah chooser behind the lock-screen and notification buttons.
 * It is a plain activity with no React Native in it, so it works while the app is closed,
 * and it starts playback through the media service.
 */
class QuranPickerActivity : Activity() {
  private val prefs by lazy { getSharedPreferences("baseera_quran_last", Context.MODE_PRIVATE) }
  private var reciter = ""
  private lateinit var list: ListView
  private lateinit var sub: TextView
  private lateinit var chips: LinearLayout
  private val adapter = SurahAdapter()

  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    reciter = prefs.getString("reciter", null) ?: QuranCatalog.RECITERS[0].id
    val root = LinearLayout(this)
    root.orientation = LinearLayout.VERTICAL
    root.layoutDirection = View.LAYOUT_DIRECTION_RTL
    root.setBackgroundColor(Color.parseColor("#08100F"))
    root.setPadding(dp(16), dp(28), dp(16), dp(8))

    val title = TextView(this)
    title.text = "القرآن الكريم"
    title.setTextColor(Color.parseColor("#F7F5EC"))
    title.textSize = 21f
    title.setTypeface(null, Typeface.BOLD)
    title.gravity = Gravity.CENTER
    root.addView(title)

    sub = TextView(this)
    sub.setTextColor(Color.parseColor("#9AA3A0"))
    sub.textSize = 12.5f
    sub.gravity = Gravity.CENTER
    sub.setPadding(0, dp(4), 0, dp(12))
    root.addView(sub)

    chips = LinearLayout(this)
    chips.orientation = LinearLayout.HORIZONTAL
    chips.layoutDirection = View.LAYOUT_DIRECTION_RTL
    chips.setPadding(dp(2), 0, dp(2), dp(8))
    val hs = HorizontalScrollView(this)
    hs.isHorizontalScrollBarEnabled = false
    hs.addView(chips)
    root.addView(hs)

    list = ListView(this)
    list.divider = null
    list.dividerHeight = dp(6)
    list.adapter = adapter
    list.setPadding(0, dp(6), 0, 0)
    list.clipToPadding = false
    root.addView(list, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))

    setContentView(root)
    fillChips()
    refreshSub()
  }

  private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

  private fun round(color: Int, r: Int, stroke: Int = 0, sw: Int = 0): GradientDrawable {
    val d = GradientDrawable()
    d.shape = GradientDrawable.RECTANGLE
    d.cornerRadius = r.toFloat()
    d.setColor(color)
    if (sw > 0) d.setStroke(sw, stroke)
    return d
  }

  private fun refreshSub() {
    sub.text = "الشيخ: " + QuranCatalog.reciter(reciter).name + " · اضغط سورة تشغّل — والتطبيق مقفول عادي"
  }

  private fun fillChips() {
    chips.removeAllViews()
    for (r in QuranCatalog.RECITERS) {
      val on = r.id == reciter
      val tv = TextView(this)
      tv.text = r.name
      tv.textSize = 13f
      tv.gravity = Gravity.CENTER
      tv.setPadding(dp(14), dp(9), dp(14), dp(9))
      tv.setTextColor(if (on) Color.parseColor("#06231C") else Color.parseColor("#F0CF6B"))
      tv.background = if (on) round(Color.parseColor("#2FBF9B"), dp(14))
      else round(Color.parseColor("#1AFFFFFF"), dp(14), Color.parseColor("#33F0CF6B"), dp(1))
      tv.isClickable = true
      tv.setOnClickListener {
        reciter = r.id
        prefs.edit().putString("reciter", r.id).apply()
        fillChips()
        refreshSub()
      }
      val lp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT)
      lp.leftMargin = dp(6)
      chips.addView(tv, lp)
    }
  }

  private fun play(n: Int) {
    prefs.edit().putString("reciter", reciter).putInt("surah", n).apply()
    val i = Intent(this, QuranMediaService::class.java)
      .setAction(QuranMediaService.ACTION_PLAY_NATIVE)
      .putExtra(QuranMediaService.EXTRA_RECITER, reciter)
      .putExtra(QuranMediaService.EXTRA_SURAH, n)
    try {
      if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
    } catch (e: Throwable) {}
    finish()
  }

  private inner class SurahAdapter : BaseAdapter() {
    override fun getCount(): Int = QuranCatalog.SURAHS.size
    override fun getItem(position: Int): Any = position + 1
    override fun getItemId(position: Int): Long = (position + 1).toLong()
    override fun getView(position: Int, convertView: View?, parent: ViewGroup?): View {
      val tv = (convertView as? TextView) ?: TextView(this@QuranPickerActivity).apply {
        textSize = 15f
        gravity = Gravity.CENTER_VERTICAL or Gravity.RIGHT
        setPadding(dp(16), dp(13), dp(16), dp(13))
        setTextColor(Color.parseColor("#F7F5EC"))
      }
      val n = position + 1
      tv.text = ar(n) + ".  " + QuranCatalog.title(n)
      tv.background = round(Color.parseColor("#12FFFFFF"), dp(16), Color.parseColor("#1FFFFFFF"), dp(1))
      tv.isClickable = true
      tv.setOnClickListener { play(n) }
      return tv
    }
  }

  private fun ar(n: Int): String = n.toString().map { ch -> "٠١٢٣٤٥٦٧٨٩"[ch - '0'] }.joinToString("")
}
