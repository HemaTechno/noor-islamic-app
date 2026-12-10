package com.hematechno.baseera

import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import org.json.JSONArray
import org.json.JSONObject

/**
 * What the phone actually allows, and what the app actually put in the system.
 *
 * The adhan used to fail with nothing to look at: the app said it scheduled, the phone said
 * nothing happened. Everything here is read back from the system itself, so the screen in the
 * settings shows the truth instead of the app's own intention.
 */
object AlarmDoctor {
    private const val PREFS = "FlutterSharedPreferences"
    private const val KEY_ARMED = "flutter.adhan_armed"
    private const val KEY_LAST = "flutter.adhan_last"

    fun prefs(ctx: Context) =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun am(ctx: Context) = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun nm(ctx: Context) =
        ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    /** Exact alarms: without this Android 12+ turns every prayer into an approximate one. */
    fun exactOk(ctx: Context): Boolean = try {
        if (Build.VERSION.SDK_INT >= 31) am(ctx).canScheduleExactAlarms() else true
    } catch (_: Throwable) {
        true
    }

    /** The exemption Huawei, Xiaomi and the rest need before they stop freezing the app. */
    fun batteryOk(ctx: Context): Boolean = try {
        val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        pm.isIgnoringBatteryOptimizations(ctx.packageName)
    } catch (_: Throwable) {
        true
    }

    fun notifOk(ctx: Context): Boolean = try {
        if (Build.VERSION.SDK_INT >= 24) nm(ctx).areNotificationsEnabled() else true
    } catch (_: Throwable) {
        true
    }

    /** Android 14 can refuse to let the adhan take the whole screen; the screen says so. */
    fun fullScreenOk(ctx: Context): Boolean = try {
        if (Build.VERSION.SDK_INT >= 34) nm(ctx).canUseFullScreenIntent() else true
    } catch (_: Throwable) {
        true
    }

    /** The next alarm the system itself holds for this app, whatever scheduled it. */
    fun nextSystemAlarm(ctx: Context): Long = try {
        am(ctx).nextAlarmClock?.triggerTime ?: 0L
    } catch (_: Throwable) {
        0L
    }

    fun state(ctx: Context): Map<String, Any?> = mapOf(
        "exact" to exactOk(ctx),
        "battery" to batteryOk(ctx),
        "notif" to notifOk(ctx),
        "fullScreen" to fullScreenOk(ctx),
        "sdk" to Build.VERSION.SDK_INT,
        "brand" to Build.MANUFACTURER,
        "nextSystemAlarm" to nextSystemAlarm(ctx),
        // The iqama and the dhikr pill have their own alarms; the screen says whether they
        // are armed, so "it did not work" can point at one of them instead of everything.
        "iqamaNext" to try {
            IqamaAlarm.nextAt(ctx)
        } catch (_: Throwable) {
            0L
        },
        "islandEvery" to try {
            ctx.getSharedPreferences("baseera_island", Context.MODE_PRIVATE).getLong("every_ms", 0L)
        } catch (_: Throwable) {
            0L
        },
        "armed" to armedJson(ctx),
        "last" to lastJson(ctx),
    )

    fun armedJson(ctx: Context): String = try {
        prefs(ctx).getString(KEY_ARMED, "{}") ?: "{}"
    } catch (_: Throwable) {
        "{}"
    }

    fun lastJson(ctx: Context): String = try {
        prefs(ctx).getString(KEY_LAST, "{}") ?: "{}"
    } catch (_: Throwable) {
        "{}"
    }

    /** Every alarm the app put in the system, kept so the screen can list them back. */
    fun recordArmed(ctx: Context, alarms: JSONArray, mode: String) {
        try {
            val o = JSONObject()
                .put("at", System.currentTimeMillis())
                .put("mode", mode)
                .put("alarms", alarms)
            prefs(ctx).edit().putString(KEY_ARMED, o.toString()).apply()
        } catch (_: Throwable) {
        }
    }

    /**
     * The adhan that just fired, and whether the app was on screen, in the background, or
     * killed: the one line that tells him which case the phone allowed.
     */
    fun recordFire(ctx: Context, prayer: String, at: Long) {
        try {
            val o = JSONObject()
                .put("at", at)
                .put("prayer", prayer)
                .put("state", AppAlive.state)
                .put("when", System.currentTimeMillis())
            prefs(ctx).edit().putString(KEY_LAST, o.toString()).apply()
        } catch (_: Throwable) {
        }
    }

    fun openSystem(ctx: Context, action: String, withPackage: Boolean): Boolean = try {
        val i = Intent(action)
        if (withPackage) i.data = Uri.parse("package:${ctx.packageName}")
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(i)
        true
    } catch (_: Throwable) {
        false
    }
}

/**
 * Whether the app's own process was up when an alarm fired. A fresh process starts as
 * "killed", which is exactly the case the phone keeps failing at.
 */
object AppAlive {
    @Volatile
    var state: String = "killed"
}
