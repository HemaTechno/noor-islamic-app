package com.hematechno.baseera

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaMetadataRetriever
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * تصدير الفيديو: الصور بتيجي من فلاتر (RGBA ١٠٨٠×١٩٢٠)، والصوت من ملفات الآيات (mp3).
 * الصور بتتقري H.264 بمحرك الجهاز، والصوت بيتفك وبيتعاد ترميزه AAC، والاتنين بيتجمعوا
 * في MP4 واحد. كله على الجهاز، من غير نت ومن غير مكتبات زيادة.
 */
class VideoEncoder(private val width: Int, private val height: Int, private val fps: Int) {

    private var video: MediaCodec? = null
    private var muxer: MediaMuxer? = null
    private var videoTrack = -1
    private var audioTrack = -1
    private var started = false
    private var frameIndex = 0

    private val audioSamples = ArrayList<Pair<ByteArray, Long>>()
    private var audioFormat: MediaFormat? = null

    companion object {
        /** مدد الآيات بالثانية، عشان الجدول يعرف كل آية تاخد قد إيه. */
        fun durations(paths: List<String>): List<Double> = paths.map { p ->
            try {
                val r = MediaMetadataRetriever()
                r.setDataSource(p)
                val ms = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
                r.release()
                ms / 1000.0
            } catch (_: Throwable) {
                0.0
            }
        }
    }

