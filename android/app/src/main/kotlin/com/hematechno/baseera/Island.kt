package com.hematechno.baseera

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import android.widget.RemoteViews

/// The dhikr island: a compact glass pill the system shows as a heads-up over whatever is on
/// screen, with our process dead. It is a notification, so no overlay permission is involved.
object Island {
    // قناة جديدة: أندرويد بيثبّت أهمية القناة أول مرة بس، فالقناة القديمة اللي اتعملت
    // بأهمية أقل مش هتطلع بانر أبدًا مهما عملنا. اسم جديد = أهمية جديدة من الأول.
    const val CHANNEL = "dhikr_island_v2"
    const val ID = 7011

    private val phrases = listOf("صلي على محمد", "استغفر الله")

    fun phrase(i: Int): String = phrases[i % phrases.size]

    fun show(ctx: Context, text: String, index: Int) {
        val mgr = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(CHANNEL, "أذكار خفيفة", NotificationManager.IMPORTANCE_HIGH)
            ch.setSound(null, null)
            ch.enableVibration(false)
            ch.setShowBadge(false)
            mgr.createNotificationChannel(ch)
        }
        val rv = RemoteViews(ctx.packageName, R.layout.island)
        rv.setTextViewText(R.id.island_text, text)
        val open = PendingIntent.getActivity(
            ctx,
            0,
            Intent(ctx, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        rv.setOnClickPendingIntent(R.id.island_root, open)
        val n = NotificationCompat.Builder(ctx, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setCustomContentView(rv)
            .setCustomBigContentView(rv)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            // نص عادي كمان: لو الانشر رفض الـcustom view، البانر يطلع بنص على الأقل.
            .setContentTitle("ذكر")
            .setContentText(text)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            // The pill shows itself over whatever is on screen and then goes away by itself;
            // it is not something to find in the shade an hour later.
            .setTimeoutAfter(25_000L)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .build()
        // One id for every pill: the new one replaces the old instead of stacking a hundred
        // stale pills in the shade.
        mgr.notify(ID, n)
    }

    fun hide(ctx: Context) {
        val mgr = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        // Only our own pills. This used to be cancelAll(), which also wiped the adhan, the
        // iqama and the standing prayer card.
        for (i in 0 until 100) {
            try {
                mgr.cancel(ID + i)
            } catch (_: Throwable) {
            }
        }
    }
}
