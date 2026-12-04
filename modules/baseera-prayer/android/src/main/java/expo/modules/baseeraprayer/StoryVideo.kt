package expo.modules.baseeraprayer

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer

/**
 * Turns one story card (a picture rendered by the app) plus one recitation file into an mp4 for WhatsApp/Instagram
 * stories: 9:16 H.264 video with the reciter's voice in AAC. Everything uses Android's own MediaCodec and MediaMuxer,
 * so the app bundles nothing extra.
 *
 * Order of work: the picture is encoded into frames in memory, the recitation is decoded to PCM and encoded to AAC,
 * then both are written into the mp4 in time order. A 30 second clip holds about 12 MB in memory at 720x1280.
 */
object StoryVideo {
  private const val W = 720
  private const val H = 1280
  private const val FPS = 20
  private const val VBITRATE = 3_000_000
  private const val ABITRATE = 128_000
  private const val RATE = 44100
  private const val TIMEOUT_US = 10_000L

  private class Sample(val data: ByteArray, val ptsUs: Long, val flags: Int)

  /** Renders the clip and returns the output path. Throws when the picture or the audio cannot be read. */
  fun render(imagePath: String, audioPath: String, durationMs: Long, outPath: String): String {
    val card = BitmapFactory.decodeFile(imagePath) ?: throw IllegalStateException("story image not readable")
    val pcm = decodeAudio(audioPath) ?: throw IllegalStateException("story audio not readable")
    val audioUs = (pcm.size / 4) * 1_000_000L / RATE
    if (audioUs < 800_000L) throw IllegalStateException("story audio too short")
    val totalUs = if (durationMs <= 0L) audioUs else minOf(durationMs * 1000L, audioUs)

    val video = encodeVideo(card, totalUs)
    card.recycle()
    val audio = encodeAudio(pcm, totalUs)

    File(outPath).parentFile?.mkdirs()
    val muxer = MediaMuxer(outPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    var started = false
    try {
      val vt = muxer.addTrack(video.first)
      val at = muxer.addTrack(audio.first)
      muxer.start()
      started = true
      val info = MediaCodec.BufferInfo()
      var i = 0
      var j = 0
      val vs = video.second
      val asamp = audio.second
      while (i < vs.size || j < asamp.size) {
        val takeVideo = j >= asamp.size || (i < vs.size && vs[i].ptsUs <= asamp[j].ptsUs)
        if (takeVideo) {
          val s = vs[i]
          info.set(0, s.data.size, s.ptsUs, s.flags)
          muxer.writeSampleData(vt, ByteBuffer.wrap(s.data), info)
          i++
        } else {
          val s = asamp[j]
          info.set(0, s.data.size, s.ptsUs, s.flags)
          muxer.writeSampleData(at, ByteBuffer.wrap(s.data), info)
          j++
        }
      }
      return outPath
    } finally {
      try { if (started) muxer.stop() } catch (e: Throwable) {}
      try { muxer.release() } catch (e: Throwable) {}
    }
  }

  private fun encodeVideo(card: Bitmap, totalUs: Long): Pair<MediaFormat, List<Sample>> {
    val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, W, H).apply {
      setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
      setInteger(MediaFormat.KEY_BIT_RATE, VBITRATE)
      setInteger(MediaFormat.KEY_FRAME_RATE, FPS)
      setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
    }
    val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
    val samples = ArrayList<Sample>()
    var outFormat: MediaFormat? = null
    val frame = Bitmap.createBitmap(W, H, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(frame)
    val paint = Paint(Paint.FILTER_BITMAP_FLAG)
    val yuv = ByteArray(W * H * 3 / 2)
    val info = MediaCodec.BufferInfo()
    try {
      codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
      codec.start()
      val frames = (totalUs * FPS / 1_000_000L).toInt().coerceIn(1, 20 * 60)
      var queued = 0
      var eosQueued = false
      var done = false
      while (!done) {
        if (!eosQueued) {
          val inIdx = codec.dequeueInputBuffer(TIMEOUT_US)
          if (inIdx >= 0) {
            if (queued < frames) {
              val ptsUs = queued * 1_000_000L / FPS
              val img = codec.getInputImage(inIdx)
              drawCard(card, frame, canvas, paint, queued.toFloat() / frames.toFloat(), yuv)
              if (img != null) {
                fillImage(img, yuv)
                codec.queueInputBuffer(inIdx, 0, W * H * 3 / 2, ptsUs, 0)
              } else {
                val ib = codec.getInputBuffer(inIdx)!!
                ib.clear()
                ib.put(yuv)
                codec.queueInputBuffer(inIdx, 0, yuv.size, ptsUs, 0)
              }
              queued++
            } else {
              codec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
              eosQueued = true
            }
          }
        }
        val outIdx = codec.dequeueOutputBuffer(info, TIMEOUT_US)
        when {
          outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> outFormat = codec.outputFormat
          outIdx >= 0 -> {
            val buf = codec.getOutputBuffer(outIdx)
            if (buf != null && info.size > 0) {
              val bytes = ByteArray(info.size)
              buf.position(info.offset)
              buf.limit(info.offset + info.size)
              buf.get(bytes)
              samples.add(Sample(bytes, info.presentationTimeUs, info.flags))
            }
            codec.releaseOutputBuffer(outIdx, false)
            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) done = true
          }
        }
      }
    } finally {
      try { codec.stop() } catch (e: Throwable) {}
      try { codec.release() } catch (e: Throwable) {}
      frame.recycle()
    }
    return Pair(outFormat ?: throw IllegalStateException("no video format"), samples)
  }

