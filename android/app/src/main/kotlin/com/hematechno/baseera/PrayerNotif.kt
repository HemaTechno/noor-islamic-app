package com.hematechno.baseera

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.widget.RemoteViews
import org.json.JSONObject

/// The two notifications the old build got right, rebuilt here in our own colours: the standing
/// "next prayer" card with a real Chronometer the system ticks, and the iqama countdown that
/// carries a «صليتها» action. The Dart side no longer posts either of them, so there is exactly
/// one of each.
object PrayerNotif {
    const val STATUS_CHANNEL = "status_next"
    const val IQAMA_CHANNEL = "iqama_live"
    const val ADHAN_FULL_CHANNEL = "adhan_full"
    const val ADHAN_SOUND_CHANNEL = "adhan_full_sound"
    const val STATUS_ID = 800
    const val IQAMA_ID = 801
    const val ADHAN_ID = 802
    const val IQAMA_NOW_ID = 803

    private fun mgr(ctx: Context) =
        ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun channels(ctx: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val m = mgr(ctx)
        if (m.getNotificationChannel(STATUS_CHANNEL) == null) {
            val ch = NotificationChannel(STATUS_CHANNEL, "الصلاة القادمة", NotificationManager.IMPORTANCE_LOW)
            ch.setShowBadge(false)
            ch.setSound(null, null)
            ch.enableVibration(false)
            m.createNotificationChannel(ch)
        }
        if (m.getNotificationChannel(IQAMA_CHANNEL) == null) {
            val ch = NotificationChannel(IQAMA_CHANNEL, "الإقامة", NotificationManager.IMPORTANCE_HIGH)
            ch.setSound(null, null)
            ch.enableVibration(true)
            ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            m.createNotificationChannel(ch)
        }
    }

