package com.hematechno.baseera

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/// The iqama fires on its own alarm. The countdown card in the shade only counts: when it
/// reached zero nothing played and nothing took the screen, so on his phone the iqama looked
/// like it did not work at all. This is the alarm that makes it a real moment.
class IqamaReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent?) {
        val prayer = intent?.getStringExtra("prayer").orEmpty()
        val sound = intent?.getStringExtra("sound") ?: "iqama_tone"
        val played = try {
            if (sound == "none") false else AdhanService.play(ctx, sound, false)
        } catch (_: Throwable) {
            false
        }
        try {
            PrayerNotif.iqamaNow(ctx, WidgetData.label(prayer), !played)
        } catch (_: Throwable) {
        }
        // The countdown card has done its job; the standing card moves on to the next prayer.
        try {
            PrayerNotif.clearIqama(ctx)
        } catch (_: Throwable) {
        }
        try {
            PrayerNotif.updateStatus(ctx)
        } catch (_: Throwable) {
        }
    }
}

/// One exact alarm per iqama, straight from the plan the app leaves behind, so the iqama still
/// arrives with the app shut and after a reboot.
object IqamaAlarm {
    private const val BASE = 4600
    private const val MAX = 40

    private fun show(ctx: Context): PendingIntent = PendingIntent.getActivity(
        ctx,
        4599,
        Intent(ctx, MainActivity::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun pending(
        ctx: Context,
        slot: Int,
        key: String,
        sound: String,
        at: Long
    ): PendingIntent = PendingIntent.getBroadcast(
        ctx,
        BASE + slot,
        Intent(ctx, IqamaReceiver::class.java)
            .setAction("com.hematechno.baseera.IQAMA_$slot")
            .putExtra("prayer", key)
            .putExtra("sound", sound)
            .putExtra("at", at),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    fun arm(ctx: Context) {
        val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val d = WidgetData.read(ctx)
        val arr = d?.optJSONArray("iqamaPlan")
        val now = System.currentTimeMillis()
        val count = if (arr == null) 0 else minOf(arr.length(), MAX)
        val exact = try {
            AlarmDoctor.exactOk(ctx)
        } catch (_: Throwable) {
            true
        }
        for (i in 0 until MAX) {
            val pi = pending(ctx, i, "", "", 0L)
            if (i >= count) {
                try {
                    mgr.cancel(pi)
                } catch (_: Throwable) {
                }
                continue
            }
            val e = arr!!.optJSONObject(i) ?: continue
            val at = e.optLong("at", 0L)
            val key = e.optString("key", "")
            val sound = e.optString("sound", "iqama_tone")
            val real = pending(ctx, i, key, sound, at)
            if (at <= now + 2_000L) {
                try {
                    mgr.cancel(real)
                } catch (_: Throwable) {
                }
                continue
            }
            try {
                if (exact) {
                    mgr.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, real)
                } else {
                    mgr.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, real)
                }
            } catch (_: SecurityException) {
                try {
                    mgr.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, real)
                } catch (_: Throwable) {
                }
            } catch (_: Throwable) {
            }
        }
    }

    /// For the diagnostics screen: the next armed iqama, if there is one.
    fun nextAt(ctx: Context): Long {
        val d = WidgetData.read(ctx) ?: return 0L
        val arr = d.optJSONArray("iqamaPlan") ?: return 0L
        val now = System.currentTimeMillis()
        var best = 0L
        for (i in 0 until minOf(arr.length(), MAX)) {
            val at = arr.optJSONObject(i)?.optLong("at", 0L) ?: 0L
            if (at > now && (best == 0L || at < best)) best = at
        }
        return best
    }
}
