package expo.modules.baseeraprayer

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.MediaPlayer
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import org.json.JSONArray
import org.json.JSONObject

/** Shared state for the Quran player: one MediaPlayer, one MediaSession, one MediaStyle notification. */
object QuranMedia {
  class Track(val uri: String, val title: String, val artist: String)

  var tracks: List<Track> = emptyList()
  var index = 0
  var playing = false
  var prepared = false
  var durationMs = 0
  var player: MediaPlayer? = null
  var session: MediaSession? = null
  var focus: Any? = null

  fun state(): JSONObject {
    val o = JSONObject()
    o.put("playing", playing)
    o.put("index", index)
    o.put("position", if (player != null && prepared) player!!.currentPosition else 0)
    o.put("duration", if (prepared) durationMs else 0)
    o.put("ready", prepared)
    o.put("count", tracks.size)
    return o
  }

  fun readTracks(json: String): List<Track> {
    val out = ArrayList<Track>()
    try {
      val a = JSONArray(json)
      for (i in 0 until a.length()) {
        val o = a.getJSONObject(i)
        out.add(Track(o.optString("uri"), o.optString("title"), o.optString("artist")))
      }
    } catch (e: Throwable) {}
    return out
  }
}

class QuranMediaService : Service() {
  companion object {
    const val CHANNEL = "baseera_quran_media"
    const val NOTIF_ID = 7601
    const val ACTION_START = "expo.modules.baseeraprayer.QURAN_START"
    const val ACTION_TOGGLE = "expo.modules.baseeraprayer.QURAN_TOGGLE"
    const val ACTION_NEXT = "expo.modules.baseeraprayer.QURAN_NEXT"
    const val ACTION_PREV = "expo.modules.baseeraprayer.QURAN_PREV"
    const val ACTION_STOP = "expo.modules.baseeraprayer.QURAN_STOP"
    const val ACTION_PLAY_NATIVE = "expo.modules.baseeraprayer.QURAN_PLAY_NATIVE"
    const val EXTRA_PAYLOAD = "payload"
    const val EXTRA_INDEX = "index"
    const val EXTRA_RECITER = "reciter"
    const val EXTRA_SURAH = "surah"
  }

  private var nm: NotificationManager? = null
  private var audioManager: AudioManager? = null
  private var focusRequest: AudioFocusRequest? = null
  private var wake: PowerManager.WakeLock? = null

  override fun onBind(intent: Intent?): IBinder? = null

  private fun prefs() = getSharedPreferences("baseera_quran_last", Context.MODE_PRIVATE)

  override fun onCreate() {
    super.onCreate()
    nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
    createChannel()
    buildSession()
  }

  private fun createChannel() {
    if (Build.VERSION.SDK_INT >= 26 && nm?.getNotificationChannel(CHANNEL) == null) {
      val ch = NotificationChannel(CHANNEL, "تشغيل القرآن", NotificationManager.IMPORTANCE_LOW)
      ch.setShowBadge(false)
      ch.setSound(null, null)
      nm?.createNotificationChannel(ch)
    }
  }