    private fun open(ctx: Context): PendingIntent = PendingIntent.getActivity(
        ctx,
        810,
        Intent(ctx, MainActivity::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    /// The next prayer from the day's own instants, so the card keeps going with the app shut.
    private fun next(ctx: Context): Triple<String, Long, String>? = WidgetData.nextNow(WidgetData.read(ctx))

    /// The standing card: label, the prayer and its time, and a countdown that never needs us.
    fun updateStatus(ctx: Context) {
        val n = next(ctx)
        if (n == null) {
            mgr(ctx).cancel(STATUS_ID)
            return
        }
        try {
            channels(ctx)
            val rv = RemoteViews(ctx.packageName, R.layout.notif_status)
            val d = WidgetData.read(ctx)
            val times = d?.optJSONObject("timesMs")
            val label = times?.optJSONObject(n.first)?.optString("label", "") ?: ""
            rv.setTextViewText(R.id.ns_label, "الصلاة القادمة")
            rv.setTextViewText(
                R.id.ns_name,
                if (label.isEmpty()) WidgetData.label(n.first)
                else "${WidgetData.label(n.first)} · الساعة $label"
            )

            // The card's own countdown: the system ticks it, seconds and all, without us.
            val base = SystemClock.elapsedRealtime() + (n.second - System.currentTimeMillis())
            rv.setChronometer(R.id.ns_timer, base, null, true)
            if (Build.VERSION.SDK_INT >= 24) rv.setChronometerCountDown(R.id.ns_timer, true)

            val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, STATUS_CHANNEL)
            else Notification.Builder(ctx)
            b.setSmallIcon(R.drawable.ic_notification)
                .setContentTitle("الصلاة القادمة")
                .setContentText(
                    if (label.isEmpty()) WidgetData.label(n.first)
                    else "${WidgetData.label(n.first)} · الساعة $label"
                )
                .setStyle(Notification.DecoratedCustomViewStyle())
                .setCustomContentView(rv)
                .setContentIntent(open(ctx))
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setShowWhen(true)
                .setWhen(n.second)
                .setUsesChronometer(true)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setCategory(Notification.CATEGORY_STATUS)
            if (Build.VERSION.SDK_INT >= 24) b.setChronometerCountDown(true)
            mgr(ctx).notify(STATUS_ID, b.build())
        } catch (_: Throwable) {
        }
    }

    /// The iqama card: a live countdown to the iqama, and a way to say «صليتها» from the shade.
    fun iqama(ctx: Context, prayer: String, iqamaAt: Long) {
        val left = iqamaAt - System.currentTimeMillis()
        if (left <= 0L) return
        try {
            channels(ctx)
            val rv = RemoteViews(ctx.packageName, R.layout.notif_iqama)
            rv.setTextViewText(R.id.ni_title, "حان الآن وقت الصلاة")
            rv.setTextViewText(R.id.ni_sub, "صلاة $prayer · الإقامة بعد")
            val base = SystemClock.elapsedRealtime() + left
            rv.setChronometer(R.id.ni_timer, base, null, true)
            if (Build.VERSION.SDK_INT >= 24) rv.setChronometerCountDown(R.id.ni_timer, true)

            val prayed = PendingIntent.getBroadcast(
                ctx,
                820,
                Intent(ctx, PrayerDoneReceiver::class.java).putExtra("prayer", prayer),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, IQAMA_CHANNEL)
            else Notification.Builder(ctx)
            b.setSmallIcon(R.drawable.ic_notification)
                .setContentTitle("حان الآن وقت الصلاة")
                .setContentText("صلاة $prayer · الإقامة بعد")
                .setStyle(Notification.DecoratedCustomViewStyle())
                .setCustomContentView(rv)
                .setContentIntent(open(ctx))
                .setOnlyAlertOnce(true)
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                // Over the lock screen, like the adhan: the iqama is a moment he has to see.
                .setFullScreenIntent(open(ctx), true)
                .setShowWhen(true)
                .setWhen(iqamaAt)
                .setUsesChronometer(true)
                .addAction(
                    Notification.Action.Builder(
                        android.graphics.drawable.Icon.createWithResource(ctx, R.drawable.ic_notification),
                        "صليتها",
                        prayed
                    ).build()
                )
            if (Build.VERSION.SDK_INT >= 24) b.setChronometerCountDown(true)
            if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(left + 60_000L)
            mgr(ctx).notify(IQAMA_ID, b.build())
        } catch (_: Throwable) {
        }
    }

    /// The adhan card: high importance, over the lock screen, and loud on its own if the
    /// phone refused to start the app's player. Silent when the player did start, so the two
    /// never talk over each other.
    fun adhan(ctx: Context, prayer: String, loud: Boolean) {
        try {
            val m = mgr(ctx)
            if (Build.VERSION.SDK_INT >= 26) {
                if (m.getNotificationChannel(ADHAN_FULL_CHANNEL) == null) {
                    val ch = NotificationChannel(
                        ADHAN_FULL_CHANNEL,
                        "الأذان على الشاشة",
                        NotificationManager.IMPORTANCE_HIGH
                    )
                    ch.setSound(null, null)
                    ch.enableVibration(false)
                    ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    m.createNotificationChannel(ch)
                }
                if (m.getNotificationChannel(ADHAN_SOUND_CHANNEL) == null) {
                    val ch = NotificationChannel(
                        ADHAN_SOUND_CHANNEL,
                        "الأذان (صوت من الإشعار)",
                        NotificationManager.IMPORTANCE_HIGH
                    )
                    val res = ctx.resources.getIdentifier("adhan_9", "raw", ctx.packageName)
                    if (res != 0) {
                        ch.setSound(
                            Uri.parse("android.resource://${ctx.packageName}/$res"),
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ALARM)
                                .build()
                        )
                    }
                    ch.enableVibration(true)
                    ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    m.createNotificationChannel(ch)
                }
            }
            val full = PendingIntent.getActivity(
                ctx,
                830,
                Intent(ctx, MainActivity::class.java).putExtra("adhanOpen", 1),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val title = if (prayer.isEmpty() || prayer == "test") "الأذان" else "حان الآن وقت صلاة ${WidgetData.label(prayer)}"
            val b = if (Build.VERSION.SDK_INT >= 26) {
                Notification.Builder(ctx, if (loud) ADHAN_SOUND_CHANNEL else ADHAN_FULL_CHANNEL)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(ctx)
            }
            b.setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(title)
                .setContentText("اضغط لإيقاف الأذان")
                .setCategory(Notification.CATEGORY_ALARM)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setFullScreenIntent(full, true)
                .setContentIntent(full)
                .setAutoCancel(true)
            if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(10 * 60_000L)
            m.notify(ADHAN_ID, b.build())
        } catch (_: Throwable) {
        }
    }

    /// The iqama itself, at its minute: a high-importance card that takes the lock screen and
    /// carries a way to stop the sound. The countdown card alone only counted, so the iqama
    /// never announced itself.
    fun iqamaNow(ctx: Context, prayer: String, loud: Boolean) {
        try {
            val m = mgr(ctx)
            channels(ctx)
            val full = PendingIntent.getActivity(
                ctx,
                831,
                Intent(ctx, MainActivity::class.java).putExtra("iqamaOpen", 1),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val stop = PendingIntent.getService(
                ctx,
                832,
                Intent(ctx, AdhanService::class.java).setAction(AdhanService.ACTION_STOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val title = if (prayer.isEmpty()) "الإقامة" else "الإقامة · صلاة $prayer"
            val b = if (Build.VERSION.SDK_INT >= 26) {
                Notification.Builder(ctx, IQAMA_CHANNEL)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(ctx)
            }
            b.setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(title)
                .setContentText("حان وقت الإقامة")
                .setCategory(Notification.CATEGORY_ALARM)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setFullScreenIntent(full, true)
                .setContentIntent(full)
                .setAutoCancel(true)
                .addAction(
                    Notification.Action.Builder(
                        android.graphics.drawable.Icon.createWithResource(
                            ctx,
                            R.drawable.ic_notification
                        ),
                        "إيقاف",
                        stop
                    ).build()
                )
            if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(5 * 60_000L)
            m.notify(IQAMA_NOW_ID, b.build())
        } catch (_: Throwable) {
        }
    }

    fun clearIqama(ctx: Context) {
        try {
            mgr(ctx).cancel(IQAMA_ID)
        } catch (_: Throwable) {
        }
    }

    /// The iqama minutes for a prayer, from the widget payload the app leaves behind.
    fun iqamaMins(ctx: Context, key: String): Int {
        val d = WidgetData.read(ctx) ?: return 0
        val iq = d.optJSONObject("iqama") ?: return 0
        return iq.optInt(key, 0)
    }
}

/// «صليتها» from the notification: mark the prayer done where the app reads it, and clear the card.
class PrayerDoneReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent?) {
        val prayer = intent?.getStringExtra("prayer") ?: return
        PrayerNotif.clearIqama(ctx)
        try {
            markDone(ctx, prayer)
        } catch (_: Throwable) {
        }
        try {
            PrayerNotif.updateStatus(ctx)
        } catch (_: Throwable) {
        }
    }

    /// The app keeps the marked prayers as a JSON map under `flutter.prayer-done`, keyed
    /// «year-month-day-prayer». Writing the same shape means the app sees it as his own tap.
    private fun markDone(ctx: Context, prayer: String) {
        val sp = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val key = "flutter.prayer-done"
        val c = java.util.Calendar.getInstance()
        val day = "${c.get(java.util.Calendar.YEAR)}-${c.get(java.util.Calendar.MONTH) + 1}-${c.get(java.util.Calendar.DAY_OF_MONTH)}"
        val raw = sp.getString(key, null)
        val obj = try {
            if (raw.isNullOrEmpty()) JSONObject() else JSONObject(raw)
        } catch (_: Throwable) {
            JSONObject()
        }
        obj.put("$day-$prayer", true)
        sp.edit().putString(key, obj.toString()).apply()
    }
}
