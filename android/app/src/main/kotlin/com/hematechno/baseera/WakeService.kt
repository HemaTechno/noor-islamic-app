package com.hematechno.baseera

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.app.NotificationCompat

/**
 * «يا بصيرة» — كلمة التنبيه اللي بتسمع في الخلفية.
 *
 * بتفتح نافذة تعرّف قصيرة (١٢ ثانية) وتقفل وتعيد، وبتقارن اللي سمعته بالكلمة. أول ما تسمعها
 * بتفتح التطبيق وتقول «أيوه يا هيما» بالصوت.
 *
 * التكلفة: مايك شغال ومحرّك تعرّف بيصحى كل شوية — ده أغلى حاجة في التطبيق، وعشان كده ليها
 * مفتاح في الإعدادات ومقفولة افتراضيًا.
 */
class WakeService : Service() {
    private var sr: SpeechRecognizer? = null
    @Volatile private var running = true
    // خيط واحد بس هو اللي بيسجّل. قبل كده listen() كانت بتعيد نفسها كل نص ثانية
    // وكل نداء بيفتح خيط جديد بيسجّل للأبد — عشرات الـAudioRecord بتتخانق على المايك
    // والجهاز يتشنّج. ده كان سبب التهنيج.
    @Volatile private var worker: Thread? = null
    private val main = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        startForeground(NOTIF_ID, notif())
        listen()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            running = false
            getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean("on", false).apply()
            stopSelf()
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    override fun onDestroy() {
        running = false
        worker = null
        main.removeCallbacksAndMessages(null)
        try {
            sr?.destroy()
        } catch (_: Throwable) {
        }
        sr = null
        super.onDestroy()
    }

    private fun listen() {
        if (!running) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) !=
            android.content.pm.PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val tpl = KeywordSpot.load(this)
        if (tpl == null) {
            markUnavailable("محتاج تسجّل «يا بصيرة» بصوتك من الإعدادات الأول")
            return
        }
        if (worker?.isAlive == true) return
        worker = Thread {
            var misses = 0
            while (running) {
                val live = KeywordSpot.record(this, 2.5)
                if (!running) return@Thread
                if (live == null || live.size <= 8) {
                    // المايك مشغول بحاجة تانية أو الصوت مقطوع: نستنى، مش نلف في حلقة سريعة.
                    misses++
                    if (misses >= 8) {
                        // مش بنفضل نتعارك على المايك للأبد: بنقفل ونقول السبب.
                        main.post {
                            markUnavailable("المايك مشغول بحاجة تانية — قفل السامع وافتحه تاني")
                        }
                        return@Thread
                    }
                    try {
                        Thread.sleep(if (misses > 2) 900L else 300L)
                    } catch (_: Throwable) {
                        return@Thread
                    }
                    continue
                }
                misses = 0
                if (KeywordSpot.score(tpl, live) >= THRESHOLD) {
                    woke()
                    return@Thread
                }
                try {
                    Thread.sleep(120)
                } catch (_: Throwable) {
                    return@Thread
                }
            }
        }.apply {
            name = "baseera-wake"
            isDaemon = true
            start()
        }
    }

    /** بيرجع true لو سمع الكلمة واتصرف. */
    private fun check(b: Bundle?): Boolean {
        val list = b?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION) ?: return false
        for (raw in list) {
            val t = raw.replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")
                .replace("ى", "ي").replace(" ", "")
            if (t.contains("يابصيره") || t.contains("يابصيرة") || t.contains("بصيره") || t.contains("بصيرة")) {
                woke()
                return true
            }
        }
        return false
    }

    private fun woke() {
        try {
            Assistant.speak(this, replyText(this))
        } catch (_: Throwable) {
        }
        try {
            startActivity(
                Intent(this, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            )
        } catch (_: Throwable) {
        }
        restart(4000)
    }

    private fun restart(delayMs: Long) {
        if (!running) return
        main.removeCallbacksAndMessages(null)
        main.postDelayed({
            worker = null
            listen()
        }, delayMs)
    }

    /** وقّف واقفل، وسجّل السبب عشان الإعدادات تقوله بصراحة. */
    private fun markUnavailable(reason: String) {
        running = false
        try {
            getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean("on", false)
                .putString("state", "unavailable")
                .putString("reason", reason)
                .apply()
        } catch (_: Throwable) {
        }
        try {
            main.removeCallbacksAndMessages(null)
            sr?.destroy()
            sr = null
            stopSelf()
        } catch (_: Throwable) {
        }
    }

    private fun notif(): android.app.Notification {
        val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            mgr.getNotificationChannel(CHANNEL) == null
        ) {
            val ch = NotificationChannel(CHANNEL, "بصيرة", NotificationManager.IMPORTANCE_MIN)
            ch.setShowBadge(false)
            ch.setSound(null, null)
            mgr.createNotificationChannel(ch)
        }
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setLargeIcon(android.graphics.BitmapFactory.decodeResource(resources, R.drawable.logo))
            .setContentTitle("بصيرة معاك ❤️")
            .setContentText("قول «يا بصيرة» في أي وقت")
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setAutoCancel(false)
            .setSilent(true)
            .setShowWhen(false)
            .setContentIntent(open)
            .build()
    }

    companion object {
        // ٨٠ مش ٦٢: بالقياس على كلام عربي حقيقي، ٦٢ كان بيقبل ٣ من ٧ جمل تانية غلط.
        // على ٨٠ الجمل التانية كلها بتترفض، بس ممكن يفوت الكلمة نفسها لو اتقالت بسرعة
        // مختلفة — الفوت أهون من إنه يفتح التطبيق على كلام عادي.
        const val THRESHOLD = 80

        const val CHANNEL = "baseera_wake"
        const val NOTIF_ID = 7811
        const val ACTION_STOP = "com.hematechno.baseera.WAKE_STOP"
        const val PREFS = "baseera_wake"

        fun start(ctx: Context) {
            try {
                ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                    .putBoolean("on", true)
                    .putString("state", "on")
                    .remove("reason")
                    .apply()
                val i = Intent(ctx, WakeService::class.java)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    ctx.startForegroundService(i) else ctx.startService(i)
            } catch (_: Throwable) {
            }
        }

        fun stop(ctx: Context) {
            try {
                ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                    .putBoolean("on", false).apply()
                ctx.startService(Intent(ctx, WakeService::class.java).setAction(ACTION_STOP))
            } catch (_: Throwable) {
                ctx.stopService(Intent(ctx, WakeService::class.java))
            }
        }

        /** الرد اللي بيتقال لما يسمع الكلمة — من الإعدادات. */
        fun replyText(ctx: Context): String =
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString("reply", "أيوه يا هيما")
                ?.takeIf { it.isNotBlank() } ?: "أيوه يا هيما"

        fun setReply(ctx: Context, text: String) {
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString("reply", text.trim()).apply()
        }

        fun status(ctx: Context): String {
            val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val hasVoice = KeywordSpot.hasTemplate(ctx)
            if (!sp.getBoolean("on", false)) {
                val r = sp.getString("reason", null)
                return when {
                    sp.getString("state", "") == "unavailable" && r != null -> "مقفول — $r"
                    !hasVoice -> "مقفول — سجّل «يا بصيرة» الأول"
                    else -> "مقفول"
                }
            }
            if (!hasVoice) return "محتاج تسجيل صوتك الأول"
            return "شغال (تجريبي) — بيحاول يسمع «يا بصيرة»؛ ممكن يفوتها أو يغلط"
        }

        fun isOn(ctx: Context): Boolean =
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean("on", false)
    }
}
