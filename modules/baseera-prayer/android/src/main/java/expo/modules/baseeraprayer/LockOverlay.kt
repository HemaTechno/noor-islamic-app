package expo.modules.baseeraprayer

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView

/** Full-screen reminder over other apps that asks whether the prayer was performed. */
object LockOverlay {
  private var overlay: View? = null

  fun canDraw(ctx: Context): Boolean =
    if (Build.VERSION.SDK_INT >= 23) Settings.canDrawOverlays(ctx) else true

  fun openSettings(ctx: Context) {
    if (Build.VERSION.SDK_INT < 23) return
    try {
      val i = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + ctx.packageName))
      i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      ctx.startActivity(i)
    } catch (e: Throwable) {}
  }

  fun hide() {
    val v = overlay ?: return
    try {
      val wm = v.context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
      wm.removeView(v)
    } catch (e: Throwable) {}
    overlay = null
  }

  private fun rounded(color: Int, radiusPx: Int, strokeColor: Int = 0, strokePx: Int = 0): GradientDrawable {
    val d = GradientDrawable()
    d.shape = GradientDrawable.RECTANGLE
    d.cornerRadius = radiusPx.toFloat()
    d.setColor(color)
    if (strokePx > 0) d.setStroke(strokePx, strokeColor)
    return d
  }

  fun show(ctx: Context, prayer: String) {
    if (!canDraw(ctx)) return
    hide()
    val density = ctx.resources.displayMetrics.density
    fun dp(v: Int) = (v * density).toInt()

    val root = LinearLayout(ctx)
    root.orientation = LinearLayout.VERTICAL
    root.gravity = Gravity.CENTER
    root.setPadding(dp(24), dp(40), dp(24), dp(40))
    val bg = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(
      Color.parseColor("#0B1014"), Color.parseColor("#0D1719"), Color.parseColor("#08100F")
    ))
    root.background = bg

    val brand = TextView(ctx)
    brand.text = "بصيرة"
    brand.setTextColor(Color.parseColor("#E9C46A"))
    brand.textSize = 26f
    brand.setTypeface(null, Typeface.BOLD)
    brand.gravity = Gravity.CENTER
    brand.letterSpacing = 0.04f
    root.addView(brand)

    // card
    val card = LinearLayout(ctx)
    card.orientation = LinearLayout.VERTICAL
    card.gravity = Gravity.CENTER_HORIZONTAL
    card.setPadding(dp(22), dp(26), dp(22), dp(20))
    card.background = rounded(Color.parseColor("#1AFFFFFF"), dp(32), Color.parseColor("#55E9C46A"), dp(1))
    val cardLp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
    cardLp.topMargin = dp(16)
    root.addView(card, cardLp)

    val label = TextView(ctx)
    label.text = "حان الآن موعد صلاة"
    label.setTextColor(Color.parseColor("#B3FFFFFF"))
    label.textSize = 17f
    label.gravity = Gravity.CENTER
    card.addView(label)

    val name = TextView(ctx)
    name.text = prayer
    name.setTextColor(Color.parseColor("#F7F5EC"))
    name.textSize = 56f
    name.setTypeface(null, Typeface.BOLD)
    name.gravity = Gravity.CENTER
    name.setPadding(0, dp(6), 0, dp(10))
    card.addView(name)

    val ask = TextView(ctx)
    ask.text = "هل صلّيتها؟"
    ask.setTextColor(Color.parseColor("#99FFFFFF"))
    ask.textSize = 18f
    ask.gravity = Gravity.CENTER
    ask.setPadding(0, 0, 0, dp(22))
    card.addView(ask)

    val done = TextView(ctx)
    done.text = "صليتها"
    done.textSize = 17f
    done.setTypeface(null, Typeface.BOLD)
    done.setTextColor(Color.parseColor("#05221C"))
    done.gravity = Gravity.CENTER
    done.background = GradientDrawable(GradientDrawable.Orientation.LEFT_RIGHT, intArrayOf(Color.parseColor("#3FD1A8"), Color.parseColor("#2E9C80"))).also { it.cornerRadius = dp(20).toFloat() }
    done.isClickable = true
    done.setOnClickListener {
      hide()
      Core.markDone(ctx, prayer)
    }
    val doneLp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(58))
    card.addView(done, doneLp)

    val snooze = TextView(ctx)
    snooze.text = "بعد ٥ دقائق"
    snooze.textSize = 15f
    snooze.setTextColor(Color.parseColor("#E6FFFFFF"))
    snooze.gravity = Gravity.CENTER
    snooze.background = rounded(Color.parseColor("#1FFFFFFF"), dp(18), Color.parseColor("#33FFFFFF"), dp(1))
    snooze.isClickable = true
    snooze.setOnClickListener {
      hide()
      Core.snoozeLock(ctx, prayer)
    }
    val snLp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(50))
    snLp.topMargin = dp(10)
    card.addView(snooze, snLp)

    val hint = TextView(ctx)
    hint.text = "لو مش وقته، اضغط بعد ٥ دقائق وهنفكرك تاني"
    hint.setTextColor(Color.parseColor("#66FFFFFF"))
    hint.textSize = 11.5f
    hint.gravity = Gravity.CENTER
    hint.setPadding(0, dp(14), 0, 0)
    card.addView(hint)

    val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE
    val lp = WindowManager.LayoutParams(
      WindowManager.LayoutParams.MATCH_PARENT,
      WindowManager.LayoutParams.MATCH_PARENT,
      type,
      WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
      android.graphics.PixelFormat.OPAQUE
    )
    try {
      val wm = ctx.getSystemService(Context.WINDOW_SERVICE) as WindowManager
      wm.addView(root, lp)
      overlay = root
    } catch (e: Throwable) {
      overlay = null
    }
  }
}