  private fun buildSession() {
    if (QuranMedia.session != null) return
    val s = MediaSession(this, "baseera-quran")
    s.setFlags(MediaSession.FLAG_HANDLES_MEDIA_BUTTONS or MediaSession.FLAG_HANDLES_TRANSPORT_CONTROLS)
    s.setCallback(object : MediaSession.Callback() {
      override fun onPlay() { resume() }
      override fun onPause() { pause() }
      override fun onSkipToNext() { next() }
      override fun onSkipToPrevious() { prev() }
      override fun onSeekTo(pos: Long) {
        try { QuranMedia.player?.seekTo(pos.toInt()); pushState(); publish() } catch (e: Throwable) {}
      }
      override fun onStop() { stopAll() }
    })
    try { s.setSessionActivity(Core.launchIntent(this)) } catch (e: Throwable) {}
    try {
      s.setPlaybackToLocal(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
    } catch (e: Throwable) {}
    s.isActive = true
    QuranMedia.session = s
  }

  private fun restoreLast(): Boolean {
    if (QuranMedia.tracks.isNotEmpty()) return true
    val sp = prefs()
    val saved = QuranMedia.readTracks(sp.getString("payload", "") ?: "")
    if (saved.isNotEmpty()) {
      QuranMedia.tracks = saved
      QuranMedia.index = sp.getInt("index", 0).coerceIn(0, saved.size - 1)
      return true
    }
    val l = ExtraWidgets.lastList(this)
    if (l.first.isEmpty()) return false
    QuranMedia.tracks = l.first
    QuranMedia.index = l.second
    return true
  }

  /** Rebuilds the playlist for one reciter straight from the built-in catalog: no app needed. */
  private fun playNative(reciterId: String, surah: Int) {
    val list = QuranCatalog.tracks(this, reciterId)
    QuranMedia.tracks = list
    val payload = JSONArray()
    list.forEach { t ->
      payload.put(JSONObject().put("uri", t.uri).put("title", t.title).put("artist", t.artist))
    }
    prefs().edit()
      .putString("payload", payload.toString())
      .putString("reciter", reciterId)
      .putInt("surah", surah)
      .putInt("index", (surah - 1).coerceIn(0, list.size - 1))
      .putBoolean("playing", true)
      .apply()
    open(surah - 1, true)
  }

  override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
    if (intent == null) {
      // Android restarted the service after the process was killed: pick the surah up where it stopped.
      if (!restoreLast()) { stopSelf(); return START_NOT_STICKY }
      val sp = prefs()
      open(sp.getInt("index", 0), sp.getBoolean("playing", false), sp.getInt("pos", 0))
      return START_STICKY
    }
    val act = intent.action
    if (act != null && act != ACTION_START && act != ACTION_STOP && act != ACTION_PLAY_NATIVE) {
      // started from a widget button: make sure we are foreground and have a playlist
      if (!restoreLast()) {
        try { startForegroundCompat(build()) } catch (e: Throwable) {}
        try { stopForeground(true) } catch (e: Throwable) {}
        stopSelf()
        return START_NOT_STICKY
      }
    }
    when (act) {
      ACTION_START -> {
        val payload = intent.getStringExtra(EXTRA_PAYLOAD) ?: ""
        prefs().edit().putString("payload", payload).apply()
        QuranMedia.tracks = QuranMedia.readTracks(payload)
        open(intent.getIntExtra(EXTRA_INDEX, 0), true)
      }
      ACTION_PLAY_NATIVE -> {
        val rec = intent.getStringExtra(EXTRA_RECITER) ?: (prefs().getString("reciter", null) ?: QuranCatalog.RECITERS[0].id)
        playNative(rec, intent.getIntExtra(EXTRA_SURAH, 1))
      }
      ACTION_TOGGLE -> {
        if (!restoreLast()) { stopSelf(); return START_NOT_STICKY }
        if (QuranMedia.playing) pause() else resume()
      }
      ACTION_NEXT -> { if (!restoreLast()) { stopSelf(); return START_NOT_STICKY }; next() }
      ACTION_PREV -> { if (!restoreLast()) { stopSelf(); return START_NOT_STICKY }; prev() }
      ACTION_STOP -> { stopAll(); return START_NOT_STICKY }
    }
    return START_STICKY
  }

  private fun open(i: Int, autoPlay: Boolean, seekMs: Int = 0, alt: Boolean = false) {
    if (QuranMedia.tracks.isEmpty()) return
    val idx = ((i % QuranMedia.tracks.size) + QuranMedia.tracks.size) % QuranMedia.tracks.size
    QuranMedia.index = idx
    prefs().edit().putInt("index", idx).apply()
    val t = QuranMedia.tracks[idx]
    try { QuranMedia.player?.release() } catch (e: Throwable) {}
    QuranMedia.prepared = false
    QuranMedia.durationMs = 0
    val mp = MediaPlayer()
    mp.setAudioAttributes(
      AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()
    )
    mp.setOnPreparedListener {
      QuranMedia.prepared = true
      QuranMedia.durationMs = it.duration
      if (seekMs > 0) { try { it.seekTo(seekMs) } catch (e: Throwable) {} }
      if (autoPlay) start() else publish()
    }
    mp.setOnCompletionListener {
      QuranMedia.playing = false
      next()
    }
    mp.setOnErrorListener { _, _, _ ->
      QuranMedia.playing = false
      // one retry on the backup host before giving up on the surah
      val rec = prefs().getString("reciter", null)
      if (!alt && rec != null && t.uri.startsWith("http")) {
        try {
          val altUrl = QuranCatalog.altUri(this, rec, idx + 1)
          val list = QuranMedia.tracks.toMutableList()
          list[idx] = QuranMedia.Track(altUrl, t.title, t.artist)
          QuranMedia.tracks = list
          open(idx, autoPlay, seekMs, true)
          return@setOnErrorListener true
        } catch (e: Throwable) {}
      }
      publish()
      true
    }
    try {
      if (t.uri.startsWith("http")) mp.setDataSource(t.uri) else mp.setDataSource(t.uri)
      mp.prepareAsync()
    } catch (e: Throwable) {
      QuranMedia.playing = false
      publish()
      return
    }
    QuranMedia.player = mp
    try { QuranMedia.session?.isActive = true } catch (e: Throwable) {}
    startForegroundCompat(build())
  }

