package com.hematechno.baseera

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper

/**
 * The adhan, played by the app itself.
 *
 * A notification channel's sound is fixed when the channel is created and plays at the phone's
 * own alarm volume, so nothing in the app could set its level or fade it in. This service owns a
 * MediaPlayer instead: the level comes from the settings, it rises over the first two seconds,
 * and the adhan notification that opens the screen stays silent.
 */
class AdhanService : Service() {
    companion object {
        const val CHANNEL = "adhan_playing"
        const val NOTIF_ID = 704
        const val ACTION_STOP = "com.hematechno.baseera.adhan.STOP"
        const val ACTION_VOLUME = "com.hematechno.baseera.adhan.VOLUME"

        /// هل الأذان أو الإقامة شغالين دلوقتي؟ بيتسأل في مفتاح الصوت، عشان الزرار يكتم
        /// حتى لو شاشة الأذان اتقفلت والتطبيق لسه شغال.
        @Volatile
        var sounding: Boolean = false
            private set
        private const val FADE_MS = 2200L
        private const val PREVIEW_MS = 20000L

        private fun prefs(ctx: Context) =
            ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

        /** The level he set in the app, 0-100 stored as an int so Kotlin can read it back. */
        fun level(ctx: Context): Float = try {
            (prefs(ctx).getLong("flutter.adhanVol", 80L).coerceIn(0L, 100L) / 100f)
        } catch (_: Exception) {
            0.8f
        }

        private fun fadeOn(ctx: Context): Boolean = try {
            prefs(ctx).getBoolean("flutter.adhanFade", true)
        } catch (_: Exception) {
            true
        }

        /** Starts the adhan now: from an alarm, or from the settings' preview button. */
        fun play(ctx: Context, sound: String?, preview: Boolean): Boolean {
            val i = Intent(ctx, AdhanService::class.java)
            i.putExtra("sound", sound ?: "adhan_9")
            i.putExtra("preview", preview)
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) ctx.startForegroundService(i)
                else ctx.startService(i)
                true
            } catch (_: Throwable) {
                // The phone refused a background service: the sound goes on the notification
                // instead, so the adhan is late or quiet but never missing.
                soundedNotification(ctx, sound ?: "adhan_9")
                false
            }
        }

        fun stop(ctx: Context) {
            try {
                ctx.startService(Intent(ctx, AdhanService::class.java).setAction(ACTION_STOP))
            } catch (_: Throwable) {
                try {
                    ctx.stopService(Intent(ctx, AdhanService::class.java))
                } catch (_: Throwable) {
                }
            }
        }

        /** A new level for the sound already playing, so dragging the slider is heard at once. */
        fun setVolume(ctx: Context, pct: Int) {
            try {
                ctx.startService(
                    Intent(ctx, AdhanService::class.java)
                        .setAction(ACTION_VOLUME)
                        .putExtra("pct", pct)
                )
            } catch (_: Throwable) {
            }
        }

        /**
         * If the service cannot start at all, the old sounded channel is better than a silent
         * adhan: the sound belongs to a notification, at the phone's volume, and nothing is lost.
         */
        private fun soundedNotification(ctx: Context, sound: String) {
            try {
                val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                val res = ctx.resources.getIdentifier(sound, "raw", ctx.packageName)
                if (res == 0) return
                val id = "adhan_$sound"
                val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    if (nm.getNotificationChannel(id) == null) {
                        val ch = NotificationChannel(id, "الأذان", NotificationManager.IMPORTANCE_HIGH)
                        ch.setSound(
                            Uri.parse("android.resource://${ctx.packageName}/$res"),
                            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build()
                        )
                        ch.enableVibration(true)
                        nm.createNotificationChannel(ch)
                    }
                    Notification.Builder(ctx, id)
                } else {
                    @Suppress("DEPRECATION")
                    Notification.Builder(ctx).setSound(Uri.parse("android.resource://${ctx.packageName}/$res"))
                }
                nm.notify(
                    705,
                    b.setContentTitle("الأذان")
                        .setContentText("حان الآن وقت الصلاة")
                        .setSmallIcon(R.drawable.ic_notification)
                        .setAutoCancel(true)
                        .build()
                )
            } catch (_: Throwable) {
            }
        }
    }

    private var mp: MediaPlayer? = null
    private var target = 0.8f
    private var preview = false
    private val handler = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                silence()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_VOLUME -> {
                target = (intent.getIntExtra("pct", 80).coerceIn(0, 100)) / 100f
                mp?.let {
                    if (it.isPlaying) {
                        it.setVolume(target, target)
                        // المعزّز كمان يتغيّر مع الشريط، وإلا الجهارة تفضل على القيمة القديمة.
                        boost(it.audioSessionId, target)
                    }
                }
                return START_NOT_STICKY
            }
        }
        preview = intent?.getBooleanExtra("preview", false) ?: false
        val sound = intent?.getStringExtra("sound") ?: "adhan_9"
        startForeground(NOTIF_ID, notification())
        play(sound)
        return START_NOT_STICKY
    }

    private fun play(sound: String) {
        silence()
        val res = resources.getIdentifier(sound, "raw", packageName)
        if (res == 0) {
            soundedNotification(this, sound)
            stopSelf()
            return
        }
        target = level(this)
        val p = try {
            MediaPlayer.create(this, res)
        } catch (_: Throwable) {
            null
        }
        if (p == null) {
            soundedNotification(this, sound)
            stopSelf()
            return
        }
        mp = p
        p.setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()
        )
        val fade = fadeOn(this)
        if (fade) p.setVolume(0f, 0f) else p.setVolume(target, target)
        // target نفسه محسوب من AdhanGain.playerVolume، فمستوى المستخدم هو الأساس.
        p.setOnCompletionListener {
            silence()
            stopSelf()
        }
        p.setOnErrorListener { _, _, _ ->
            silence()
            stopSelf()
            true
        }
        try {
            p.start()
            sounding = true
            // لو الجهاز مش بيدعم المعزّز، بنسيب مستوى المستخدم زي ما هو (target) —
            // ممنوع نرفعه لأقصى حاجة، لأن اللي ظابط الصوت على ٣٠٪ مش عايز ١٠٠٪.
            boost(p.audioSessionId, target)
            watchVolume()
        } catch (_: Throwable) {
            silence()
            stopSelf()
            return
        }
        if (fade) {
            // 22 small steps over FADE_MS: the adhan arrives instead of slamming in.
            val steps = 22
            for (i in 1..steps) {
                val v = target * i / steps
                handler.postDelayed({
                    mp?.let { if (it.isPlaying) it.setVolume(v, v) }
                }, FADE_MS / steps * i)
            }
        }
        if (preview) handler.postDelayed({
            silence()
            stopSelf()
        }, PREVIEW_MS)
    }

    /**
     * زرار الصوت بيكتم الأذان حتى لو شاشة الأذان مش ظاهرة (التطبيق في الخلفية أو الشاشة اتقفلت).
     * بنراقب تغيّر مستوى صوت المنبه/الوسائط: أول تغيير والأذان شغال = وقّف.
     */
    private var volWatcher: android.database.ContentObserver? = null

    private fun watchVolume() {
        if (volWatcher != null) return
        val obs = object : android.database.ContentObserver(handler) {
            override fun onChange(selfChange: Boolean, uri: android.net.Uri?) {
                val path = uri?.path ?: ""
                if (!path.contains("volume_alarm") && !path.contains("volume_music")) return
                if (sounding) {
                    silence()
                    stopSelf()
                }
            }
        }
        try {
            contentResolver.registerContentObserver(
                android.provider.Settings.System.CONTENT_URI, true, obs
            )
            volWatcher = obs
        } catch (_: Throwable) {
        }
    }

    /** معزّز صوت: بيرفع الأذان والإقامة جوّه التطبيق من غير ما نلمس مستوى صوت الموبايل. */
    private var enhancer: android.media.audiofx.LoudnessEnhancer? = null

    /** بيرجع true لو المعزّز اشتغل فعلًا. */
    private fun boost(session: Int, level: Float): Boolean {
        if (session == 0) return false
        return try {
            val le = enhancer ?: android.media.audiofx.LoudnessEnhancer(session).also { enhancer = it }
            // ١٠ ديشبل أقصى حاجة، وبتقل مع مستوى الإعداد (٨٠٪ = ٨ ديشبل).
            le.setTargetGain(AdhanGain.targetGainMb(level))
            le.enabled = true
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun silence() {
        try {
            enhancer?.enabled = false
            enhancer?.release()
        } catch (_: Throwable) {
        }
        enhancer = null
        try {
            volWatcher?.let { contentResolver.unregisterContentObserver(it) }
        } catch (_: Throwable) {
        }
        volWatcher = null
        sounding = false
        handler.removeCallbacksAndMessages(null)
        mp?.let {
            try {
                if (it.isPlaying) it.stop()
            } catch (_: Throwable) {
            }
            it.release()
        }
        mp = null
    }

    override fun onDestroy() {
        silence()
        super.onDestroy()
    }

    private fun notification(): Notification {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && nm.getNotificationChannel(CHANNEL) == null) {
            val ch = NotificationChannel(CHANNEL, "الأذان شغال", NotificationManager.IMPORTANCE_LOW)
            ch.setSound(null, null)
            ch.enableVibration(false)
            ch.setShowBadge(false)
            nm.createNotificationChannel(ch)
        }
        val open = PendingIntent.getActivity(
            this,
            7201,
            Intent(this, MainActivity::class.java).setFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val stopPi = PendingIntent.getService(
            this,
            7202,
            Intent(this, AdhanService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return b.setContentTitle(if (preview) "تجربة صوت الأذان" else "الأذان")
            .setContentText(if (preview) "بيشتغل بالمستوى اللي اخترته" else "بيشتغل من مشغل التطبيق")
            .setSmallIcon(R.drawable.ic_notification)
            .setOngoing(true)
            .setContentIntent(open)
            .addAction(R.drawable.ic_w_pause, "إيقاف", stopPi)
            .build()
    }
}

/** The alarm that wakes the app at a prayer so it can play the adhan itself. */
object AdhanAlarm {
    private const val BASE = 4300
    private const val TEST_ID = 4398

    private fun show(ctx: Context): PendingIntent = PendingIntent.getActivity(
        ctx,
        4397,
        Intent(ctx, MainActivity::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun pending(ctx: Context, slot: Int, key: String, sound: String, at: Long): PendingIntent =
        PendingIntent.getBroadcast(
            ctx,
            BASE + slot,
            Intent(ctx, AdhanReceiver::class.java)
                .setAction("com.hematechno.baseera.ADHAN_$slot")
                .putExtra("sound", sound)
                .putExtra("prayer", key)
                .putExtra("at", at),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    fun arm(ctx: Context) {
        // مفيش خطة = مفيش منبهات. لازم يتسجّل في التشخيص، مش يعدّي بالسكوت: الشاشة كانت
        // بتفضل تقول «مسجّل» على قائمة قديمة والموبايل مفيهوش ولا منبه.
        val d = WidgetData.read(ctx)
        val arr = d?.optJSONArray("adhan")
        if (arr == null) {
            AlarmDoctor.recordArmed(ctx, org.json.JSONArray(), "noplan")
            return
        }
        val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
        val now = System.currentTimeMillis()
        val exact = AlarmDoctor.exactOk(ctx)
        val count = minOf(arr.length(), 40)
        val kept = org.json.JSONArray()
        var first = true
        for (i in 0 until count) {
            val e = arr.optJSONObject(i) ?: continue
            val at = e.optLong("at", 0L)
            val sound = e.optString("sound", "adhan_9")
            val key = e.optString("key", "")
            val pi = pending(ctx, i, key, sound, at)
            if (at <= now + 2_000L) {
                try {
                    mgr.cancel(pi)
                } catch (_: Throwable) {
                }
                continue
            }
            var mode = "exact"
            try {
                if (first && Build.VERSION.SDK_INT >= 21) {
                    // The next prayer goes in as a real alarm clock: Doze may not defer it, and
                    // the ROMs that drop ordinary alarms keep alarm clocks.
                    mgr.setAlarmClock(android.app.AlarmManager.AlarmClockInfo(at, show(ctx)), pi)
                    mode = "clock"
                } else if (exact) {
                    mgr.setExactAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, at, pi)
                } else {
                    mgr.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, at, pi)
                    mode = "inexact"
                }
            } catch (_: SecurityException) {
                try {
                    mgr.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, at, pi)
                } catch (_: Throwable) {
                }
                mode = "inexact"
            } catch (_: Throwable) {
                continue
            }
            first = false
            try {
                kept.put(org.json.JSONObject().put("at", at).put("key", key).put("mode", mode))
            } catch (_: Throwable) {
            }
        }
        AlarmDoctor.recordArmed(ctx, kept, if (exact) "exact" else "inexact")
    }

    /** «جرّب أذان بعد دقيقتين»: the same alarm, the same receiver, the same service. */
    fun armTest(ctx: Context, minutes: Int) {
        val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
        val at = System.currentTimeMillis() + minutes.coerceIn(1, 60) * 60_000L
        val pi = pending(ctx, 90, "test", "adhan_9", at)
        try {
            mgr.setExactAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, at, pi)
        } catch (_: Throwable) {
            try {
                mgr.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, at, pi)
            } catch (_: Throwable) {
            }
        }
    }
}

class AdhanReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent?) {
        val prayer = intent?.getStringExtra("prayer").orEmpty()
        val sound = intent?.getStringExtra("sound") ?: "adhan_9"
        val at = intent?.getLongExtra("at", 0L) ?: 0L
        // The record first: whatever happens next, the screen can say this alarm arrived and
        // whether the app was on screen, in the background, or killed.
        try {
            AlarmDoctor.recordFire(ctx, prayer, at)
        } catch (_: Throwable) {
        }
        val started = try {
            AdhanService.play(ctx, sound, false)
        } catch (_: Throwable) {
            false
        }
        // The adhan has to be seen as well as heard: a high-importance card with a full-screen
        // intent, which is what makes it take the lock screen the way a prayer app should.
        try {
            PrayerNotif.adhan(ctx, prayer, !started)
        } catch (_: Throwable) {
        }
        // The adhan has just gone: the iqama card starts counting down, and the standing card
        // moves on to the next prayer. This is the same job the old build did from one alarm.
        try {
            val mins = PrayerNotif.iqamaMins(ctx, prayer)
            if (prayer.isNotEmpty() && mins > 0) {
                PrayerNotif.iqama(ctx, WidgetData.label(prayer), System.currentTimeMillis() + mins * 60_000L)
            }
            PrayerNotif.updateStatus(ctx)
        } catch (_: Throwable) {
        }
        // The next prayer goes in now, while this process is still awake.
        try {
            AdhanAlarm.arm(ctx)
        } catch (_: Throwable) {
        }
    }
}

/// Reboot, app update, clock or timezone change: everything that wipes pending alarms. The old
/// build listened for exactly these, and that is why its reminders kept arriving.
class BootReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent?) {
        try {
            AdhanAlarm.arm(ctx)
        } catch (_: Throwable) {
        }
        try {
            IqamaAlarm.arm(ctx)
        } catch (_: Throwable) {
        }
        try {
            // الجزيرة كمان: بعد الريستارت الخدمة كانت بتقف ومحدش بيشغّلها.
            if (ctx.getSharedPreferences("baseera_capsule", Context.MODE_PRIVATE)
                    .getBoolean("on", false)
            ) IslandCapsuleService.start(ctx)
        } catch (_: Throwable) {
        }
        try {
            Island.rearmIfOn(ctx)
        } catch (_: Throwable) {
        }
        try {
            Widgets.refreshAll(ctx)
        } catch (_: Throwable) {
        }
        try {
            PrayerNotif.updateStatus(ctx)
        } catch (_: Throwable) {
        }
    }
}
