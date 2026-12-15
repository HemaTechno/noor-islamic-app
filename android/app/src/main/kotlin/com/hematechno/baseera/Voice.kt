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

    /// الكلام اللي المحرّك سمعه لحد دلوقتي، ومستوى الصوت — بيتنادوا ولسه بيسمع، عشان
    /// الشاشة تكتب اللي بيقوله في نفس اللحظة ويبان إنه شغال فعلاً.
    var onPartial: ((String) -> Unit)? = null
    var onLevel: ((Float) -> Unit)? = null
    private var lastLevel = 0L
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
        // محرّك الجهاز بس. المحرّك العادي ممكن يبعت الصوت لجوجل، والقاعدة إن صوت
        // المستخدم مايطلعش من التليفون — فلو مفيش محرّك أوفلاين بنقولها صريحة
        // بدل ما نستخدم مسار شبكة من غير ما نقول.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            finish(mapOf("error" to "no_offline"))
            return
        }
        val engine = try {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
        } catch (e: Throwable) {
            finish(mapOf("error" to "no_offline"))
            return
        }
        sr = engine
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
            )
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-SA")
            // الأول أوفلاين (الصوت مايطلعش من التليفون). لو حزمة العربي مش متنزّلة،
            // بنعيد المحاولة أونلاين مرة واحدة بدل ما الزرار يفضل ميت.
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            // وقت أطول للكلام: الأمر «شغّل سورة الكهف» مش كلمة واحدة.
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 1800L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 1200L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS, 800L)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, activity.packageName)
        }
        engine.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {
                // عشر مرات في الثانية كفاية لحركة المايك، وأخف على الشاشة.
                val now = System.currentTimeMillis()
                if (now - lastLevel < 90L) return
                lastLevel = now
                onLevel?.invoke(rmsdB)
            }
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onPartialResults(partialResults: Bundle?) {
                val list = partialResults
                    ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    ?: return
                val text = list.firstOrNull()?.trim().orEmpty()
                if (text.isNotEmpty()) onPartial?.invoke(text)
            }
            override fun onEvent(eventType: Int, params: Bundle?) {}
            override fun onError(error: Int) {
                // مفيش أي إعادة محاولة على الشبكة: الخطأ بيتقال زي ما هو.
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
                    finish(mapOf("text" to text, "all" to list, "online" to false))
                }
            }
        })
        try {
            engine.startListening(intent)
        } catch (e: Throwable) {
            // بعض الأجهزة بترفض أول نداء بعد الإنشاء: بنستنى لحظة ونجرب مرة واحدة كمان.
            main.postDelayed({
                try {
                    engine.startListening(intent)
                } catch (_: Throwable) {
                    finish(mapOf("error" to "unavailable"))
                }
            }, 300)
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
