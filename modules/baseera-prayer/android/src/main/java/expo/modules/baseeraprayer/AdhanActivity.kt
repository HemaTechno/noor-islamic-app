package expo.modules.baseeraprayer

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.KeyEvent
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView

/** Full screen shown (also over the lock screen) while the adhan plays: prayer name, a verse about prayer, and a stop button. */
class AdhanActivity : Activity() {
  private var status: TextView? = null
  private val doneReceiver = object : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) { finish() }
  }

  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    try {
      if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true) }
      @Suppress("DEPRECATION")
      window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    } catch (e: Throwable) {}
    try {
      val f = IntentFilter(AdhanService.ACTION_DONE)
      if (Build.VERSION.SDK_INT >= 33) registerReceiver(doneReceiver, f, Context.RECEIVER_NOT_EXPORTED) else registerReceiver(doneReceiver, f)
    } catch (e: Throwable) {}
    val wanted = intent?.getStringExtra("prayer") ?: ""
    // Opened from a full-screen alarm notification because the background service start was blocked:
    // the screen is in the foreground now, so the sound can start from here.
    if (!AdhanService.running && wanted.isNotEmpty()) {
      try {
        val snd = intent?.getStringExtra("sound") ?: ""
        if (snd.isNotEmpty()) AdhanService.start(this, "حان الآن موعد صلاة " + wanted, intent?.getStringExtra("body") ?: "", snd, intent?.getLongExtra("iqamaAt", 0L) ?: 0L)
      } catch (e: Throwable) {}
    }
    build(wanted)
  }

  override fun onNewIntent(intent: Intent?) {
    super.onNewIntent(intent)
    setIntent(intent)
    if (!AdhanService.running) finish()
  }

  private fun rounded(color: Int, r: Int, stroke: Int = 0, sw: Int = 0): GradientDrawable {
    val d = GradientDrawable(); d.shape = GradientDrawable.RECTANGLE; d.cornerRadius = r.toFloat(); d.setColor(color)
    if (sw > 0) d.setStroke(sw, stroke)
    return d
  }

  private fun build(prayer: String) {
    val density = resources.displayMetrics.density
    fun dp(v: Int) = (v * density).toInt()
    val root = LinearLayout(this)
    root.orientation = LinearLayout.VERTICAL
    root.gravity = Gravity.CENTER
    root.layoutDirection = android.view.View.LAYOUT_DIRECTION_RTL
    root.setPadding(dp(24), dp(48), dp(24), dp(40))
    root.background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(Color.parseColor("#0B1014"), Color.parseColor("#0D1719"), Color.parseColor("#08100F")))

    try {
      val bmp = Core.logoBmp(this)
      if (bmp != null) {
        val logo = android.widget.ImageView(this)
        logo.setImageBitmap(bmp)
        logo.scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
        logo.background = rounded(Color.parseColor("#0B1F1A"), dp(22), Color.parseColor("#55E9C46A"), dp(1))
        logo.setPadding(dp(8), dp(8), dp(8), dp(8))
        logo.clipToOutline = true
        val llp = LinearLayout.LayoutParams(dp(76), dp(76))
        llp.bottomMargin = dp(10)
        root.addView(logo, llp)
      }
    } catch (e: Throwable) {}
    val brand = TextView(this)
    brand.text = "بصيرة"; brand.setTextColor(Color.parseColor("#E9C46A")); brand.textSize = 22f
    brand.setTypeface(null, Typeface.BOLD); brand.gravity = Gravity.CENTER
    root.addView(brand)

    val card = LinearLayout(this)
    card.orientation = LinearLayout.VERTICAL
    card.gravity = Gravity.CENTER_HORIZONTAL
    card.setPadding(dp(22), dp(30), dp(22), dp(24))
    card.background = rounded(Color.parseColor("#1AFFFFFF"), dp(32), Color.parseColor("#55E9C46A"), dp(1))
    val clp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
    clp.topMargin = dp(24)
    root.addView(card, clp)

    val label = TextView(this)
    label.text = "حان الآن موعد صلاة"; label.setTextColor(Color.parseColor("#B3FFFFFF")); label.textSize = 17f; label.gravity = Gravity.CENTER
    card.addView(label)

    val name = TextView(this)
    name.text = prayer; name.setTextColor(Color.parseColor("#F7F5EC")); name.textSize = 54f
    name.setTypeface(null, Typeface.BOLD); name.gravity = Gravity.CENTER; name.setPadding(0, dp(6), 0, dp(18))
    card.addView(name)

    val (verse, ref) = AdhanVerses.forPrayer(prayer)
    val v = TextView(this)
    v.text = "﴿ " + verse + " ﴾"; v.setTextColor(Color.parseColor("#F1E6C4")); v.textSize = 22f; v.gravity = Gravity.CENTER
    v.setLineSpacing(0f, 1.45f); v.setPadding(dp(4), dp(8), dp(4), dp(8))
    try {
      val f = java.io.File(cacheDir, "aq.ttf")
      if (!f.exists() || f.length() == 0L) {
        val id = resources.getIdentifier("assets_fonts_amiriquran", "raw", packageName)
        resources.openRawResource(id).use { i -> f.outputStream().use { o -> i.copyTo(o) } }
      }
      v.typeface = Typeface.createFromFile(f)
    } catch (e: Throwable) {}
    card.addView(v)

    val r = TextView(this)
    r.text = ref; r.setTextColor(Color.parseColor("#99FFFFFF")); r.textSize = 14f; r.gravity = Gravity.CENTER; r.setPadding(0, dp(6), 0, dp(26))
    card.addView(r)

    val stop = TextView(this)
    stop.text = "إيقاف الأذان"; stop.textSize = 18f; stop.setTypeface(null, Typeface.BOLD)
    stop.setTextColor(Color.parseColor("#05221C")); stop.gravity = Gravity.CENTER
    stop.background = GradientDrawable(GradientDrawable.Orientation.LEFT_RIGHT, intArrayOf(Color.parseColor("#3FD1A8"), Color.parseColor("#2E9C80"))).also { it.cornerRadius = dp(22).toFloat() }
    stop.isClickable = true
    stop.setOnClickListener { stopAdhan() }
    card.addView(stop, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(60)))

    val st = TextView(this)
    st.text = "اضغط زر الصوت لكتم الأذان"; st.setTextColor(Color.parseColor("#66FFFFFF")); st.textSize = 12.5f; st.gravity = Gravity.CENTER; st.setPadding(0, dp(14), 0, 0)
    card.addView(st)
    status = st
    setContentView(root)
  }

  private fun stopAdhan() {
    try { startService(Intent(this, AdhanService::class.java).setAction(AdhanService.ACTION_STOP)) } catch (e: Throwable) {}
    finish()
  }

  override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
    if (keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN) {
      AdhanService.muteNow()
      status?.text = "تم كتم الصوت"
      return true
    }
    return super.onKeyDown(keyCode, event)
  }

  override fun onDestroy() {
    try { unregisterReceiver(doneReceiver) } catch (e: Throwable) {}
    super.onDestroy()
  }
}
