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
  // longest stretch of speech handed to the model in one go. Beyond about six seconds the decoder starts dropping
  // the words at the head of the stretch, and the head of a stretch is exactly where the basmala sits.
  private const val SEG_MAX = 6
  // at the cap, look this many seconds back for the quietest gap and cut there instead of cutting mid-word
  private const val SEG_TAIL = 3
  private const val SEG_MIN = 1.5f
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
  // The level that reaches the model depends on how far the phone is held, how loud he speaks and the phone's own
  // mic. One fixed lift either leaves a quiet take too low to read or clips a loud one into a click. So the lift
  // follows the speech itself, block by block: quiet speech is lifted a lot, loud speech barely, and the noise
  // between phrases is pulled down instead of being lifted into hiss the model can turn into words.
  private const val AGC_TARGET = 0.09f  // speech level we aim for at the model input
  private const val AGC_MIN = 0.4f
  private const val AGC_MAX = 12f
  private var spLevel = 0.05f           // running speech level, measured before the lift
  private var agcGain = 1.0f            // smoothed lift actually applied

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
    // safety net only: the live lift already normalised this phrase, so this catches a phrase that somehow came
    // out quiet, and it still refuses to amplify a nearly silent one up to full scale
    var peak = 0f
    for (v in samples) { val a = Math.abs(v); if (a > peak) peak = a }
    if (peak in 0.002f..0.05f) { val g = minOf(3f, 0.15f / peak); for (i in samples.indices) samples[i] *= g }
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

  /** Sample index of the quietest 100 ms between [s] and [e]: a cut belongs in a gap, not across a word. */
  private fun quietestCut(s: Int, e: Int): Int {
    val w = RATE / 10
    val lo = maxOf(s + (SEG_MIN * RATE).toInt(), e - RATE * SEG_TAIL)
    val hi = e - w
    if (hi <= lo) return e
    var best = -1
    var bestV = Float.MAX_VALUE
    var t = lo
    while (t <= hi) {
      var sum = 0.0
      var i = t
      while (i < t + w) { val v = buf[i].toDouble(); sum += v * v; i++ }
      val rms = Math.sqrt(sum / w).toFloat()
      if (rms < bestV) { bestV = rms; best = t }
      t += RATE / 50
    }
    return if (best > 0) best else e
  }

  fun start(): String {
    if (recording) return ""
    if (rec == null) return "model not loaded"
    return try {
      val min = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
      val a = AudioRecord(MediaRecorder.AudioSource.MIC, RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(min, RATE))
      if (a.state != AudioRecord.STATE_INITIALIZED) { a.release(); return "mic not available" }
      synchronized(lock) { len = 0; segStart = 0; segVoice = 0; silentRun = 0; pending.clear(); committed.clear() }
      floor = 0.01f
      spLevel = 0.05f
      agcGain = 1.0f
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
              // one-pole high-pass (~80 Hz) kills handling rumble and DC; the lift is applied below, once the
              // level of this whole block is known
              val raw = sh[i] / 32768f
              hp = raw - prevIn + 0.99f * hp
              prevIn = raw
              buf[len + i] = hp
              sum += (hp * hp).toDouble()
            }
            len += n
            val rms = Math.sqrt(sum / n).toFloat()
            // the meter shows the real input, not the lifted one: a meter that fills on a whisper would lie to him
            level = rms
            floor = maxOf(0.0015f, minOf(rms, floor * 1.01f))
            // the raw level is what decides speech: 0.002 is about -54 dBFS, low enough for a soft, distant voice.
            // it also follows the level he is reciting at: without that, a quiet pre-roll opens a segment before he
            // starts, the segment runs on, and the recognizer keeps only its last phrase - that is how the basmala
            // was swallowed. the cap stops a loud take from gating out a soft word.
            val relGate = minOf(0.03f, spLevel * 0.2f)
            val voice = rms > maxOf(0.002f, floor * 2.0f, relGate)
            if (voice) {
              // fast attack: a quiet take is lifted from its first syllable
              spLevel += (rms - spLevel) * 0.3f
              segVoice++; silentRun = 0
            } else {
              // slow release, so a pause in the middle of an ayah does not undo the lift
              spLevel *= 0.995f
              silentRun++
            }
            if (spLevel < 0.01f) spLevel = 0.01f
            val want = AGC_TARGET / spLevel
            val wantC = if (want < AGC_MIN) AGC_MIN else if (want > AGC_MAX) AGC_MAX else want
            // lift quickly when he is quiet, come back down slowly, so the level does not pump between words
            agcGain += (wantC - agcGain) * (if (wantC > agcGain) 0.4f else 0.06f)
            // noise gate: what is at or below the noise floor is not lifted, and the gaps between phrases are
            // pulled down, so the model is never fed amplified room noise
            val gateOpen = if (floor <= 0f) 1f else minOf(1f, maxOf(0f, (rms - floor * 1.1f) / (floor * 1.6f)))
            val g = agcGain * (0.12f + 0.88f * gateOpen)
            for (i in len - n until len) {
              var f = buf[i] * g
              // soft limit: a peak is rounded off, never clipped into a square edge the model reads as a click
              if (f > 0.95f) f = 0.95f + 0.05f * (1f - 1f / (1f + (f - 0.95f) * 20f))
              else if (f < -0.95f) f = -0.95f - 0.05f * (1f - 1f / (1f + (-f - 0.95f) * 20f))
              buf[i] = f
            }
            if (segVoice > 0 && silentRun >= 3) {
              if (segVoice >= MIN_VOICE) pending.add(intArrayOf(segStart, len))
              segStart = len; segVoice = 0; silentRun = 0
            } else if (segVoice == 0) {
              segStart = maxOf(segStart, len - RATE / 4)
            } else if (len - segStart > RATE * SEG_MAX) {
              // a phrase that runs on is cut in the quietest gap of its last seconds, never at an arbitrary point:
              // a cut across a word loses the words either side of it, which is how the basmala was being swallowed
              val cut = quietestCut(segStart, len)
              if (segVoice >= MIN_VOICE) pending.add(intArrayOf(segStart, cut))
              segStart = cut; segVoice = MIN_VOICE; silentRun = 0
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
              val from = maxOf(s0, n - RATE * SEG_MAX)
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
