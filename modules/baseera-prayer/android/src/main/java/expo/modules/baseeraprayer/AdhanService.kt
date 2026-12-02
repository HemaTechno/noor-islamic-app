package expo.modules.baseeraprayer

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
import android.os.IBinder

/** Plays the adhan at alarm volume from a foreground service, fully offline, so it is never cut short or muted like a channel sound. */
class AdhanService : Service() {
  private var mp: MediaPlayer? = null
  private var iqamaAt = 0L
  private var prayerName = ""

  companion object {
    const val ACTION_STOP = "expo.modules.baseeraprayer.ADHAN_STOP"
    const val CHANNEL = "baseera_adhan_play"
    const val NOTIF_ID = 7050

    fun start(ctx: Context, title: String, body: String, sound: String, iqamaAt: Long = 0L) {
      val i = Intent(ctx, AdhanService::class.java).putExtra("title", title).putExtra("body", body).putExtra("sound", sound).putExtra("iqamaAt", iqamaAt)
      if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
    }
  }

  override fun onBind(intent: Intent?): IBinder? = null

  private fun channel() {
    if (Build.VERSION.SDK_INT >= 26) {
      val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
      if (nm.getNotificationChannel(CHANNEL) == null) {
        val ch = NotificationChannel(CHANNEL, "تشغيل الأذان", NotificationManager.IMPORTANCE_HIGH)
        ch.setSound(null, null)
        ch.enableVibration(false)
        ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        nm.createNotificationChannel(ch)
      }
    }
  }

  private fun build(title: String, body: String): Notification {
    val stop = PendingIntent.getService(this, 3, Intent(this, AdhanService::class.java).setAction(ACTION_STOP), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
    b.setSmallIcon(R.drawable.baseera_ic_moon)
      .setContentTitle(title)
      .setContentText(body)
      .setContentIntent(Core.launchIntent(this))
      .setOngoing(true)
      .setCategory(Notification.CATEGORY_ALARM)
      .setVisibility(Notification.VISIBILITY_PUBLIC)
    val act = Notification.Action.Builder(android.R.drawable.ic_media_pause, "إيقاف الأذان", stop).build()
    b.addAction(act)
    return b.build()
  }

  private fun fg(n: Notification) {
    try {
      if (Build.VERSION.SDK_INT >= 29) startForeground(NOTIF_ID, n, android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
      else startForeground(NOTIF_ID, n)
    } catch (e: Throwable) {}
  }

  private fun finish() {
    try { mp?.stop() } catch (e: Throwable) {}
    try { mp?.release() } catch (e: Throwable) {}
    mp = null
    try { stopForeground(true) } catch (e: Throwable) {}
    if (iqamaAt > 0L) { Core.iqamaNotify(this, prayerName, iqamaAt); iqamaAt = 0L }
    stopSelf()
  }

  override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
    if (intent?.action == ACTION_STOP) { finish(); return START_NOT_STICKY }
    val title = intent?.getStringExtra("title") ?: "الأذان"
    val body = intent?.getStringExtra("body") ?: ""
    val sound = intent?.getStringExtra("sound") ?: "adhan_1"
    iqamaAt = intent?.getLongExtra("iqamaAt", 0L) ?: 0L
    prayerName = title.replace("حان الآن موعد صلاة", "").trim()
    channel()
    fg(build(title, body))
    try { mp?.release() } catch (e: Throwable) {}
    mp = null
    try {
      val p = MediaPlayer()
      p.setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
      if (sound.startsWith("uri:")) p.setDataSource(this, Uri.parse(sound.substring(4)))
      else {
        val rn = Core.rawName(this, sound)
        val rid = if (rn == null) 0 else resources.getIdentifier(rn, "raw", packageName)
        if (rid == 0) { finish(); return START_NOT_STICKY }
        val afd = resources.openRawResourceFd(rid)
        p.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
        afd.close()
      }
      p.setWakeMode(this, android.os.PowerManager.PARTIAL_WAKE_LOCK)
      p.setOnCompletionListener { finish() }
      p.setOnErrorListener { _, _, _ -> finish(); true }
      p.prepare()
      p.start()
      mp = p
    } catch (e: Throwable) {
      finish()
    }
    return START_NOT_STICKY
  }

  override fun onDestroy() {
    try { mp?.release() } catch (e: Throwable) {}
    mp = null
    super.onDestroy()
  }
}
