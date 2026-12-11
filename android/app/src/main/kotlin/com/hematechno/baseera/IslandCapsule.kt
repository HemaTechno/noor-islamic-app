package com.hematechno.baseera

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat

/**
 * الجزيرة: كبسولة بنرسمها إحنا فوق الشاشة على أي أندرويد، فيها الصلاة الجاية والوقت الفاضل
 * عليها بأرقام عربية. مش إشعار ومش حاجة خاصة بهواوي: نافذة فوق التطبيقات بصلاحية
 * «الظهور فوق التطبيقات» اللي بنطلبها أصلًا.
 *
 * الخدمة شغالة في المقدمة عشان الكبسولة تعيش والتطبيق مقفول، وبتتحدّث على حدود كل دقيقة
 * (مش كل ثانية: البطارية أهم من ثانية متحركة)، وبتختفي لو مفيش صلاة جاية أو المستخدم قفلها.
 */
class IslandCapsuleService : Service() {
    private var view: View? = null
    private var wm: WindowManager? = null
    private var handler: Handler? = null
    private var screenOn = true

    private val tick = object : Runnable {
        override fun run() {
            if (screenOn) draw()
            handler?.postDelayed(this, 30_000L)
        }
    }

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context, intent: Intent?) {
            screenOn = intent?.action == Intent.ACTION_SCREEN_ON
            if (screenOn) draw() else hide()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        handler = Handler(Looper.getMainLooper())
        startForeground(NOTIF_ID, buildNotification())
        try {
            registerReceiver(screenReceiver, IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_SCREEN_OFF)
            })
        } catch (_: Throwable) {
        }
        draw()
        handler?.postDelayed(tick, 30_000L)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        getSharedPreferences("baseera_capsule", Context.MODE_PRIVATE).edit()
            .putBoolean("on", true).apply()
        if (intent?.action == ACTION_STOP) {
            getSharedPreferences("baseera_capsule", Context.MODE_PRIVATE).edit()
                .putBoolean("on", false).apply()
            stopSelf()
            return START_NOT_STICKY
        }
        draw()
        return START_STICKY
    }

    override fun onDestroy() {
        handler?.removeCallbacksAndMessages(null)
        try {
            unregisterReceiver(screenReceiver)
        } catch (_: Throwable) {
        }
        hide()
        super.onDestroy()
    }

    private fun canDraw(): Boolean = try {
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)
    } catch (_: Throwable) {
        false
    }

    /** النص اللي بتحمله الكبسولة، أو null لو مفيش حاجة تستاهل تظهر. */
    private fun label(): Pair<String, String>? {
        val d = WidgetData.read(this) ?: return null
        val fresh = WidgetData.nextNow(d) ?: return null
        val raw = WidgetData.label(fresh.first)
        val name = if (raw.isEmpty() || raw == "الصلاة القادمة") "الصلاة الجاية" else raw
        val at = fresh.second
        if (at <= 0L) return null
        val left = at - System.currentTimeMillis()
        if (left <= -60_000L) return null
        val time = if (left <= 60_000L) "دلوقتي" else WidgetData.clockHm(left)
        return name to time
    }

    private fun draw() {
        val pair = label()
        if (pair == null || !canDraw()) {
            hide()
            return
        }
        if (view == null) {
            view = build()
            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.WRAP_CONTENT,
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_SYSTEM_ALERT,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                    WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                android.graphics.PixelFormat.TRANSLUCENT
            ).apply {
                gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
                y = dp(10)
            }
            try {
                wm?.addView(view, params)
            } catch (_: Throwable) {
                view = null
                return
            }
        }
        val v = view as? LinearLayout ?: return
        val (name, time) = pair
        (v.getChildAt(0) as? TextView)?.text = name
        (v.getChildAt(1) as? TextView)?.text = time
    }

    private fun build(): LinearLayout {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(14), dp(7), dp(14), dp(7))
            background = GradientDrawable().apply {
                cornerRadius = dp(22).toFloat()
                setColor(Color.parseColor("#E61A231E"))
                setStroke(dp(1), Color.parseColor("#59D9B36A"))
            }
            setOnClickListener {
                try {
                    startActivity(
                        Intent(this@IslandCapsuleService, MainActivity::class.java)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    )
                } catch (_: Throwable) {
                }
            }
        }
        root.addView(TextView(this).apply {
            text = ""
            setTextColor(Color.parseColor("#F6F4EC"))
            textSize = 13f
            setPadding(0, 0, dp(8), 0)
        })
        root.addView(TextView(this).apply {
            text = ""
            setTextColor(Color.parseColor("#D9B36A"))
            textSize = 13f
            setTypeface(typeface, android.graphics.Typeface.BOLD)
        })
        return root
    }

    private fun hide() {
        val v = view ?: return
        try {
            wm?.removeView(v)
        } catch (_: Throwable) {
        }
        view = null
    }

    private fun dp(n: Int): Int = (n * resources.displayMetrics.density).toInt()

    private fun notification() {
        val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            mgr.getNotificationChannel(CHANNEL) == null
        ) {
            val ch = NotificationChannel(CHANNEL, "الجزيرة", NotificationManager.IMPORTANCE_MIN)
            ch.setShowBadge(false)
            ch.setSound(null, null)
            mgr.createNotificationChannel(ch)
        }
    }

    private fun buildNotification(): android.app.Notification {
        notification()
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("بصيرة · الجزيرة")
            .setContentText("الصلاة الجاية والوقت الفاضل عليها فوق الشاشة")
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setOngoing(true)
            .setContentIntent(open)
            .build()
    }

    companion object {
        const val CHANNEL = "baseera_capsule"
        const val NOTIF_ID = 7801
        const val ACTION_STOP = "com.hematechno.baseera.CAPSULE_STOP"

        fun start(ctx: Context) {
            try {
                val i = Intent(ctx, IslandCapsuleService::class.java)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    ctx.startForegroundService(i) else ctx.startService(i)
            } catch (_: Throwable) {
            }
        }

        fun stop(ctx: Context) {
            try {
                ctx.startService(
                    Intent(ctx, IslandCapsuleService::class.java).setAction(ACTION_STOP)
                )
            } catch (_: Throwable) {
                ctx.stopService(Intent(ctx, IslandCapsuleService::class.java))
            }
        }

        fun refresh(ctx: Context) {
            if (ctx.getSharedPreferences("baseera_capsule", Context.MODE_PRIVATE)
                    .getBoolean("on", false)
            ) start(ctx)
        }
    }
}
