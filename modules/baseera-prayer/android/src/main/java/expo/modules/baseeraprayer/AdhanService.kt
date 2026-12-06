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
  private var volumeRx: android.content.BroadcastReceiver? = null
  private var focusAm: android.media.AudioManager? = null
  private var focusListener: android.media.AudioManager.OnAudioFocusChangeListener? = null

  fun mute() { try { mp?.setVolume(0f, 0f) } catch (e: Throwable) {} }

  private fun screenIntent(): Intent =
    Intent(this, AdhanActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP).putExtra("prayer", prayerName)

  private fun watchVolume() {
    try {
      val rx = object : android.content.BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) { mute() }
      }
      val f = android.content.IntentFilter("android.media.VOLUME_CHANGED_ACTION")
      if (Build.VERSION.SDK_INT >= 33) registerReceiver(rx, f, Context.RECEIVER_NOT_EXPORTED) else registerReceiver(rx, f)
      volumeRx = rx
    } catch (e: Throwable) {}
  }

  companion object {
    const val ACTION_STOP = "expo.modules.baseeraprayer.ADHAN_STOP"
    const val CHANNEL = "baseera_adhan_play"
    const val NOTIF_ID = 7050
    const val ACTION_DONE = "expo.modules.baseeraprayer.ADHAN_DONE"
    @Volatile var running = false
    @Volatile var instance: AdhanService? = null

    fun muteNow() { try { instance?.mute() } catch (e: Throwable) {} }

    fun start(ctx: Context, title: String, body: String, sound: String, iqamaAt: Long = 0L) {
      val i = Intent(ctx, AdhanService::class.java).putExtra("title", title).putExtra("body", body).putExtra("sound", sound).putExtra("iqamaAt", iqamaAt)
      if (Build.VERSION.SDK_INT >= 26) {
        try { ctx.startForegroundService(i) } catch (e: Throwable) { ctx.startService(i) }
      } else ctx.startService(i)
    }
  }

  override fun onBind(intent: Intent?): IBinder? = null

  private fun channel() {
    if (Build.VERSION.SDK_INT >= 26) {
      val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
      if (nm.getNotificationChannel(CHANNEL) == null) {
        val ch = NotificationChannel(CHANNEL, "تشغيل الأذان", NotificationManager.IMPORTANCE_HIGH)
        ch.setSound(null, null)
        try { ch.setBypassDnd(true) } catch (e: Throwable) {}
        ch.enableVibration(false)
        ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        nm.createNotificationChannel(ch)
      }
    }
  }

  private fun build(title: String, body: String): Notification {
    val stop = PendingIntent.getService(this, 3, Intent(this, AdhanService::class.java).setAction(ACTION_STOP), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
    b.setSmallIcon(R.drawable.baseera_ic_notif).setLargeIcon(Core.logoBmp(this))
      .setContentTitle(title)
      .setContentText(body)
      .setContentIntent(Core.launchIntent(this))
      .setOngoing(true)
      .setCategory(Notification.CATEGORY_ALARM)
      .setFullScreenIntent(PendingIntent.getActivity(this, 5, screenIntent(), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE), true)
      .setVisibility(Notification.VISIBILITY_PUBLIC)
    val act = Notification.Action.Builder(android.graphics.drawable.Icon.createWithResource(this, R.drawable.baseera_mi_stop), "إيقاف الأذان", stop).build()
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
    try { volumeRx?.let { unregisterReceiver(it) } } catch (e: Throwable) {}
    volumeRx = null
    try { focusListener?.let { focusAm?.abandonAudioFocus(it) } } catch (e: Throwable) {}
    focusAm = null
    focusListener = null
    running = false
    instance = null
    try { sendBroadcast(Intent(ACTION_DONE).setPackage(packageName)) } catch (e: Throwable) {}
    try { stopForeground(true) } catch (e: Throwable) {}
    if (iqamaAt > 0L) { Core.iqamaNotify(this, prayerName, iqamaAt); iqamaAt = 0L }
    stopSelf()
  }

  override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
    if (intent?.action == ACTION_STOP) { finish(); return START_NOT_STICKY }
    val title = intent?.getStringExtra("title") ?: "الأذان"
    val body = intent?.getStringExtra("body") ?: ""
    val sound = intent?.getStringExtra("sound") ?: "adhan_9"
    iqamaAt = intent?.getLongExtra("iqamaAt", 0L) ?: 0L
    prayerName = title.replace("حان الآن موعد صلاة", "").trim()
    channel()
    // The adhan plays on the alarm stream, so silent mode and Do Not Disturb do not mute it.
    // Nothing global is changed here: no DND filter and no system volume.
    // ask for the alarm stream transiently so the adhan is not ducked under music
    try {
      val am = getSystemService(Context.AUDIO_SERVICE) as android.media.AudioManager
      val l = android.media.AudioManager.OnAudioFocusChangeListener { }
      am.requestAudioFocus(l, android.media.AudioManager.STREAM_ALARM, android.media.AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
      focusAm = am
      focusListener = l
    } catch (e: Throwable) {}
    running = true
    instance = this
    fg(build(title, body))
    if (LockOverlay.canDraw(this)) { try { startActivity(screenIntent()) } catch (e: Throwable) {} }
    watchVolume()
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
