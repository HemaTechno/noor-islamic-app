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
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView

/** "Did you pray?" screen. A normal activity: shows over the lock screen, never blocks calls, back/home always work, closes itself after a timeout. */
class LockActivity : Activity() {
  private val h = Handler(Looper.getMainLooper())
  private var prayer = ""
  private val doneRx = object : BroadcastReceiver() { override fun onReceive(c: Context, i: Intent) { finish() } }

  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    try {
      if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true) }
      @Suppress("DEPRECATION")
      window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    } catch (e: Throwable) {}
    try {
      val f = IntentFilter(Core.ACTION_LOCK_DONE)
      if (Build.VERSION.SDK_INT >= 33) registerReceiver(doneRx, f, Context.RECEIVER_NOT_EXPORTED) else registerReceiver(doneRx, f)
    } catch (e: Throwable) {}
    prayer = intent?.getStringExtra("prayer") ?: ""
    build()
    val mins = Core.lockMinutes(this)
    h.postDelayed({ finish() }, mins * 60000L)
  }

  override fun onNewIntent(intent: Intent?) {
    super.onNewIntent(intent)
    setIntent(intent)
    val p = intent?.getStringExtra("prayer") ?: ""
    if (p.isNotEmpty() && p != prayer) { prayer = p; build() }
  }

  override fun onDestroy() {
    h.removeCallbacksAndMessages(null)
    try { unregisterReceiver(doneRx) } catch (e: Throwable) {}
    try { (getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager).cancel(Core.LOCK_NOTIF_ID) } catch (e: Throwable) {}
    super.onDestroy()
  }

  private fun rounded(color: Int, r: Int, stroke: Int = 0, sw: Int = 0): GradientDrawable {
    val d = GradientDrawable(); d.shape = GradientDrawable.RECTANGLE; d.cornerRadius = r.toFloat(); d.setColor(color)
    if (sw > 0) d.setStroke(sw, stroke)
    return d
  }

  private fun build() {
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
    card.setPadding(dp(22), dp(28), dp(22), dp(22))
    card.background = rounded(Color.parseColor("#1AFFFFFF"), dp(32), Color.parseColor("#55E9C46A"), dp(1))
    val clp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
    clp.topMargin = dp(20)
    root.addView(card, clp)

    val label = TextView(this)
    label.text = "حان الآن موعد صلاة"; label.setTextColor(Color.parseColor("#B3FFFFFF")); label.textSize = 17f; label.gravity = Gravity.CENTER
    card.addView(label)
    val name = TextView(this)
    name.text = prayer; name.setTextColor(Color.parseColor("#F7F5EC")); name.textSize = 54f
    name.setTypeface(null, Typeface.BOLD); name.gravity = Gravity.CENTER; name.setPadding(0, dp(6), 0, dp(10))
    card.addView(name)
    val ask = TextView(this)
    ask.text = "هل صلّيتها؟"; ask.setTextColor(Color.parseColor("#99FFFFFF")); ask.textSize = 18f; ask.gravity = Gravity.CENTER; ask.setPadding(0, 0, 0, dp(20))
    card.addView(ask)

    fun btn(text: String, bg: android.graphics.drawable.Drawable, fg: String, h: Int, size: Float, bold: Boolean, top: Int, click: () -> Unit) {
      val b = TextView(this)
      b.text = text; b.textSize = size; b.setTextColor(Color.parseColor(fg)); b.gravity = Gravity.CENTER; b.background = bg
      if (bold) b.setTypeface(null, Typeface.BOLD)
      b.isClickable = true; b.setOnClickListener { click() }
      val lp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(h)); lp.topMargin = dp(top)
      card.addView(b, lp)
    }
    val green = GradientDrawable(GradientDrawable.Orientation.LEFT_RIGHT, intArrayOf(Color.parseColor("#3FD1A8"), Color.parseColor("#2E9C80"))).also { it.cornerRadius = dp(20).toFloat() }
    btn("صليتها", green, "#05221C", 58, 17f, true, 0) { Core.markDone(this, prayer); finish() }
    val left = Core.snoozesLeft(this, prayer)
    if (left > 0) btn("بعد ٥ دقائق", rounded(Color.parseColor("#1FFFFFFF"), dp(18), Color.parseColor("#33FFFFFF"), dp(1)), "#E6FFFFFF", 50, 15f, false, 10) {
      Core.useSnooze(this, prayer); finish()
    }
    btn("ليس الآن", rounded(Color.parseColor("#12FFFFFF"), dp(18)), "#99FFFFFF", 46, 14f, false, 10) { Core.dismissLock(this); finish() }
    setContentView(root)
  }
}