    /** بيفك صوت الآيات ويرمّزه AAC، وبيرجّع مدة الصوت الكلية بالثانية. */
    fun prepareAudio(paths: List<String>, outFile: File): Double {
        var sampleRate = 44100
        var channels = 1
        var totalFrames = 0L

        val enc = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        var encStarted = false
        var encFormat: MediaFormat? = null

        fun drainEncoder(endOfStream: Boolean) {
            val info = MediaCodec.BufferInfo()
            while (true) {
                val idx = enc.dequeueOutputBuffer(info, if (endOfStream) 10_000 else 0)
                if (idx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                    if (!endOfStream) return
                    if (endOfStream) return
                } else if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    encFormat = enc.outputFormat
                } else if (idx >= 0) {
                    val buf = enc.getOutputBuffer(idx) ?: continue
                    if (info.size > 0) {
                        val copy = ByteArray(info.size)
                        buf.position(info.offset)
                        buf.get(copy)
                        audioSamples.add(copy to info.presentationTimeUs)
                    }
                    enc.releaseOutputBuffer(idx, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
                }
            }
        }

        for (path in paths) {
            val extractor = MediaExtractor()
            extractor.setDataSource(path)
            var track = -1
            for (i in 0 until extractor.trackCount) {
                val f = extractor.getTrackFormat(i)
                if (f.getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true) {
                    track = i
                    break
                }
            }
            if (track < 0) {
                extractor.release()
                continue
            }
            extractor.selectTrack(track)
            val fmt = extractor.getTrackFormat(track)
            sampleRate = fmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            channels = fmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            if (!encStarted) {
                val out = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, sampleRate, channels)
                out.setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                out.setInteger(MediaFormat.KEY_BIT_RATE, 128_000)
                out.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)
                enc.configure(out, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                enc.start()
                encStarted = true
            }

            val dec = MediaCodec.createDecoderByType(fmt.getString(MediaFormat.KEY_MIME)!!)
            dec.configure(fmt, null, null, 0)
            dec.start()

            val info = MediaCodec.BufferInfo()
            var sawInputEos = false
            var sawOutputEos = false
            while (!sawOutputEos) {
                if (!sawInputEos) {
                    val inIdx = dec.dequeueInputBuffer(10_000)
                    if (inIdx >= 0) {
                        val inBuf = dec.getInputBuffer(inIdx)!!
                        val size = extractor.readSampleData(inBuf, 0)
                        if (size < 0) {
                            dec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            sawInputEos = true
                        } else {
                            dec.queueInputBuffer(inIdx, 0, size, extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }
                val outIdx = dec.dequeueOutputBuffer(info, 10_000)
                if (outIdx >= 0) {
                    val pcm = dec.getOutputBuffer(outIdx)
                    if (pcm != null && info.size > 0) {
                        // بيتبعت للترميز على شكل بايتات ١٦ بت، والوقت محسوب من عدد الإطارات
                        val bytes = ByteArray(info.size)
                        pcm.position(info.offset)
                        pcm.get(bytes)
                        var off = 0
                        while (off < bytes.size) {
                            val inIdx2 = enc.dequeueInputBuffer(10_000)
                            if (inIdx2 < 0) continue
                            val inBuf2 = enc.getInputBuffer(inIdx2)!!
                            inBuf2.clear()
                            val chunk = minOf(inBuf2.remaining(), bytes.size - off)
                            inBuf2.put(bytes, off, chunk)
                            val pts = totalFrames * 1_000_000L / sampleRate
                            enc.queueInputBuffer(inIdx2, 0, chunk, pts, 0)
                            off += chunk
                            totalFrames += chunk / (2L * channels)
                        }
                    }
                    dec.releaseOutputBuffer(outIdx, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) sawOutputEos = true
                } else if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    // الصيغة اللي طالعة من الفك مش محتاجة حاجة
                }
            }
            dec.stop()
            dec.release()
            extractor.release()
            drainEncoder(false)
        }

        // آخر دفعة
        val inIdx = enc.dequeueInputBuffer(50_000)
        if (inIdx >= 0) {
            val pts = totalFrames * 1_000_000L / sampleRate
            enc.queueInputBuffer(inIdx, 0, 0, pts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
        }
        val info = MediaCodec.BufferInfo()
        while (true) {
            val idx = enc.dequeueOutputBuffer(info, 10_000)
            if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                encFormat = enc.outputFormat
            } else if (idx >= 0) {
                val buf = enc.getOutputBuffer(idx)
                if (buf != null && info.size > 0) {
                    val copy = ByteArray(info.size)
                    buf.position(info.offset)
                    buf.get(copy)
                    audioSamples.add(copy to info.presentationTimeUs)
                }
                val eos = info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                enc.releaseOutputBuffer(idx, false)
                if (eos) break
            } else if (idx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                break
            }
        }
        enc.stop()
        enc.release()
        audioFormat = encFormat
        return totalFrames / sampleRate.toDouble()
    }

    fun start(outFile: File) {
        val f = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height)
        f.setInteger(
            MediaFormat.KEY_COLOR_FORMAT,
            MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible
        )
        f.setInteger(MediaFormat.KEY_BIT_RATE, 6_000_000)
        f.setInteger(MediaFormat.KEY_FRAME_RATE, fps)
        f.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        val c = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        c.configure(f, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        c.start()
        video = c
        muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    }

    /** صورة واحدة: بايتات RGBA من فلاتر بترتيب الصفوف من فوق لتحت. */
    fun frame(rgba: ByteArray) {
        val c = video ?: return
        val inIdx = c.dequeueInputBuffer(20_000)
        if (inIdx < 0) return
        val img = c.getInputImage(inIdx)
        if (img == null) {
            c.releaseOutputBuffer(inIdx, false)
            return
        }
        fillYuv(img, rgba)
        val pts = frameIndex * 1_000_000L / fps
        c.queueInputBuffer(inIdx, 0, width * height * 3 / 2, pts, 0)
        frameIndex++
        drainVideo(false)
    }

    private fun fillYuv(img: android.media.Image, rgba: ByteArray) {
        val yPlane = img.planes[0]
        val uPlane = img.planes[1]
        val vPlane = img.planes[2]
        val yBuf = yPlane.buffer
        val uBuf = uPlane.buffer
        val vBuf = vPlane.buffer
        val yRow = yPlane.rowStride
        val yPix = yPlane.pixelStride
        val uRow = uPlane.rowStride
        val uPix = uPlane.pixelStride
        val vRow = vPlane.rowStride
        val vPix = vPlane.pixelStride

        for (y in 0 until height) {
            val srcRow = y * width * 4
            val yBase = y * yRow
            val uvY = y / 2
            for (x in 0 until width) {
                val i = srcRow + x * 4
                val r = (rgba[i].toInt() and 0xFF)
                val g = (rgba[i + 1].toInt() and 0xFF)
                val b = (rgba[i + 2].toInt() and 0xFF)
                val yy = ((66 * r + 129 * g + 25 * b + 128) shr 8) + 16
                yBuf.put(yBase + x * yPix, yy.coerceIn(0, 255).toByte())
                if (y % 2 == 0 && x % 2 == 0) {
                    val u = ((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128
                    val v = ((112 * r - 94 * g - 18 * b + 128) shr 8) + 128
                    uBuf.put(uvY * uRow + (x / 2) * uPix, u.coerceIn(0, 255).toByte())
                    vBuf.put(uvY * vRow + (x / 2) * vPix, v.coerceIn(0, 255).toByte())
                }
            }
        }
    }

    private fun drainVideo(endOfStream: Boolean) {
        val c = video ?: return
        val m = muxer ?: return
        val info = MediaCodec.BufferInfo()
        while (true) {
            val idx = c.dequeueOutputBuffer(info, if (endOfStream) 20_000 else 0)
            if (idx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                if (!endOfStream) return
                return
            } else if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                videoTrack = m.addTrack(c.outputFormat)
                val af = audioFormat
                if (af != null) audioTrack = m.addTrack(af)
                if (!started) {
                    m.start()
                    started = true
                }
            } else if (idx >= 0) {
                val buf = c.getOutputBuffer(idx)
                if (buf != null && info.size > 0 && (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0) {
                    buf.position(info.offset)
                    buf.limit(info.offset + info.size)
                    m.writeSampleData(videoTrack, buf, info)
                }
                c.releaseOutputBuffer(idx, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
            }
        }
    }

    /** بيقفل الفيديو والصوت ويكتب الملف. بيرجّع مساره. */
    fun finish(outFile: File): File {
        val c = video ?: return outFile
        val inIdx = c.dequeueInputBuffer(50_000)
        if (inIdx >= 0) {
            c.queueInputBuffer(
                inIdx, 0, 0, frameIndex * 1_000_000L / fps, MediaCodec.BUFFER_FLAG_END_OF_STREAM
            )
        }
        val info = MediaCodec.BufferInfo()
        while (true) {
            val idx = c.dequeueOutputBuffer(info, 20_000)
            if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                if (!started) {
                    videoTrack = muxer!!.addTrack(c.outputFormat)
                    val af = audioFormat
                    if (af != null) audioTrack = muxer!!.addTrack(af)
                    muxer!!.start()
                    started = true
                }
            } else if (idx >= 0) {
                val buf = c.getOutputBuffer(idx)
                if (buf != null && info.size > 0 && (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0) {
                    buf.position(info.offset)
                    buf.limit(info.offset + info.size)
                    muxer!!.writeSampleData(videoTrack, buf, info)
                }
                val eos = info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                c.releaseOutputBuffer(idx, false)
                if (eos) break
            } else if (idx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                break
            }
        }
        c.stop()
        c.release()
        video = null

        // الصوت بيتكتب بعد الصورة، ترتيبه محفوظ، والملف بيبقى سليم
        if (audioTrack >= 0) {
            for ((bytes, pts) in audioSamples) {
                val bb = ByteBuffer.allocateDirect(bytes.size).order(ByteOrder.nativeOrder())
                bb.put(bytes)
                bb.position(0)
                val ai = MediaCodec.BufferInfo()
                ai.set(0, bytes.size, pts, 0)
                muxer!!.writeSampleData(audioTrack, bb, ai)
            }
        }
        audioSamples.clear()
        muxer?.stop()
        muxer?.release()
        muxer = null
        return outFile
    }

    fun cancel() {
        try {
            video?.stop()
        } catch (_: Throwable) {
        }
        video?.release()
        video = null
        try {
            muxer?.stop()
        } catch (_: Throwable) {
        }
        muxer?.release()
        muxer = null
        audioSamples.clear()
    }
}