  private fun requestFocus(): Boolean {
    val am = audioManager ?: return true
    return try {
      if (Build.VERSION.SDK_INT >= 26) {
        val attrs = AudioAttributes.Builder()
          .setUsage(AudioAttributes.USAGE_MEDIA)
          .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
          .build()
        focusRequest?.let { am.requestAudioFocus(it); return true }
        val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
          .setAudioAttributes(attrs)
          .setOnAudioFocusChangeListener { change ->
            if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) pause()
          }
          .build()
        focusRequest = req
        am.requestAudioFocus(req) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
      } else {
        @Suppress("DEPRECATION")
        am.requestAudioFocus(null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
      }
    } catch (e: Throwable) { true }
  }

  /** Keeps the CPU awake while a surah streams, so playback survives the screen going off and the app being closed. */
  private fun holdWake() {
    try {
      if (wake == null) {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wake = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "baseera:quran")
        wake?.setReferenceCounted(false)
      }
      if (wake?.isHeld == false) wake?.acquire(3 * 60 * 60 * 1000L)
    } catch (e: Throwable) {}
  }

  private fun dropWake() {
    try { if (wake?.isHeld == true) wake?.release() } catch (e: Throwable) {}
  }

  private fun start() {
    try { requestFocus() } catch (e: Throwable) {}
    val mp = QuranMedia.player
    var ok = true
    try { mp?.start() } catch (e: Throwable) { ok = false }
    if (!ok || mp == null) {
      // the player got into a bad state (long pause, route change): rebuild it at the same spot
      val pos = try { if (QuranMedia.prepared) mp?.currentPosition ?: 0 else 0 } catch (e: Throwable) { 0 }
      open(QuranMedia.index, true, pos)
      return
    }
    QuranMedia.playing = true
    holdWake()
    prefs().edit().putBoolean("playing", true).apply()
    pushState()
    publish()
    try { tickH.removeCallbacks(tick); tickH.postDelayed(tick, 1000) } catch (e: Throwable) {}
  }

  private val tickH = android.os.Handler(android.os.Looper.getMainLooper())
  private val tick = object : Runnable {
    override fun run() {
      if (!QuranMedia.playing) return
      try {
        // the lock screen scrubber reads the session, so the position has to be pushed every second
        pushState()
        val pos = try { QuranMedia.player?.currentPosition ?: 0 } catch (e: Throwable) { 0 }
        prefs().edit().putInt("pos", pos).apply()
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (pm.isInteractive) ExtraWidgets.tickProgress(this@QuranMediaService)
      } catch (e: Throwable) {}
      tickH.postDelayed(this, 1000)
    }
  }

  private fun resume() {
    if (QuranMedia.player == null) { if (QuranMedia.tracks.isNotEmpty()) open(QuranMedia.index, true); return }
    if (!QuranMedia.prepared) { open(QuranMedia.index, true); return }
    start()
  }

  private fun pause() {
    try { QuranMedia.player?.pause() } catch (e: Throwable) {}
    QuranMedia.playing = false
    dropWake()
    prefs().edit().putBoolean("playing", false).apply()
    pushState()
    publish()
  }

  private fun next() { open(QuranMedia.index + 1, true) }
  private fun prev() { open(QuranMedia.index - 1, true) }

  fun stopAll() {
    try { QuranMedia.player?.stop() } catch (e: Throwable) {}
    try { QuranMedia.player?.release() } catch (e: Throwable) {}
    QuranMedia.player = null
    QuranMedia.playing = false
    QuranMedia.prepared = false
    dropWake()
    prefs().edit().putBoolean("playing", false).putInt("pos", 0).apply()
    pushState()
    try { ExtraWidgets.quran(this) } catch (e: Throwable) {}
    try { QuranMedia.session?.isActive = false } catch (e: Throwable) {}
    try { stopForeground(true) } catch (e: Throwable) {}
    try { nm?.cancel(NOTIF_ID) } catch (e: Throwable) {}
    stopSelf()
  }

  private fun pushState() {
    val s = QuranMedia.session ?: return
    val actions = PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or
      PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_SKIP_TO_NEXT or
      PlaybackState.ACTION_SKIP_TO_PREVIOUS or PlaybackState.ACTION_SEEK_TO or PlaybackState.ACTION_STOP
    val pos = if (QuranMedia.prepared) (QuranMedia.player?.currentPosition ?: 0).toLong() else 0L
    val st = PlaybackState.Builder()
      .setActions(actions)
      .setState(if (QuranMedia.playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED, pos, if (QuranMedia.playing) 1f else 0f)
      .build()
    s.setPlaybackState(st)
    val t = QuranMedia.tracks.getOrNull(QuranMedia.index) ?: return
    val md = MediaMetadata.Builder()
      .putString(MediaMetadata.METADATA_KEY_TITLE, t.title)
      .putString(MediaMetadata.METADATA_KEY_ARTIST, t.artist)
      .putString(MediaMetadata.METADATA_KEY_ALBUM, "بصيرة — القرآن الكريم")
      .putLong(MediaMetadata.METADATA_KEY_DURATION, QuranMedia.durationMs.toLong())
      .build()
    s.setMetadata(md)
  }

  private fun icon(): Bitmap? = try {
    BitmapFactory.decodeResource(resources, R.drawable.baseera_ic_moon)
  } catch (e: Throwable) { null }

  private fun act(action: String): PendingIntent {
    val i = Intent(this, QuranMediaService::class.java).setAction(action)
    val flags = PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
    return PendingIntent.getService(this, action.hashCode(), i, flags)
  }

  private fun picker(code: Int): PendingIntent {
    val i = Intent(this, QuranPickerActivity::class.java)
      .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
    return PendingIntent.getActivity(this, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
  }

  private fun build(): Notification {
    val t = QuranMedia.tracks.getOrNull(QuranMedia.index)
    val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
    b.setSmallIcon(R.drawable.baseera_ic_notif)
      .setContentTitle(t?.title ?: "تلاوة القرآن")
      .setContentText(t?.artist ?: "بصيرة")
      .setContentIntent(Core.launchIntent(this))
      .setVisibility(Notification.VISIBILITY_PUBLIC)
      .setCategory(Notification.CATEGORY_TRANSPORT)
      .setColor(0xFF4FE3BF.toInt())
      .setOnlyAlertOnce(true)
      .setOngoing(QuranMedia.playing)
      .setShowWhen(false)
    val art = icon()
    if (art != null) b.setLargeIcon(art) else Core.logoBmp(this)?.let { b.setLargeIcon(it) }
    val ic = { id: Int -> android.graphics.drawable.Icon.createWithResource(this, id) }
    b.addAction(Notification.Action.Builder(ic(R.drawable.baseera_mi_prev), "السابق", act(ACTION_PREV)).build())
    b.addAction(Notification.Action.Builder(ic(if (QuranMedia.playing) R.drawable.baseera_mi_pause else R.drawable.baseera_mi_play), if (QuranMedia.playing) "إيقاف مؤقت" else "تشغيل", act(ACTION_TOGGLE)).build())
    b.addAction(Notification.Action.Builder(ic(R.drawable.baseera_mi_next), "التالي", act(ACTION_NEXT)).build())
    b.addAction(Notification.Action.Builder(ic(R.drawable.baseera_ic_moon), "السور", picker(7611)).build())
    b.addAction(Notification.Action.Builder(ic(R.drawable.baseera_mi_close), "إغلاق", act(ACTION_STOP)).build())
    val style = Notification.MediaStyle()
    QuranMedia.session?.let { style.setMediaSession(it.sessionToken) }
    style.setShowActionsInCompactView(0, 1, 2)
    b.setStyle(style)
    return b.build()
  }

  private fun startForegroundCompat(n: Notification) {
    try {
      if (Build.VERSION.SDK_INT >= 29) startForeground(NOTIF_ID, n, android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
      else startForeground(NOTIF_ID, n)
    } catch (e: Throwable) {}
  }

  private fun publish() {
    try { pushState() } catch (e: Throwable) {}
    try { ExtraWidgets.quran(this) } catch (e: Throwable) {}
    try {
      val n = build()
      if (QuranMedia.player != null) { startForegroundCompat(n); try { nm?.notify(NOTIF_ID, n) } catch (e: Throwable) {} } else nm?.notify(NOTIF_ID, n)
    } catch (e: Throwable) {}
  }
}
