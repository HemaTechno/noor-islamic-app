package expo.modules.baseeraprayer

import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import com.k2fsa.sherpa.onnx.OfflineModelConfig
import com.k2fsa.sherpa.onnx.OfflineRecognizer
import com.k2fsa.sherpa.onnx.OfflineRecognizerConfig
import com.k2fsa.sherpa.onnx.OfflineZipformerCtcModelConfig

/** Offline recitation recognizer: records the mic at 16 kHz and decodes it with the downloaded sherpa-onnx model. */
object Tarteel {
  private const val RATE = 16000
  private const val MAX_SECONDS = 150
  private var rec: OfflineRecognizer? = null
  private var ar: AudioRecord? = null
  private var buf = FloatArray(RATE * 20)
  private var len = 0
  @Volatile private var recording = false
  @Volatile private var text = ""
  @Volatile private var level = 0f
  @Volatile private var err = ""
  private var reader: Thread? = null
  private var decoder: Thread? = null
  private val lock = Any()

  @Synchronized fun init(dir: String): String {
    if (rec != null) return ""
    return try {
      val d = if (dir.endsWith("/")) dir else "$dir/"
      val m = OfflineModelConfig()
      m.zipformerCtc = OfflineZipformerCtcModelConfig(model = d + "model.int8.onnx")
      m.tokens = d + "tokens.txt"
      m.numThreads = 2
      m.provider = "cpu"
      val cfg = OfflineRecognizerConfig()
      cfg.modelConfig = m
      rec = OfflineRecognizer(null, cfg)
      ""
    } catch (e: Throwable) { "init: " + (e.message ?: e.javaClass.simpleName) }
  }

  fun ready() = rec != null

  private fun decode(samples: FloatArray): String {
    val r = rec ?: return ""
    if (samples.size < RATE / 2) return ""
    val s = r.createStream()
    return try {
      s.acceptWaveform(samples, RATE)
      r.decode(s)
      r.getResult(s).text.trim()
    } finally { s.release() }
  }

  private fun snapshot(): FloatArray = synchronized(lock) { buf.copyOf(len) }

  fun start(): String {
    if (recording) return ""
    if (rec == null) return "model not loaded"
    return try {
      val min = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
      val a = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(min, RATE))
      if (a.state != AudioRecord.STATE_INITIALIZED) { a.release(); return "mic not available" }
      synchronized(lock) { len = 0 }
      text = ""; level = 0f; err = ""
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
            for (i in 0 until n) { val f = sh[i] / 32768f; buf[len + i] = f; sum += (f * f).toDouble() }
            len += n
          }
          level = Math.sqrt(sum / n).toFloat()
        }
      }.also { it.start() }
      decoder = Thread {
        var last = 0
        while (recording) {
          try { Thread.sleep(700) } catch (e: Throwable) {}
          if (!recording) break
          val n = synchronized(lock) { len }
          if (n - last >= RATE / 2) {
            last = n
            try { text = decode(snapshot()) } catch (e: Throwable) { err = e.message ?: "decode" }
          }
        }
      }.also { it.start() }
      ""
    } catch (e: Throwable) { recording = false; "start: " + (e.message ?: e.javaClass.simpleName) }
  }

  /** Live text so far, and the mic level 0..1. */
  fun poll(): String = "{\"text\":" + org.json.JSONObject.quote(text) + ",\"level\":" + String.format(java.util.Locale.US, "%.3f", minOf(1f, level * 6f)) + ",\"rec\":" + recording + ",\"err\":" + org.json.JSONObject.quote(err) + "}"

  /** Stops the mic and returns the final text of the whole recording (runs on the caller's background thread). */
  fun stop(): String {
    recording = false
    try { reader?.join(1500) } catch (e: Throwable) {}
    try { decoder?.join(3000) } catch (e: Throwable) {}
    try { ar?.stop() } catch (e: Throwable) {}
    try { ar?.release() } catch (e: Throwable) {}
    ar = null
    return try { val t = decode(snapshot()); text = t; t } catch (e: Throwable) { err = e.message ?: "decode"; text }
  }

  fun cancel() {
    recording = false
    try { ar?.stop() } catch (e: Throwable) {}
    try { ar?.release() } catch (e: Throwable) {}
    ar = null
  }
}
