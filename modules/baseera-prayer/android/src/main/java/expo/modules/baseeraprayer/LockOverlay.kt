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
import android.widget.Button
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

  fun show(ctx: Context, prayer: String) {
    if (!canDraw(ctx)) return
    hide()
    val density = ctx.resources.displayMetrics.density
    fun dp(v: Int) = (v * density).toInt()

    val root = LinearLayout(ctx)
    root.orientation = LinearLayout.VERTICAL
    root.gravity = Gravity.CENTER
    root.setPadding(dp(26), dp(40), dp(26), dp(40))
    val bg = GradientDrawable()
    bg.setColor(Color.parseColor("#FC061412"))
    root.background = bg

    val label = TextView(ctx)
    label.text = "حان الآن موعد صلاة"
    label.setTextColor(Color.parseColor("#9FE8D6"))
    label.textSize = 15f
    label.gravity = Gravity.CENTER
    root.addView(label)

    val name = TextView(ctx)
    name.text = prayer
    name.setTextColor(Color.WHITE)
    name.textSize = 34f
    name.setTypeface(null, Typeface.BOLD)
    name.gravity = Gravity.CENTER
    name.setPadding(0, dp(8), 0, dp(6))
    root.addView(name)

    val ask = TextView(ctx)
    ask.text = "هل صلّيتها؟"
    ask.setTextColor(Color.parseColor("#B3FFFFFF"))
    ask.textSize = 18f
    ask.gravity = Gravity.CENTER
    ask.setPadding(0, 0, 0, dp(26))
    root.addView(ask)

    val done = Button(ctx)
    done.text = "صليتها"
    done.textSize = 17f
    done.setOnClickListener {
      hide()
      Core.launchApp(ctx)
    }
    root.addView(done, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(52)))

    val snooze = Button(ctx)
    snooze.text = "بعد ٥ دقائق"
    snooze.textSize = 16f
    snooze.setOnClickListener {
      hide()
      Core.snoozeLock(ctx, prayer)
    }
    root.addView(snooze, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(48)))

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