  private fun encodeAudio(pcm: ByteArray, totalUs: Long): Pair<MediaFormat, List<Sample>> {
    val format = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, RATE, 2).apply {
      setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
      setInteger(MediaFormat.KEY_BIT_RATE, ABITRATE)
      setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)
    }
    val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
    val samples = ArrayList<Sample>()
    var outFormat: MediaFormat? = null
    val info = MediaCodec.BufferInfo()
    val limit = minOf(pcm.size.toLong(), totalUs * 4 * RATE / 1_000_000L).toInt() / 4 * 4
    try {
      codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
      codec.start()
      var at = 0
      var eosQueued = false
      var done = false
      while (!done) {
        if (!eosQueued) {
          val inIdx = codec.dequeueInputBuffer(TIMEOUT_US)
          if (inIdx >= 0) {
            val ib = codec.getInputBuffer(inIdx)!!
            ib.clear()
            if (at < limit) {
              val chunk = minOf(ib.remaining(), limit - at)
              ib.put(pcm, at, chunk)
              val ptsUs = (at / 4) * 1_000_000L / RATE
              codec.queueInputBuffer(inIdx, 0, chunk, ptsUs, 0)
              at += chunk
            } else {
              codec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
              eosQueued = true
            }
          }
        }
        val outIdx = codec.dequeueOutputBuffer(info, TIMEOUT_US)
        when {
          outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> outFormat = codec.outputFormat
          outIdx >= 0 -> {
            val buf = codec.getOutputBuffer(outIdx)
            if (buf != null && info.size > 0) {
              val bytes = ByteArray(info.size)
              buf.position(info.offset)
              buf.limit(info.offset + info.size)
              buf.get(bytes)
              samples.add(Sample(bytes, info.presentationTimeUs, info.flags))
            }
            codec.releaseOutputBuffer(outIdx, false)
            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) done = true
          }
        }
      }
    } finally {
      try { codec.stop() } catch (e: Throwable) {}
      try { codec.release() } catch (e: Throwable) {}
    }
    return Pair(outFormat ?: throw IllegalStateException("no audio format"), samples)
  }

  /** Draws the card into the frame with a very slow zoom, so the clip is not a frozen picture. */
  private fun drawCard(card: Bitmap, frame: Bitmap, canvas: Canvas, paint: Paint, progress: Float, out: ByteArray) {
    canvas.drawColor(0xFF0B1512.toInt())
    val zoom = 1f + 0.05f * progress
    val sw = card.width * zoom
    val sh = card.height * zoom
    val dx = (W - sw) / 2f
    val dy = (H - sh) / 2f
    canvas.drawBitmap(card, Rect(0, 0, card.width, card.height), Rect(dx.toInt(), dy.toInt(), (dx + sw).toInt(), (dy + sh).toInt()), paint)
    toYuv(frame, out)
  }

  private fun toYuv(frame: Bitmap, out: ByteArray) {
    val w = frame.width
    val h = frame.height
    val argb = IntArray(w * h)
    frame.getPixels(argb, 0, w, 0, 0, w, h)
    var yPos = 0
    var uPos = w * h
    var vPos = w * h + w * h / 4
    for (j in 0 until h) {
      for (i in 0 until w) {
        val px = argb[j * w + i]
        val r = (px shr 16) and 0xFF
        val g = (px shr 8) and 0xFF
        val b = px and 0xFF
        out[yPos++] = ((((66 * r + 129 * g + 25 * b + 128) shr 8) + 16).coerceIn(0, 255)).toByte()
        if (j % 2 == 0 && i % 2 == 0) {
          out[uPos++] = ((((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128).coerceIn(0, 255)).toByte()
          out[vPos++] = ((((112 * r - 94 * g - 18 * b + 128) shr 8) + 128).coerceIn(0, 255)).toByte()
        }
      }
    }
  }

  /** Copies the planar YUV420 frame into whatever layout the encoder asked for (planar or semi-planar). */
  private fun fillImage(img: android.media.Image, yuv: ByteArray) {
    val planes = img.planes
    val w = img.width
    val h = img.height
    val yp = planes[0]
    val yb = yp.buffer
    for (row in 0 until h) {
      yb.position(row * yp.rowStride)
      yb.put(yuv, row * w, w)
    }
    for (k in 1..2) {
      val p = planes[k]
      val pb = p.buffer
      val cw = w / 2
      val ch = h / 2
      val srcOff = w * h + (k - 1) * (w * h / 4)
      for (row in 0 until ch) {
        var pos = row * p.rowStride
        val srcRow = srcOff + row * cw
        for (col in 0 until cw) {
          pb.position(pos)
          pb.put(yuv[srcRow + col])
          pos += p.pixelStride
        }
      }
    }
  }

  /** Decodes the recitation file to 16-bit stereo 44.1 kHz PCM. */
  private fun decodeAudio(path: String): ByteArray? {
    val ex = MediaExtractor()
    try {
      ex.setDataSource(path)
      var track = -1
      var fmt: MediaFormat? = null
      for (i in 0 until ex.trackCount) {
        val f = ex.getTrackFormat(i)
        if (f.getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true) { track = i; fmt = f; break }
      }
      if (track < 0 || fmt == null) return null
      ex.selectTrack(track)
      val dec = MediaCodec.createDecoderByType(fmt.getString(MediaFormat.KEY_MIME)!!)
      dec.configure(fmt, null, null, 0)
      dec.start()
      val out = ByteArrayOutputStream(1 shl 20)
      val info = MediaCodec.BufferInfo()
      var eosQueued = false
      var done = false
      while (!done) {
        if (!eosQueued) {
          val inIdx = dec.dequeueInputBuffer(TIMEOUT_US)
          if (inIdx >= 0) {
            val ib = dec.getInputBuffer(inIdx)!!
            val size = ex.readSampleData(ib, 0)
            if (size < 0) {
              dec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
              eosQueued = true
            } else {
              dec.queueInputBuffer(inIdx, 0, size, ex.sampleTime, 0)
              ex.advance()
            }
          }
        }
        val oi = dec.dequeueOutputBuffer(info, TIMEOUT_US)
        if (oi >= 0) {
          val ob = dec.getOutputBuffer(oi)
          if (ob != null && info.size > 0) {
            val chunk = ByteArray(info.size)
            ob.position(info.offset)
            ob.limit(info.offset + info.size)
            ob.get(chunk)
            out.write(chunk)
          }
          dec.releaseOutputBuffer(oi, false)
          if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) done = true
        }
      }
      dec.stop()
      dec.release()
      val pcm = out.toByteArray()
      return if (pcm.size < 4096) null else pcm
    } catch (e: Throwable) {
      return null
    } finally {
      try { ex.release() } catch (e: Throwable) {}
    }
  }
}
