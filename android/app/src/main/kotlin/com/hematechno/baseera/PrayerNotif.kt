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

    /// The next thing that will really happen: the adhan, or the iqama of the prayer whose
    /// adhan has just gone. One card walks through both, then on to the next adhan.
    private data class Event(val key: String, val at: Long, val label: String, val iqama: Boolean)

    private fun nearest(ctx: Context): Event? {
        val d = WidgetData.read(ctx)
        val now = System.currentTimeMillis()
        val n = WidgetData.nextNow(d)
        var key = n?.first ?: ""
        var at = n?.second ?: 0L
        var label = n?.third ?: ""
        var iqama = false
        // The app's own iqama plan, but only an iqama whose adhan has already gone. Counting to
        // fajr's iqama at midnight, with the adhan still five hours away, is the state he caught
        // («اقامة اي هو اذن لسه»).
        val iq = WidgetData.iqamaNext(d, now)
        if (iq != null && (at == 0L || iq.second < at)) {
            key = iq.first
            at = iq.second
            label = ""
            iqama = true
        }
        if (at <= 0L) return null
        return Event(key, at, label, iqama)
    }

    /// The standing card: label, the prayer and its time, and a countdown that never needs us.
    fun updateStatus(ctx: Context) {
        val ev = nearest(ctx)
        if (ev == null) {
            mgr(ctx).cancel(STATUS_ID)
            return
        }
        try {
            channels(ctx)
            // The iqama has its own card in older builds; the standing card speaks for it now,
            // so the shade never holds two cards saying the same thing.
            mgr(ctx).cancel(IQAMA_ID)
            val rv = RemoteViews(ctx.packageName, R.layout.notif_status)
            val d = WidgetData.read(ctx)
            val times = d?.optJSONObject("timesMs")
            val at = times?.optJSONObject(ev.key)?.optString("label", "") ?: ""
            val timeLabel = if (ev.label.isNotEmpty()) ev.label
            else if (at.isNotEmpty() && !ev.iqama) at
            else clockLabel(ev.at)
            val prayer = WidgetData.label(ev.key)
            // The card reads as one sentence: «العصر بعد ٢٥ دقيقة» / «حان وقت العصر».
            val mins = ((ev.at - System.currentTimeMillis()) / 60000L).toInt()
            val what = if (ev.iqama) "الإقامة" else prayer
            val label = "بصيرة"
            val name = when {
                mins <= 0 -> "حان وقت $what"
                mins < 60 -> "$what بعد ${WidgetData.clockHm(mins * 60000L)}"
                else -> "$what الساعة $timeLabel"
            }
            rv.setTextViewText(R.id.ns_label, label)
            rv.setTextViewText(R.id.ns_name, name)

            // The countdown is our own text, in the app's Arabic-Indic digits. The system's
            // Chronometer ticks itself but prints 0-9 whatever the language, which is how the
            // English numerals came back; a minute alarm re-posts the card instead.
            rv.setTextViewText(
                R.id.ns_timer,
                WidgetData.clockHm((ev.at - System.currentTimeMillis()).coerceAtLeast(0L))
            )
            try {
                WidgetTick.armMinute(ctx)
            } catch (_: Throwable) {
            }

            val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, STATUS_CHANNEL)
            else Notification.Builder(ctx)
            b.setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(label)
                .setContentText(name)
                .setStyle(Notification.DecoratedCustomViewStyle())
                .setCustomContentView(rv)
                .setContentIntent(open(ctx))
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setShowWhen(false)
                .setWhen(ev.at)
                .setUsesChronometer(false)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setCategory(Notification.CATEGORY_STATUS)
            if (ev.iqama) {
                // The one moment the standing card can do something: say he has prayed.
                val prayed = PendingIntent.getBroadcast(
                    ctx,
                    820,
                    Intent(ctx, PrayerDoneReceiver::class.java).putExtra("prayer", ev.key),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                b.addAction(
                    Notification.Action.Builder(
                        android.graphics.drawable.Icon.createWithResource(ctx, R.drawable.ic_notification),
                        "صليتها",
                        prayed
                    ).build()
                )
            }
            mgr(ctx).notify(STATUS_ID, b.build())
        } catch (_: Throwable) {
        }
    }

    /// The iqama card: a live countdown to the iqama, and a way to say «صليتها» from the shade.
    fun iqama(ctx: Context, prayer: String, iqamaAt: Long) {
        // One card only: the standing one has already walked to the iqama by itself, so nothing
        // new is posted and the shade never stacks two.
        try {
            mgr(ctx).cancel(IQAMA_ID)
        } catch (_: Throwable) {
        }
        updateStatus(ctx)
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
            // شاشة الأذان النيتف، مش التطبيق: التليفون المقفول كان بيفتح التطبيق كله.
            val full = PendingIntent.getActivity(
                ctx,
                830,
                Intent(ctx, AdhanAlarmActivity::class.java)
                    .putExtra("prayer", prayer)
                    .putExtra("kind", "adhan")
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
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
                Intent(ctx, AdhanAlarmActivity::class.java)
                    .putExtra("prayer", prayer)
                    .putExtra("kind", "iqama")
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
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
