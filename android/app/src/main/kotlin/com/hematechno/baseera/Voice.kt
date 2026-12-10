package com.hematechno.baseera

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.MethodChannel

/**
 * التعرف على الكلام على الجهاز نفسه.
 *
 * القاعدة في بصيرة إن مفيش حاجة تطلع من التليفون، فبنطلب من أندرويد إنه يشتغل أوفلاين
 * (EXTRA_PREFER_OFFLINE). لو حزمة اللغة العربية مش متنزّلة على التليفون، أندرويد بيرجّع
 * خطأ وبنقوله للقارئ — مش بنبعت الصوت لأي سيرفر بدل ما الحزمة ناقصة.
 *
 * الأخطاء اللي بترجع لفلاتر: permission / no_pack / nothing / busy / unavailable / failed.
 */
class Voice(private val activity: Activity) {
    private var sr: SpeechRecognizer? = null
    private var pending: MethodChannel.Result? = null
    private val main = Handler(Looper.getMainLooper())
    private var done = false

    fun available(): Boolean = try {
        SpeechRecognizer.isRecognitionAvailable(activity)
    } catch (e: Throwable) {
        false
    }

    /** شاشة اختيار لغة الإدخال، ومنها تنزيل حزمة العربي. */
    fun openSettings(): Boolean = try {
        activity.startActivity(Intent(android.provider.Settings.ACTION_VOICE_INPUT_SETTINGS))
        true
    } catch (e: Throwable) {
        false
    }

    fun listen(result: MethodChannel.Result) {
        if (pending != null) {
            result.success(mapOf("error" to "busy"))
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            try {
                activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 93)
            } catch (_: Throwable) {
            }
            result.success(mapOf("error" to "permission"))
            return
        }
        if (!available()) {
            result.success(mapOf("error" to "unavailable"))
            return
        }
        pending = result
        done = false
        main.post { start() }
    }

    private fun finish(map: Map<String, Any?>) {
        if (done) return
        done = true
        val r = pending
        pending = null
        try {
            sr?.destroy()
        } catch (_: Throwable) {
        }
        sr = null
        r?.success(map)
    }

    private fun start() {
        val engine = try {
            SpeechRecognizer.createSpeechRecognizer(activity)
        } catch (e: Throwable) {
            finish(mapOf("error" to "unavailable"))
            return
        }
        sr = engine
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
            )
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-SA")
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, activity.packageName)
        }
        engine.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onPartialResults(partialResults: Bundle?) {}
            override fun onEvent(eventType: Int, params: Bundle?) {}
            override fun onError(error: Int) {
                finish(mapOf("error" to codeFor(error)))
            }

            override fun onResults(results: Bundle?) {
                val list =
                    results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?: arrayListOf()
                val text = list.firstOrNull().orEmpty().trim()
                if (text.isEmpty()) {
                    finish(mapOf("error" to "nothing"))
                } else {
                    finish(mapOf("text" to text, "all" to list))
                }
            }
        })
        try {
            engine.startListening(intent)
        } catch (e: Throwable) {
            finish(mapOf("error" to "unavailable"))
            return
        }
        // مش بنسيب المايك مفتوح: لو محرّك الصوت علّق، نقفل بعد ٩ ثواني ونقول مسمعناش.
        main.postDelayed({
            if (!done) {
                try {
                    engine.stopListening()
                } catch (_: Throwable) {
                }
            }
        }, 9000)
        main.postDelayed({ finish(mapOf("error" to "nothing")) }, 12000)
    }

    private fun codeFor(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "permission"
        SpeechRecognizer.ERROR_NETWORK, SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "no_pack"
        SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "nothing"
        12 -> "no_pack" // ERROR_LANGUAGE_UNAVAILABLE
        15 -> "no_pack" // ERROR_LANGUAGE_NOT_SUPPORTED
        else -> "failed"
    }
}
