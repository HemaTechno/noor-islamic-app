package com.hematechno.baseera

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import androidx.core.app.NotificationCompat
import org.json.JSONArray

/**
 * التذكيرات المتكررة: «صلي على محمد» والاستغفار والأذكار الصوتية وتذكيرات الساعة.
 *
 * الشاشات كانت بتحفظ المفاتيح وبس — مفيش أي حاجة في التطبيق كانت بتقراها أو بتجدولها،
 * فكل التذكيرات دي كانت ميتة. الخطة بتتبعت من دارت مرة واحدة، وكل تذكير بياخد منبه
 * دقيق واحد بيعيد تسليح نفسه بعد ما يضرب، عشان يفضل شغال والتطبيق مقفول وبعد الريستارت.
 */
object Reminders {
    const val PREFS = "baseera_reminders"
    const val CHANNEL = "baseera_reminders"
    private const val BASE = 5200
    private const val MAX = 24

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun items(ctx: Context): List<Map<String, Any>> {
        val raw = prefs(ctx).getString("plan", "[]") ?: "[]"
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).mapNotNull { i ->
                val o = arr.optJSONObject(i) ?: return@mapNotNull null
                val id = o.optString("id", "")
                if (id.isEmpty()) return@mapNotNull null
                mapOf(
                    "id" to id,
                    "text" to o.optString("text", ""),
                    "everyMin" to o.optInt("everyMin", 60).coerceAtLeast(5),
                    "atMinute" to o.optInt("atMinute", -1),
                    "fromHour" to o.optInt("fromHour", 0),
                    "toHour" to o.optInt("toHour", 23),
                    "sound" to o.optString("sound", ""),
                    "loud" to o.optBoolean("loud", false),
                )
            }
        } catch (_: Throwable) {
            emptyList()
        }
    }

    /** الخطة الجديدة كاملة: بتتشال كل المنبهات القديمة ويتسلّح الجديد. */
    fun plan(ctx: Context, json: String) {
        disarmAll(ctx)
        prefs(ctx).edit().putString("plan", json).apply()
        armAll(ctx)
    }

    fun armAll(ctx: Context) {
        for (it in items(ctx)) arm(ctx, it)
    }

    /** بعد ريستارت المنبهات بتضيع؛ التطبيق بينادي دي كل مرة يفتح. */
    fun rearm(ctx: Context) {
        if (items(ctx).isNotEmpty()) armAll(ctx)
    }

    fun disarmAll(ctx: Context) {
        val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (i in 0 until MAX) {
            mgr.cancel(PendingIntent.getBroadcast(
                ctx, BASE + i, Intent(ctx, ReminderReceiver::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            ))
        }
    }

    fun arm(ctx: Context, item: Map<String, Any>) {
        val id = item["id"] as? String ?: return
        val at = nextAt(item) ?: return
        val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            ctx,
            slot(id),
            Intent(ctx, ReminderReceiver::class.java).putExtra("id", id),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        mgr.cancel(pi)
        try {
            mgr.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        } catch (_: SecurityException) {
            try {
                mgr.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } catch (_: Throwable) {
            }
        } catch (_: Throwable) {
        }
    }

    /** أول وقت جاي: تذكير ساعة بيحسب لنفس الدقيقة بكرة، والتكرار بيزيد الفاصل. */
    private fun nextAt(item: Map<String, Any>): Long? {
        val every = ((item["everyMin"] as? Int) ?: 60).coerceAtLeast(5).toLong() * 60_000L
        val atMinute = (item["atMinute"] as? Int) ?: -1
        val now = System.currentTimeMillis()
        if (atMinute >= 0) {
            val cal = java.util.Calendar.getInstance()
            cal.set(java.util.Calendar.HOUR_OF_DAY, atMinute / 60)
            cal.set(java.util.Calendar.MINUTE, atMinute % 60)
            cal.set(java.util.Calendar.SECOND, 0)
            cal.set(java.util.Calendar.MILLISECOND, 0)
            if (cal.timeInMillis <= now) cal.add(java.util.Calendar.DAY_OF_YEAR, 1)
            return cal.timeInMillis
        }
        return now + every
    }

    private fun slot(id: String): Int = BASE + (id.hashCode() and 0x7fffffff) % MAX

    fun channel(ctx: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val mgr = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (mgr.getNotificationChannel(CHANNEL) != null) return
        val ch = NotificationChannel(CHANNEL, "تذكيرات وأذكار", NotificationManager.IMPORTANCE_HIGH)
        ch.setShowBadge(false)
        ch.enableVibration(true)
        ch.lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
        mgr.createNotificationChannel(ch)
    }

    fun post(ctx: Context, id: String, text: String) {
        channel(ctx)
        val mgr = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val open = PendingIntent.getActivity(
            ctx, 0, Intent(ctx, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val n = NotificationCompat.Builder(ctx, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("بصيرة")
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(open)
            .build()
        mgr.notify(7300 + (id.hashCode() and 0xff), n)
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent?) {
        val id = intent?.getStringExtra("id").orEmpty()
        val item = Reminders.items(ctx).firstOrNull { it["id"] == id } ?: return
        val text = item["text"] as? String ?: ""
        Reminders.post(ctx, id, text)
        val sound = item["sound"] as? String ?: ""
        if (sound.isNotEmpty()) {
            try {
                DhikrSound.play(ctx, sound)
            } catch (_: Throwable) {
            }
        }
        // التذكير الجاي: نفس المنبه بيتسلّح تاني بدل ما يضرب مرة واحدة ويسكت.
        Reminders.arm(ctx, item)
    }
}

/** تشغيل مقطع ذكر من الأصول — ملفات assets/sounds/dhikr_*.mp3. */
object DhikrSound {
    private var player: MediaPlayer? = null

    fun play(ctx: Context, name: String) {
        stop()
        try {
            val afd = ctx.assets.openFd("flutter_assets/assets/sounds/$name.mp3")
            val p = MediaPlayer()
            p.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            p.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            p.setOnCompletionListener { stop() }
            p.prepare()
            p.start()
            player = p
        } catch (_: Throwable) {
        }
    }

    fun stop() {
        try {
            player?.stop()
        } catch (_: Throwable) {
        }
        try {
            player?.release()
        } catch (_: Throwable) {
        }
        player = null
    }
}
