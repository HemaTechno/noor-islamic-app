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
    private var running = true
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
        try {
            sr?.destroy()
        } catch (_: Throwable) {
        }
        // على الجهاز فقط: الصوت مايطلعش من التليفون. المحرّك الافتراضي ممكن يبعت الصوت
        // لسيرفرات جوجل، فمش بنستخدمه هنا خالص.
        sr = try {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                markUnavailable("التليفون ده أقدم من أندرويد ١٢، ومفيش فيه تعرّف عربي على الجهاز")
                return
            }
            SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
        } catch (e: Throwable) {
            markUnavailable("مفيش تعرّف عربي على الجهاز نفسه (${e.javaClass.simpleName})")
            return
        }
        sr?.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onEvent(eventType: Int, params: Bundle?) {}
            override fun onError(error: Int) {
                // ١٢ = اللغة مش متاحة، ١٥ = اللغة مش مدعومة: مفيش حزمة عربي على الجهاز.
                if (error == 12 || error == 15) {
                    markUnavailable("حزمة العربي على الجهاز مش متنزّلة")
                    return
                }
                restart(1500)
            }

            override fun onResults(results: Bundle?) {
                if (check(results)) return
                restart(800)
            }

            override fun onPartialResults(partialResults: Bundle?) {
                check(partialResults)
            }
        })
        val i = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-SA")
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        }
        try {
            sr?.startListening(i)
        } catch (_: Throwable) {
            restart(3000)
            return
        }
        // نافذة قصيرة: من غيرها المحرّك بيفضل ساكت للأبد.
        main.postDelayed({ if (running) restart(300) }, 12_000)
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
        main.postDelayed({ listen() }, delayMs)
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
            val ch = NotificationChannel(CHANNEL, "يا بصيرة", NotificationManager.IMPORTANCE_MIN)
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
            .setContentText("بسمع «يا بصيرة» — من الإعدادات تقدر تقفّلني")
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
            if (!sp.getBoolean("on", false)) {
                val r = sp.getString("reason", null)
                return if (sp.getString("state", "") == "unavailable" && r != null) "غير متاح: $r" else "مقفول"
            }
            return "شغال — بيسمع «يا بصيرة» على الجهاز"
        }

        fun isOn(ctx: Context): Boolean =
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean("on", false)
    }
}
