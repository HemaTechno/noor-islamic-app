package com.hematechno.baseera

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.SystemClock

/// Posts the next dhikr pill and asks for the one after it. Inexact repeats on purpose: a
/// dhikr pill has no business holding an exact alarm the adhan needs.
class IslandReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val prefs = ctx.getSharedPreferences("baseera_island", Context.MODE_PRIVATE)
        val i = prefs.getInt("index", 0)
        val phrase = Island.phrase(i)
        // الأول نافذة الجزيرة اللي أثبتت إنها شغالة على تليفونه. لو مفيش إذن، إشعار.
        if (!IslandCapsuleService.showDhikr(ctx, phrase)) Island.show(ctx, phrase, i)
        prefs.edit().putInt("index", i + 1).apply()
        Island.arm(ctx)
    }
}

fun Island.arm(ctx: Context) {
    val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    val pi = pending(ctx)
    mgr.cancel(pi)
    val every = ctx.getSharedPreferences("baseera_island", Context.MODE_PRIVATE)
        .getLong("every_ms", 0L)
    if (every <= 0L) return
    val at = SystemClock.elapsedRealtime() + every
    // One exact wake-up at a time, re-armed by the receiver after each pill. An inexact repeat
    // is deferred by Doze and dropped outright by the aggressive ROMs, which is exactly how the
    // pill went missing on his phone.
    try {
        mgr.setExactAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, at, pi)
    } catch (_: SecurityException) {
        try {
            mgr.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, at, pi)
        } catch (_: Throwable) {
        }
    } catch (_: Throwable) {
    }
}

/// After a reboot the alarms are gone. The pill was never re-armed, so it stayed silent until
/// the app was opened again.
fun Island.rearmIfOn(ctx: Context) {
    val every = ctx.getSharedPreferences("baseera_island", Context.MODE_PRIVATE)
        .getLong("every_ms", 0L)
    if (every > 0L) Island.arm(ctx)
}

fun Island.disarm(ctx: Context) {
    val mgr = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    mgr.cancel(pending(ctx))
    ctx.getSharedPreferences("baseera_island", Context.MODE_PRIVATE).edit().putLong("every_ms", 0L).apply()
}

private fun pending(ctx: Context): PendingIntent = PendingIntent.getBroadcast(
    ctx,
    7012,
    Intent(ctx, IslandReceiver::class.java),
    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
)
