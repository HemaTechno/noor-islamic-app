package com.hematechno.baseera

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

/**
 * شاشة «حان الآن أذان …» — نشاط نيتف خفيف، مش التطبيق.
 *
 * المشكلة اللي كانت: الإشعار كان بيفتح MainActivity، فالتليفون المقفول كان بيفتح التطبيق
 * كله على آخر تاب مفتوح. الشاشة دي بتطلع فوق شاشة القفل في أقل من ثانية، فيها اسم الصلاة
 * واللوجو وآية وزر إغلاق، وزرار الصوت بيكتم.
 */
class AdhanAlarmActivity : Activity() {
    private var stopped = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        // مقصود إننا مش بنفك قفل الشاشة: الشاشة بتظهر فوقه بس، والقفل بيفضل مكانه.
        setContentView(build())
    }

    /** زرار الصوت (توطية أو تعلية) بيكتم الأذان ويقفل الشاشة. */
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val k = event.keyCode
        if (k == KeyEvent.KEYCODE_VOLUME_UP || k == KeyEvent.KEYCODE_VOLUME_DOWN) {
            if (event.action == KeyEvent.ACTION_DOWN) {
                stopSound()
                finish()
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    private fun stopSound() {
        if (stopped) return
        stopped = true
        try {
            startService(
                Intent(this, AdhanService::class.java).setAction(AdhanService.ACTION_STOP)
            )
        } catch (_: Throwable) {
        }
    }

    private fun prayerName(): String {
        val key = intent.getStringExtra("prayer") ?: ""
        return if (key.isEmpty() || key == "test") "" else WidgetData.label(key)
    }

    private fun isIqama() = intent.getStringExtra("kind") == "iqama"

    private fun build(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(28), dp(64), dp(28), dp(40))
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.parseColor("#0A0D11"), Color.parseColor("#0F2A22"))
            )
        }
        try {
            val logo = ImageView(this)
            logo.setImageResource(R.drawable.logo)
            root.addView(logo, LinearLayout.LayoutParams(dp(84), dp(84)))
        } catch (_: Throwable) {
        }

        val name = prayerName()
        val headline = if (isIqama()) {
            if (name.isEmpty()) "حان وقت الإقامة" else "حان وقت إقامة $name"
        } else {
            if (name.isEmpty()) "حان الآن الأذان" else "حان الآن أذان $name"
        }
        root.addView(text(headline, 30f, "#F6F4EC", bold = true).apply {
            setPadding(0, dp(22), 0, dp(6))
            gravity = Gravity.CENTER
        })
        root.addView(text(
            if (isIqama()) "الله أكبر · قوموا للصلاة" else "الله أكبر · الله أكبر",
            15f, "#D9B36A"
        ).apply { gravity = Gravity.CENTER })

        // آية كاملة، من نص المصحف اللي جوّه التطبيق.
        val pick = (System.currentTimeMillis() / 86_400_000L % 4).toInt() + 1
        val ayah = try {
            getString(resources.getIdentifier("adhan_ayah_$pick", "string", packageName))
        } catch (_: Throwable) {
            ""
        }
        val ref = try {
            getString(resources.getIdentifier("adhan_ayah_ref_$pick", "string", packageName))
        } catch (_: Throwable) {
            ""
        }
        if (ayah.isNotEmpty()) {
            root.addView(text(ayah, 19f, "#F6F4EC", amiri = true).apply {
                setPadding(0, dp(46), 0, dp(10))
                gravity = Gravity.CENTER
            })
            root.addView(text(ref, 12f, "#9AA3A0").apply { gravity = Gravity.CENTER })
        }

        val spacer = View(this)
        root.addView(spacer, LinearLayout.LayoutParams(1, 0, 1f))

        root.addView(button("إغلاق الشاشة", "#233029", "#F6F4EC") { finish() })
        root.addView(button("إيقاف الأذان", "#0F5C4D", "#FFFFFF") {
            stopSound()
            finish()
        }.apply {
            (layoutParams as? LinearLayout.LayoutParams)?.topMargin = dp(10)
        })
        root.addView(text("زرار الصوت بيوقّف الأذان", 12f, "#9AA3A0").apply {
            gravity = Gravity.CENTER
            setPadding(0, dp(16), 0, 0)
        })
        return root
    }

    private fun text(s: String, size: Float, color: String, bold: Boolean = false, amiri: Boolean = false) =
        TextView(this).apply {
            text = s
            textSize = size
            setTextColor(Color.parseColor(color))
            typeface = if (amiri) amiriFace() else Typeface.create(
                if (bold) "sans-serif-medium" else "sans-serif", Typeface.NORMAL
            )
            setLineSpacing(dp(6).toFloat(), 1f)
        }

    private fun amiriFace(): Typeface = try {
        Typeface.createFromAsset(assets, "flutter_assets/assets/fonts/Amiri.ttf")
    } catch (_: Throwable) {
        Typeface.SERIF
    }

    private fun button(label: String, bg: String, fg: String, onClick: () -> Unit) =
        TextView(this).apply {
            text = label
            textSize = 17f
            gravity = Gravity.CENTER
            setTextColor(Color.parseColor(fg))
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            setPadding(0, dp(16), 0, dp(16))
            background = GradientDrawable().apply {
                cornerRadius = dp(18).toFloat()
                setColor(Color.parseColor(bg))
            }
            isClickable = true
            setOnClickListener { onClick() }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
        }

    private fun dp(n: Int): Int = (n * resources.displayMetrics.density).toInt()
}
