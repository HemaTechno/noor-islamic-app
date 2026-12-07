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

/** Starts the "did you pray?" screen (LockActivity) and posts a full-screen/heads-up notification as backup. */
object LockOverlay {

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

  fun hide() { }

  fun show(ctx: Context, prayer: String) {
    val i = Intent(ctx, LockActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP).putExtra("prayer", prayer)
    if (canDraw(ctx)) { try { ctx.startActivity(i) } catch (e: Throwable) {} }
    try {
      val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
      if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel("baseera_lock") == null) {
        val ch = android.app.NotificationChannel("baseera_lock", "سؤال الصلاة", android.app.NotificationManager.IMPORTANCE_HIGH)
        ch.setSound(null, null); ch.enableVibration(false); ch.lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
        try { ch.setBypassDnd(true) } catch (e: Throwable) {}
        nm.createNotificationChannel(ch)
      }
      val fl = android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
      val pi = android.app.PendingIntent.getActivity(ctx, 7730, i, fl)
      val b = if (Build.VERSION.SDK_INT >= 26) android.app.Notification.Builder(ctx, "baseera_lock") else android.app.Notification.Builder(ctx)
      b.setSmallIcon(R.drawable.baseera_ic_notif)
        .setContentTitle("حان الآن موعد صلاة " + prayer)
        .setContentText("هل صلّيتها؟")
        .setContentIntent(pi)
        .setFullScreenIntent(pi, true)
        .setCategory(android.app.Notification.CATEGORY_ALARM)
        .setVisibility(android.app.Notification.VISIBILITY_PUBLIC)
        .setAutoCancel(true)
        .addAction(android.app.Notification.Action.Builder(android.R.drawable.ic_menu_agenda, "صليتها",
          android.app.PendingIntent.getBroadcast(ctx, 7731, Intent(ctx, PrayerReceiver::class.java).setAction(Core.ACTION_PRAYED).putExtra("prayer", prayer), fl)).build())
      if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(Core.lockMinutes(ctx) * 60000L)
      nm.notify(Core.LOCK_NOTIF_ID, b.build())
    } catch (e: Throwable) {}
  }
}
