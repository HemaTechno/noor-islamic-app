package expo.modules.baseeraprayer

import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import com.k2fsa.sherpa.onnx.OfflineModelConfig
import com.k2fsa.sherpa.onnx.OfflineRecognizer
import com.k2fsa.sherpa.onnx.OfflineRecognizerConfig
import com.k2fsa.sherpa.onnx.OfflineZipformerCtcModelConfig

/**
 * Offline recitation recognizer. The mic is cut into phrases at pauses: a finished phrase is decoded once and kept,
 * only the phrase being spoken is re-decoded live, so the delay stays small however long the recitation is.
 */
object Tarteel {
  private const val RATE = 16000
  private const val MAX_SECONDS = 300
  // a phrase needs at least this many voiced 100 ms frames, so a click, breath, cough or the app's own beep is never decoded (the model invents words for noise)
  private const val MIN_VOICE = 2
  private var rec: OfflineRecognizer? = null
  private var ar: AudioRecord? = null
  private var buf = FloatArray(RATE * 30)
  private var len = 0
  private var segStart = 0
  private var segVoice = 0
  private var silentRun = 0
  private var floor = 0.02f
  private val pending = ArrayList<IntArray>()
  private val committed = ArrayList<String>()
  @Volatile private var finalized = false
  @Volatile private var recording = false
  @Volatile private var liveText = ""
  @Volatile private var level = 0f
  @Volatile private var err = ""
  private var reader: Thread? = null
  private var decoder: Thread? = null
  private val lock = Any()
  private val decodeLock = Any()
  private var hp = 0f
  private var prevIn = 0f
  private val gain = 2.0f

  @Synchronized fun init(dir: String): String {
    if (rec != null) return ""
    return try {
      val d = if (dir.endsWith("/")) dir else "$dir/"
      val m = OfflineModelConfig()
      m.zipformerCtc = OfflineZipformerCtcModelConfig(model = d + "model.int8.onnx")
      m.tokens = d + "tokens.txt"
      m.numThreads = minOf(4, maxOf(2, Runtime.getRuntime().availableProcessors() / 2))
      m.provider = "cpu"
      val cfg = OfflineRecognizerConfig()
      cfg.modelConfig = m
      val r = OfflineRecognizer(null, cfg)
      rec = r
      // warm up so the first real phrase is not slow
      try { decode(FloatArray(RATE) { i -> if (i % 50 < 25) 0.05f else -0.05f }) } catch (e: Throwable) {}
      ""
    } catch (e: Throwable) { "init: " + (e.message ?: e.javaClass.simpleName) }
  }

  fun ready() = rec != null

  // the recognizer is not thread safe: one decode at a time, whichever thread asks for it
  private fun decode(samples: FloatArray): String = synchronized(decodeLock) { decodeInner(samples) }

  private fun decodeInner(samples: FloatArray): String {
    val r = rec ?: return ""
    if (samples.size < RATE / 4) return ""
    // quiet phone mics: lift the level before recognition, but never amplify a nearly silent phrase up to full scale
    var peak = 0f
    for (v in samples) { val a = Math.abs(v); if (a > peak) peak = a }
    if (peak in 0.002f..0.2f) { val g = minOf(4f, 0.3f / peak); for (i in samples.indices) samples[i] *= g }
    val s = r.createStream()
    return try {
      s.acceptWaveform(samples, RATE)
      r.decode(s)
      // the model completes known ayahs past what was said: a phrase cannot hold more words than the audio can (about 4.5 words a second)
      val t = r.getResult(s).text.trim()
      val ws = t.split(Regex("\\s+")).filter { it.isNotEmpty() }
      val cap = Math.ceil(samples.size / RATE.toDouble() * 4.5).toInt() + 1
      if (ws.size > cap) ws.take(cap).joinToString(" ") else t
    } finally { s.release() }
  }

  private fun slice(a: Int, b: Int): FloatArray = synchronized(lock) { buf.copyOfRange(a, minOf(b, len)) }

