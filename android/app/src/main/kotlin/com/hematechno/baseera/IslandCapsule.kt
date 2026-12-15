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
import android.view.animation.DecelerateInterpolator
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

    // الصلاة الجاية بتتحسب مرة واحدة وتتقري من الكاش: كل ثانية كنا بنقرا
    // SharedPreferences ونفكّ JSON ونسأل النظام عن إذن الظهور — ده اللي كان بيعمل اللاج.
    private var evName: String? = null
    private var evAt = 0L
    private var evLoadedAt = 0L
    private var tintCached = -1
    private var armedAt = 0L
    private var lastTimeText = ""

    private val tick = object : Runnable {
        override fun run() {
            if (!screenOn || view == null) return
            drawText()
            // تحت الساعة الثواني بتتغيّر، فوقها الدقايق بس: من غير داعي نصحّى المعالج كل ثانية.
            val left = evAt - System.currentTimeMillis()
            handler?.postDelayed(this, if (left > 3_600_000L) 15_000L else 1_000L)
        }
    }

    /** تنزيل الكبسولة بعد ما تقعد شوية، زي بانر النظام. */
    private val retract = Runnable { hideAnimated() }

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context, intent: Intent?) {
            screenOn = intent?.action == Intent.ACTION_SCREEN_ON
            if (screenOn) drawText() else hide()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        handler = Handler(Looper.getMainLooper())
        live = java.lang.ref.WeakReference(this)
        startForeground(NOTIF_ID, buildNotification())
        try {
            registerReceiver(screenReceiver, IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_SCREEN_OFF)
            })
        } catch (_: Throwable) {
        }
        show()
        armNext()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val prefs = getSharedPreferences("baseera_capsule", Context.MODE_PRIVATE)
        // كل أمر كان بياخد نفس الطريق: إعادة ظهور بالأنيميشن وإعادة تسليح المنبه،
        // حتى لو مجرد تحديث للأرقام. عشان كده كانت بتتلخبط وتتقل.
        when (intent?.action) {
            ACTION_STOP -> {
                prefs.edit().putBoolean("on", false).apply()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_DHIKR -> {
                // الذكر مابيشغّلش كبسولة الصلاة: قبل كده كان بيكتب "on" = true، فأول ذكر
                // كان بيفتح كبسولة الصلاة للأبد حتى لو المستخدم قافلها.
                onDhikr(intent.getStringExtra("text") ?: "")
                return START_STICKY
            }
            ACTION_REFRESH -> {
                onRefresh()
                return START_STICKY
            }
            else -> {
                prefs.edit().putBoolean("on", true).apply()
                show()
            }
        }
        return START_STICKY
    }

    /** تحديث الداتا من غير ما نعيد النافذة ولا الأنيميشن ولا المنبه. */
    private fun onRefresh() {
        if (view == null) return
        resolve(true)
        drawText()
    }

    /** ذكر في نفس النافذة، من غير إعادة إنشائها. */
    private fun onDhikr(text: String) {
        if (text.isEmpty() || !canDraw()) return
        if (!ensureView()) return
        val v = view as? LinearLayout ?: return
        applyTint(v)
        val name = v.getChildAt(1) as? TextView
        if (name != null && name.text.toString() != text) name.text = text
        val time = v.getChildAt(2) as? TextView
        if (time != null && time.text.isNotEmpty()) time.text = ""
        v.animate().cancel()
        v.translationY = -dp(40).toFloat()
        v.alpha = 1f
        v.scaleY = 0.18f
        v.animate()
            .translationY(0f).scaleY(1f)
            .setDuration(IN_MS)
            .setInterpolator(android.view.animation.OvershootInterpolator(1.2f))
            .start()
        handler?.removeCallbacks(retract)
        handler?.removeCallbacks(tick)
        handler?.postDelayed(retract, HOLD_MS)
    }

    override fun onDestroy() {
        if (live?.get() === this) live = null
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

    /** بيقرا مواعيد اليوم مرة، ويفضل قارّها لحد ما الصلاة تعدّي أو الداتا تتحدّث. */
    private fun resolve(force: Boolean = false) {
        val now = System.currentTimeMillis()
        if (!force && evName != null && evAt > now && now - evLoadedAt < 3_600_000L) return
        evName = null
        evAt = 0L
        evLoadedAt = now
        val d = WidgetData.read(this) ?: return
        val fresh = WidgetData.nextNow(d) ?: return
        if (fresh.second <= 0L) return
        val raw = WidgetData.label(fresh.first)
        evName = if (raw.isEmpty() || raw == "الصلاة القادمة") "الصلاة الجاية" else raw
        evAt = fresh.second
    }

    /** النص اللي بتحمله الكبسولة، أو null لو مفيش حاجة تستاهل تظهر. */
    private fun label(): Pair<String, String>? {
        resolve()
        val name = evName ?: return null
        val left = evAt - System.currentTimeMillis()
        if (left <= -60_000L) return null
        return name to (if (left <= 60_000L) "دلوقتي" else secondsText(left))
    }

    /** تحت الساعة: دقايق:ثواني. فوقها: ساعات ودقايق (الثواني مش مفيدة هناك). */
    private fun secondsText(leftMs: Long): String {
        val h = leftMs / 3_600_000L
        val m = (leftMs % 3_600_000L) / 60_000L
        val s = (leftMs % 60_000L) / 1000L
        return if (h > 0L) WidgetData.ar("$h س $m د")
        else WidgetData.ar("$m:${s.toString().padStart(2, '0')}")
    }

    /** بينشئ النافذة مرة واحدة بس. */
    private fun ensureView(): Boolean {
        if (view != null) return true
        if (!canDraw()) return false
        val v = build()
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
        return try {
            wm?.addView(v, params)
            view = v
            tintCached = -1
            true
        } catch (_: Throwable) {
            view = null
            false
        }
    }

    /** تحديث النص بس: من غير إعادة بناء، ومن غير لمس النص لو ما اتغيّرش. */
    private fun drawText() {
        if (!ensureView()) {
            hide()
            return
        }
        val pair = label()
        if (pair == null) {
            hide()
            return
        }
        val v = view as? LinearLayout ?: return
        val (name, time) = pair
        val nameView = v.getChildAt(1) as? TextView
        if (nameView != null && nameView.text.toString() != name) nameView.text = name
        val timeView = v.getChildAt(2) as? TextView
        if (timeView != null && timeView.text.toString() != time) timeView.text = time
        lastTimeText = time
        val idx = tintIndex()
        if (idx != tintCached) applyTint(v)
    }

    /** بتنزل من فوق (مكان النوتش) وتكبر شوية، وتقعد ٨ ثواني وتنزل لوحدها. */
    private fun show() {
        if (!canDraw()) return
        resolve(true)
        if (label() == null) {
            hideAnimated()
            return
        }
        val first = view == null
        if (!ensureView()) return
        drawText()
        val v = view as? LinearLayout ?: return
        handler?.removeCallbacks(tick)
        handler?.removeCallbacks(retract)
        handler?.postDelayed(tick, 1_000L)
        handler?.postDelayed(retract, HOLD_MS)
        armNext()
        // لو الكبسولة ظاهرة خلاص، الداتا بس اللي تتغيّر — مش أنيميشن من الأول كل مرة.
        if (!first) return
        v.animate().cancel()
        // زي شق بيفتح: بتبدأ مضغوطة (مقفولة) وتفتح لطولها الطبيعي.
        v.translationY = -dp(40).toFloat()
        v.alpha = 1f
        v.scaleX = 1f
        v.scaleY = 0.18f
        v.animate()
            .translationY(0f).scaleY(1f)
            .setDuration(IN_MS)
            .setInterpolator(android.view.animation.OvershootInterpolator(1.2f))
            .start()
    }

    /** لون الكبسولة من الإعدادات. */
    private fun applyTint(v: LinearLayout) {
        val t = TINTS.getOrElse(tintIndex()) { TINTS[0] }
        (v.background as? GradientDrawable)?.let {
            it.setColor(Color.parseColor(t.bg))
            it.setStroke(dp(1), Color.parseColor(t.stroke))
        }
        (v.getChildAt(2) as? TextView)?.setTextColor(Color.parseColor(t.fg))
        tintCached = tintIndex()
    }

    private fun tintIndex(): Int =
        getSharedPreferences("baseera_capsule", Context.MODE_PRIVATE).getInt("tint", 0)

    // ——— منبه دقيق كل ربع ساعة، بيعيد تسليح نفسه بعد كل ظهور ———
    private fun alarmPending(): PendingIntent = PendingIntent.getBroadcast(
        this,
        7013,
        Intent(this, CapsuleTickReceiver::class.java),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
    )

    private fun armNext(force: Boolean = false) {
        try {
            val mgr = getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
            val pi = alarmPending()
            mgr.cancel(pi)
            val period = EVERY_MS
            val now = System.currentTimeMillis()
            var next = (now / period + 1) * period
            // وقت الصلاة نفسه أهم من الربع ساعة: الكبسولة لازم تنزل مع الأذان مش بعده.
            try {
                val d = WidgetData.read(this)
                val at = WidgetData.nextNow(d)?.second ?: 0L
                if (at > now && at < next) next = at
            } catch (_: Throwable) {
            }
            if (!force && next == armedAt) return
            armedAt = next
            try {
                mgr.setExactAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, next, pi)
            } catch (_: SecurityException) {
                mgr.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, next, pi)
            }
        } catch (_: Throwable) {
        }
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
        // لوجو التطبيق أول حاجة في الكبسولة.
        try {
            val logo = android.widget.ImageView(this)
            logo.setImageResource(R.drawable.logo)
            val lp = LinearLayout.LayoutParams(dp(20), dp(20))
            lp.setMargins(0, 0, dp(8), 0)
            root.addView(logo, lp)
        } catch (_: Throwable) {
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
            // أرقام بعرض واحد: الثواني ما بتزقّش اللي جنبها كل ثانية.
            paint.fontFeatureSettings = "tnum"
        })
        return root
    }

    /** تنزيل بأنيميشن لفوق وبعدين شيل النافذة. */
    private fun hideAnimated() {
        val v = view ?: return
        handler?.removeCallbacks(tick)
        handler?.removeCallbacks(retract)
        v.animate().cancel()
        v.animate()
            .translationY(-dp(72).toFloat()).alpha(0f)
            .setDuration(OUT_MS)
            .setInterpolator(DecelerateInterpolator())
            .withEndAction {
                hide()
                // لو الكبسولة نفسها مقفولة، الخدمة تقف بعد ما الذكر ينزل.
                val on = getSharedPreferences("baseera_capsule", Context.MODE_PRIVATE)
                    .getBoolean("on", false)
                if (!on) stopSelf()
            }
            .start()
    }

    private fun hide() {
        handler?.removeCallbacks(tick)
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
            val ch = NotificationChannel(CHANNEL, "بصيرة", NotificationManager.IMPORTANCE_MIN)
            ch.setShowBadge(false)
            ch.setSound(null, null)
            mgr.createNotificationChannel(ch)
        }
    }

    /** جملة قصيرة طبيعية للإشعار: «العصر بعد ٢٥ دقيقة» أو «حان وقت الظهر». */
    private fun sentence(): String {
        val pair = label() ?: return "الصلاة الجاية هتظهر فوق الشاشة"
        val time = pair.second
        return if (time == "دلوقتي") "حان وقت ${pair.first}" else "${pair.first} بعد $time"
    }

    private fun buildNotification(): android.app.Notification {
        notification()
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("بصيرة")
            .setContentText(sentence())
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setOngoing(true)
            .setContentIntent(open)
            .build()
    }

    data class Tint(val bg: String, val stroke: String, val fg: String)

    companion object {
        /** كل ربع ساعة. */
        const val EVERY_MS = 15L * 60L * 1000L
        const val HOLD_MS = 5_000L
        const val IN_MS = 280L
        const val OUT_MS = 220L

        /** نفس الترتيب والقيم في lib/capsule.dart — لو غيّرت هنا غيّر هناك. */
        val TINTS = listOf(
            Tint("#E61A231E", "#59D9B36A", "#D9B36A"),
            Tint("#E6122318", "#5959D98A", "#8FE0AE"),
            Tint("#E6101A24", "#595A9BD9", "#8FC2FF"),
            Tint("#E6181224", "#599B7FE0", "#C2A8FF"),
            Tint("#E61C1C1C", "#59FFFFFF", "#F2F2F2")
        )

        const val CHANNEL = "baseera_capsule"
        const val NOTIF_ID = 7801
        const val ACTION_STOP = "com.hematechno.baseera.CAPSULE_STOP"
        const val ACTION_REFRESH = "com.hematechno.baseera.CAPSULE_REFRESH"
        const val ACTION_DHIKR = "com.hematechno.baseera.CAPSULE_DHIKR"

        fun start(ctx: Context, tint: Int = 0) {
            try {
                ctx.getSharedPreferences("baseera_capsule", Context.MODE_PRIVATE).edit()
                    .putInt("tint", tint).apply()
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

        /** بينزّلها دلوقتي — اللي بينده منبه الربع ساعة. */
        fun showNow(ctx: Context) {
            try {
                val i = Intent(ctx, IslandCapsuleService::class.java)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    ctx.startForegroundService(i) else ctx.startService(i)
            } catch (_: Throwable) {
            }
        }

        /** ذكر فوق أي تطبيق بنفس النافذة اللي أثبتت إنها شغالة. بيرجع false لو مفيش إذن. */
        /** الخدمة الحيّة في نفس العملية: نداء مباشر بدل startForegroundService في كل مرة. */
        private var live: java.lang.ref.WeakReference<IslandCapsuleService>? = null

        fun showDhikr(ctx: Context, text: String): Boolean {
            val ok = try {
                android.provider.Settings.canDrawOverlays(ctx)
            } catch (_: Throwable) {
                false
            }
            if (!ok) return false
            live?.get()?.let {
                it.onDhikr(text)
                return true
            }
            return try {
                val i = Intent(ctx, IslandCapsuleService::class.java)
                    .setAction(ACTION_DHIKR).putExtra("text", text)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    ctx.startForegroundService(i) else ctx.startService(i)
                true
            } catch (_: Throwable) {
                false
            }
        }

        fun refresh(ctx: Context) {
            // بينادي كتير (كل تحديث للودجت). لو نادى start كان بيعيد show ويعيد المؤقت،
            // والكبسولة تفضل على الشاشة — وده اللي كان بيخليها «بتتأخر» في الاختفاء.
            try {
                if (!ctx.getSharedPreferences("baseera_capsule", Context.MODE_PRIVATE)
                        .getBoolean("on", false)
                ) return
                live?.get()?.let {
                    it.onRefresh()
                    return
                }
                val i = Intent(ctx, IslandCapsuleService::class.java).setAction(ACTION_REFRESH)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    ctx.startForegroundService(i) else ctx.startService(i)
            } catch (_: Throwable) {
            }
        }
    }
}

/** منبه الربع ساعة: بينده الخدمة تنزّل الكبسولة. */
class CapsuleTickReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent?) {
        try {
            val on = ctx.getSharedPreferences("baseera_capsule", Context.MODE_PRIVATE)
                .getBoolean("on", false)
            if (on) IslandCapsuleService.showNow(ctx)
        } catch (_: Throwable) {
        }
    }
}