  fun start(): String {
    if (recording) return ""
    if (rec == null) return "model not loaded"
    return try {
      val min = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
      val a = AudioRecord(MediaRecorder.AudioSource.MIC, RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(min, RATE))
      if (a.state != AudioRecord.STATE_INITIALIZED) { a.release(); return "mic not available" }
      synchronized(lock) { len = 0; segStart = 0; segVoice = 0; silentRun = 0; pending.clear(); committed.clear() }
      floor = 0.02f
      liveText = ""; level = 0f; err = ""; finalized = false
      ar = a
      recording = true
      a.startRecording()
      reader = Thread {
        val sh = ShortArray(RATE / 10)
        while (recording) {
          val n = a.read(sh, 0, sh.size)
          if (n <= 0) continue
          var sum = 0.0
          synchronized(lock) {
            if (len + n > buf.size) {
              if (buf.size >= RATE * MAX_SECONDS) { recording = false; return@synchronized }
              buf = buf.copyOf(minOf(buf.size * 2, RATE * MAX_SECONDS))
            }
            for (i in 0 until n) {
              // one-pole high-pass (~80 Hz) kills handling rumble and DC, then a fixed 2x lift with a hard clip
              val raw = sh[i] / 32768f
              hp = raw - prevIn + 0.99f * hp
              prevIn = raw
              var f = hp * gain
              if (f > 1f) f = 1f else if (f < -1f) f = -1f
              buf[len + i] = f
              sum += (f * f).toDouble()
            }
            len += n
            val rms = Math.sqrt(sum / n).toFloat()
            level = rms
            floor = maxOf(0.0015f, minOf(rms, floor * 1.01f))
            val voice = rms > maxOf(0.0045f, floor * 2.5f)
            if (voice) { segVoice++; silentRun = 0 } else silentRun++
            if (segVoice > 0 && silentRun >= 3) {
              if (segVoice >= MIN_VOICE) pending.add(intArrayOf(segStart, len))
              segStart = len; segVoice = 0; silentRun = 0
            } else if (segVoice == 0) {
              segStart = maxOf(segStart, len - RATE / 4)
            } else if (len - segStart > RATE * 10) {
              if (segVoice >= MIN_VOICE) pending.add(intArrayOf(segStart, len))
              segStart = len; segVoice = 0; silentRun = 0
            }
          }
        }
      }.also { it.start() }
      decoder = Thread {
        var lastLen = 0
        while (recording) {
          try { Thread.sleep(80) } catch (e: Throwable) {}
          try {
            val job = synchronized(lock) { if (pending.isNotEmpty()) pending.removeAt(0) else null }
            if (job != null) {
              val t = decode(slice(job[0], job[1]))
              synchronized(lock) { if (t.isNotEmpty()) committed.add(t) }
              liveText = ""; lastLen = 0
              continue
            }
            val (s0, n, v) = synchronized(lock) { Triple(segStart, len, segVoice) }
            // the live tail is re-decoded as it grows, so it is capped to the last few seconds: decoding the whole
            // segment every time is quadratic work and is what made the app fall behind and freeze
            if (v >= MIN_VOICE && n - s0 - lastLen >= RATE * 3 / 5) {
              lastLen = n - s0
              val from = maxOf(s0, n - RATE * 8)
              val lt = decode(slice(from, n))
              // a decode that finishes after the stop must not add its text again (it would duplicate the tail)
              if (recording && !finalized) liveText = lt
            }
          } catch (e: Throwable) { err = e.message ?: "decode" }
        }
      }.also { it.start() }
      ""
    } catch (e: Throwable) { recording = false; "start: " + (e.message ?: e.javaClass.simpleName) }
  }

  private fun fullText(): String = synchronized(lock) { (if (finalized) committed else committed + liveText).filter { it.isNotEmpty() }.joinToString(" ") }

  /** Live text so far, and the mic level 0..1. */
  fun poll(): String = "{\"text\":" + org.json.JSONObject.quote(fullText()) + ",\"fixed\":" + org.json.JSONObject.quote(synchronized(lock) { committed.filter { it.isNotEmpty() }.joinToString(" ") }) + ",\"level\":" + String.format(java.util.Locale.US, "%.3f", minOf(1f, level * 8f)) + ",\"rec\":" + recording + ",\"err\":" + org.json.JSONObject.quote(err) + "}"

  /** Stops the mic and returns the final text (runs on the caller's background thread). */
  fun stop(): String {
    recording = false
    finalized = true
    try { reader?.join(1500) } catch (e: Throwable) {}
    try { decoder?.join(3000) } catch (e: Throwable) {}
    try { ar?.stop() } catch (e: Throwable) {}
    try { ar?.release() } catch (e: Throwable) {}
    ar = null
    try {
      val jobs = synchronized(lock) { val l = ArrayList(pending); pending.clear(); l }
      for (j in jobs) { val t = decode(slice(j[0], j[1])); if (t.isNotEmpty()) synchronized(lock) { committed.add(t) } }
      val (s0, n, v) = synchronized(lock) { Triple(segStart, len, segVoice) }
      liveText = ""
      if (v >= MIN_VOICE) { val t = decode(slice(s0, n)); if (t.isNotEmpty()) synchronized(lock) { committed.add(t) } }
    } catch (e: Throwable) { err = e.message ?: "decode" }
    return fullText()
  }

  fun cancel() {
    recording = false
    try { ar?.stop() } catch (e: Throwable) {}
    try { ar?.release() } catch (e: Throwable) {}
    ar = null
  }
}
