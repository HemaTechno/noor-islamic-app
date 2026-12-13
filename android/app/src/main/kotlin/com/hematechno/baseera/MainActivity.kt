package com.hematechno.baseera

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.PowerManager
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import android.os.Build
import android.view.KeyEvent
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/// AudioServiceActivity keeps the recitation service alive across configuration changes and
/// lets the media notification reopen the app. The widget channel is the only other native bit.
class MainActivity : AudioServiceActivity() {
    private fun unrestricted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            pm.isIgnoringBatteryOptimizations(packageName)
        } catch (e: Exception) {
            true
        }
    }

    /** The one system screen that grants the exemption; falls back to the battery list. */
    private fun askUnrestricted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return try {
            val i = Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            i.data = Uri.parse("package:$packageName")
            startActivity(i)
            true
        } catch (e: Exception) {
            try {
                startActivity(Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                true
            } catch (e2: Exception) {
                false
            }
        }
    }

    /**
     * الظهور فوق التطبيقات. أندرويد بيرفض يطلّع شاشة الأذان فوق تطبيق تاني من غير الإذن ده،
     * وهواوي بالذات بتسميه «الظهور فوق التطبيقات» وبتخفي وراه شاشة كاملة.
     */
    private fun overlayAllowed(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return try {
            android.provider.Settings.canDrawOverlays(this)
        } catch (e: Exception) {
            true
        }
    }

    /** شاشة الإذن نفسها. لو الروم رفضت الإنتنت بنفتح صفحة التطبيق، ومنها الإذن موجود. */
    private fun askOverlay(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return try {
            startActivity(
                Intent(
                    android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:$packageName")
                )
            )
            true
        } catch (e: Exception) {
            try {
                startActivity(
                    Intent(
                        android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:$packageName")
                    )
                )
                true
            } catch (e2: Exception) {
                false
            }
        }
    }

    /// إعدادات إشعارات التطبيق. على أندرويد ٨+ بتروح على طول لقناة التطبيق، وعلى هواوي
    /// لو مش موجودة بنفتح صفحة التطبيق نفسها بدل ما الزر مايعملش حاجة.
    private fun openNotifSettings(): Boolean {
        val pkg = packageName
        val tries = mutableListOf<Intent>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            tries.add(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, pkg)
            )
        }
        tries.add(
            Intent("android.settings.APP_NOTIFICATION_SETTINGS")
                .putExtra("app_package", pkg)
                .putExtra("app_uid", applicationInfo.uid)
        )
        tries.add(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.fromParts("package", pkg, null))
        )
        for (i in tries) {
            try {
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(i)
                return true
            } catch (_: Exception) {
            }
        }
        return false
    }

    private fun openAppSettings(): Boolean = try {
        startActivity(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.fromParts("package", packageName, null))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        true
    } catch (_: Exception) {
        false
    }

    // The adhan screen tells us when it is up; while it is, the volume keys stop the adhan
    // instead of changing the volume.
    private var adhanShowing = false
    private val videoExec = Executors.newSingleThreadExecutor()
    private var encoder: VideoEncoder? = null
    private var videoOut: File? = null

    private var adhanChannel: MethodChannel? = null
    /// A «±٣٠» tap on the player widget before the app was up: held until Dart asks for it.
    private var pendingSeek = 0L
    private var quranChannel: MethodChannel? = null

    private fun readSeek(i: Intent?) {
        val ms = i?.getLongExtra("seekMs", 0L) ?: 0L
        if (ms == 0L) return
        i?.removeExtra("seekMs")
        pendingSeek += ms
        quranChannel?.invokeMethod("seekBy", pendingSeek)
        pendingSeek = 0L
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // The standing card exists as soon as the app does.
        try { PrayerNotif.updateStatus(this) } catch (_: Throwable) {}
        // قناة التلاوة بتتخلق هنا بنفسنا، قبل ما المشغّل يخلقها بأهمية واطية وشاشة قفل مخفية.
        // قناة موجودة بالفعل النظام مابيغيّرش أهميتها ولا ظهورها على شاشة القفل بعد كده.
        try { PlayerChannels.ensure(this) } catch (_: Throwable) {}
        super.onCreate(savedInstanceState)
        readSeek(intent)
        openAdhanFrom(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        readSeek(intent)
        openAdhanFrom(intent)
    }

    override fun onResume() {
        super.onResume()
        // An alarm that lands while this is true fired with the app on screen; a fresh process
        // starts as "killed", which is the case that keeps failing on his phone.
        AppAlive.state = "foreground"
    }

    override fun onPause() {
        AppAlive.state = "background"
        super.onPause()
    }

    /// Set when the adhan card opened the app before Dart was listening: the engine is
    /// configured after onCreate, so a cold start would otherwise drop it.
    private var pendingAdhanOpen = false

    /// The adhan card's full-screen intent lands here: the screen is what he came to see.
    private fun openAdhanFrom(intent: Intent?) {
        if (intent == null) return
        val id = intent.getIntExtra("adhanOpen", 0)
        if (id == 0) return
        intent.removeExtra("adhanOpen")
        val ch = adhanChannel
        if (ch == null) {
            pendingAdhanOpen = true
            return
        }
        try {
            ch.invokeMethod("open", 0)
        } catch (_: Throwable) {
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val vol = event.keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
        if (vol && event.action == KeyEvent.ACTION_DOWN &&
            (adhanShowing || AdhanService.sounding)
        ) {
            // زرار الصوت بيكتم الأذان أو الإقامة. لو الشاشة مفتوحة بتقفل نفسها، ولو مقفولة
            // الصوت بيتوقف على طول — قبل كده كان بيتوقف بس لو الشاشة مفتوحة.
            adhanChannel?.invokeMethod("stopped", null)
            if (!adhanShowing) {
                try {
                    startService(
                        Intent(this, AdhanService::class.java).setAction(AdhanService.ACTION_STOP)
                    )
                } catch (_: Throwable) {
                }
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The dhikr island: a heads-up pill with a custom layout, posted from Dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/island")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        val i = call.argument<Int>("index") ?: 0
                        val text = call.argument<String>("text") ?: Island.phrase(i)
                        Island.show(this, text, i)
                        result.success(true)
                    }
                    "hide" -> {
                        Island.hide(this)
                        result.success(true)
                    }
                    "schedule" -> {
                        val mins = (call.argument<Int>("minutes") ?: 30).toLong()
                        this.getSharedPreferences("baseera_island", MODE_PRIVATE)
                            .edit().putLong("every_ms", mins * 60_000L).apply()
                        Island.arm(this)
                        result.success(true)
                    }
                    "stop" -> {
                        Island.disarm(this)
                        result.success(true)
                    }
                    // كل مرة التطبيق يفتح: لو الأذكار شغالة والمنبه ضاع (تحديث للتطبيق أو
                    // ريستارت)، بيتسلّح تاني. قبل كده كان بيتسلّح جوّه الشاشة بس.
                    "rearm" -> {
                        Island.rearmIfOn(this)
                        try {
                            Reminders.rearm(this)
                        } catch (_: Throwable) {
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        adhanChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/adhan")
        adhanChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "showing" -> {
                    adhanShowing = call.argument<Boolean>("value") ?: false
                    result.success(true)
                }
                // The adhan sound is the app's own player, so the settings can set its level
                // and fade it in; the notification only opens the screen.
                "play" -> {
                    AdhanService.play(
                        this,
                        call.argument<String>("sound"),
                        call.argument<Boolean>("preview") ?: false
                    )
                    result.success(true)
                }
                "stop" -> {
                    AdhanService.stop(this)
                    result.success(true)
                }
                "volume" -> {
                    AdhanService.setVolume(this, call.argument<Int>("pct") ?: 80)
                    result.success(true)
                }
                "arm" -> {
                    AdhanAlarm.arm(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        if (pendingAdhanOpen) {
            pendingAdhanOpen = false
            try {
                adhanChannel?.invokeMethod("open", 0)
            } catch (_: Throwable) {
            }
        }
        // Everything the adhan needs to be allowed to fire, read back from the phone itself.
        // الجزيرة: كبسولة فوق الشاشة فيها الصلاة الجاية والوقت الفاضل، على أي أندرويد.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/capsule")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        IslandCapsuleService.start(this, call.argument<Int>("tint") ?: 0)
                        result.success(true)
                    }
                    "stop" -> {
                        IslandCapsuleService.stop(this)
                        result.success(true)
                    }
                    "tint" -> {
                        IslandCapsuleService.start(this, call.argument<Int>("tint") ?: 0)
                        result.success(true)
                    }
                    "refresh" -> {
                        IslandCapsuleService.refresh(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        // تذكيرات الأذكار المتكررة والذكر الصوتي: دارت بتبعت الخطة كاملة، والنظام بيجدولها.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/reminders")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "plan" -> {
                        Reminders.plan(this, call.argument<String>("plan") ?: "[]")
                        result.success(true)
                    }
                    "rearm" -> {
                        Reminders.rearm(this)
                        result.success(true)
                    }
                    "stopSound" -> {
                        DhikrSound.stop()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/alarms")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "state" -> result.success(AlarmDoctor.state(this))
                    "requestExact" -> {
                        val ok = AlarmDoctor.openSystem(
                            this,
                            if (Build.VERSION.SDK_INT >= 31)
                                android.provider.Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM
                            else android.provider.Settings.ACTION_SETTINGS,
                            true
                        )
                        result.success(ok)
                    }
                    "requestBattery" -> result.success(askUnrestricted())
                    "requestFullScreen" -> {
                        val ok = if (Build.VERSION.SDK_INT >= 34) AlarmDoctor.openSystem(
                            this,
                            android.provider.Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                            true
                        ) else false
                        result.success(ok)
                    }
                    "requestNotifications" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= 33) {
                                requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 91)
                            }
                        } catch (_: Throwable) {
                        }
                        result.success(true)
                    }
                    "test" -> {
                        AdhanAlarm.armTest(this, call.argument<Int>("minutes") ?: 2)
                        result.success(true)
                    }
                    "rearm" -> {
                        AdhanAlarm.arm(this)
                        result.success(true)
                    }
                    "appSettings" -> result.success(
                        AlarmDoctor.openSystem(
                            this,
                            android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            true
                        )
                    )
                    else -> result.notImplemented()
                }
            }
        // The player widget's seek buttons land here.
        quranChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/quran")
        quranChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "pending" -> {
                    val v = pendingSeek
                    pendingSeek = 0L
                    result.success(v)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/widget")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "force" -> {
                        result.success(Widgets.forceRefresh(this))
                    }
                    "refresh" -> {
                        Widgets.refreshAll(this)
                        // The fresh payload carries the iqama plan, so the alarms are re-armed
                        // here: every app open, every settings change, every launch.
                        try {
                            IqamaAlarm.arm(this)
                        } catch (_: Throwable) {
                        }
                        result.success(true)
                    }
                    "pin" -> result.success(pin(call.argument<String>("provider")))
                    // آخر فشل في بناء ودجت، عشان شاشة التشخيص تقوله بدل ما يبان كأنه تصميم بايظ.
                    "lastError" -> {
                        val p = getSharedPreferences("baseera_widget", Context.MODE_PRIVATE)
                        result.success(
                            mapOf(
                                "error" to (p.getString("last_error", "") ?: ""),
                                "at" to p.getLong("last_error_at", 0L)
                            )
                        )
                    }
                    else -> result.notImplemented()
                }
            }
        // Battery-optimisation exemption: the recitation must survive Huawei's background killer.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/power")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(unrestricted())
                    "request" -> result.success(askUnrestricted())
                    "overlayStatus" -> result.success(overlayAllowed())
                    "overlayRequest" -> result.success(askOverlay())
                    "notifSettings" -> result.success(openNotifSettings())
                    "appSettings" -> result.success(openAppSettings())
                    else -> result.notImplemented()
                }
            }
        // المايك في المصحف: تعرّف على الكلام على الجهاز، أوفلاين.
        val voice = Voice(this)
        // المساعد الصوتي: النطق بصوت النظام، ووقت الإقامة، والساعة.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/assistant")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> result.success(Assistant.speak(this, call.argument<String>("text") ?: ""))
                    "stop" -> {
                        Assistant.stop()
                        result.success(true)
                    }
                    "iqama" -> result.success(Assistant.iqamaLine(this))
                    "clock" -> result.success(Assistant.clockNow())
                    else -> result.notImplemented()
                }
            }
        // «يا بصيرة»: تشغيل/إيقاف السامع اللي في الخلفية.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/wake")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "on" -> {
                        WakeService.start(this)
                        result.success(true)
                    }
                    "off" -> {
                        WakeService.stop(this)
                        result.success(true)
                    }
                    "isOn" -> result.success(WakeService.isOn(this))
                    "status" -> result.success(WakeService.status(this))
                    "reply" -> result.success(WakeService.replyText(this))
                    "setReply" -> {
                        WakeService.setReply(this, call.argument<String>("text") ?: "")
                        result.success(true)
                    }
                    "enroll" -> {
                        // التسجيل ٢.٥ ثانية: على خيط خلفي، وإلا الشاشة بتقف لحد ما يخلص.
                        Thread {
                            val tpl = try {
                                KeywordSpot.record(this)
                            } catch (_: Throwable) {
                                null
                            }
                            if (tpl == null) {
                                result.success(-1)
                            } else {
                                KeywordSpot.save(this, tpl)
                                // ونفس التسجيل يدّي بصمة مبسطة لزرار «اختبر».
                                try {
                                    val bands = tpl[0].size
                                    val v = DoubleArray(bands + 1)
                                    for (f in tpl) for (b in 0 until bands) v[b] += f[b]
                                    for (b in 0 until bands) v[b] /= tpl.size.toDouble()
                                    VoicePrint.save(this, v)
                                } catch (_: Throwable) {
                                }
                                result.success(100)
                            }
                        }.start()
                    }
                    "testVoice" -> Thread {
                        val p = try {
                            VoicePrint.record(this)
                        } catch (_: Throwable) {
                            null
                        }
                        result.success(if (p == null) -1 else VoicePrint.score(this, p))
                    }.start()
                    "hasPrint" -> result.success(VoicePrint.hasPrint(this))
                    else -> result.notImplemented()
                }
            }
        val voiceChannel =
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/voice")
        // اللي المحرّك بيسمعه ولسه بيسمع، ومستوى الصوت، بيروحوا للشاشة في نفس اللحظة.
        voice.onPartial = { text ->
            try {
                voiceChannel.invokeMethod("partial", text)
            } catch (_: Throwable) {
            }
        }
        voice.onLevel = { rms ->
            try {
                voiceChannel.invokeMethod("level", rms)
            } catch (_: Throwable) {
            }
        }
        voiceChannel
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "available" -> result.success(voice.available())
                    "listen" -> voice.listen(result)
                    "settings" -> result.success(voice.openSettings())
                    else -> result.notImplemented()
                }
            }
        // Saving the shared cards and their text copies, and the ringer state so a success
        // sound never fires in silent mode.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/gallery")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveImage" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val name = call.argument<String>("name") ?: "baseera"
                        result.success(if (bytes == null) false else saveImage(bytes, name))
                    }
                    "saveText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val name = call.argument<String>("name") ?: "baseera"
                        result.success(saveText(text, name))
                    }
                    "ringer" -> result.success(ringerMode())
                    else -> result.notImplemented()
                }
            }
        // حفظ فيديو التلاوة: الصور بتيجي من فلاتر، والترميز والحفظ هنا.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/video")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "durations" -> {
                        val paths = call.argument<List<String>>("paths") ?: emptyList()
                        videoExec.execute { result.success(VideoEncoder.durations(paths)) }
                    }
                    "begin" -> {
                        val w = call.argument<Int>("width") ?: 1080
                        val h = call.argument<Int>("height") ?: 1920
                        val fps = call.argument<Int>("fps") ?: 30
                        val audio = call.argument<List<String>>("audio") ?: emptyList()
                        val name = call.argument<String>("name") ?: "baseera"
                        videoExec.execute {
                            try {
                                encoder?.cancel()
                                val out = File(cacheDir, "$name.mp4")
                                val enc = VideoEncoder(w, h, fps)
                                val seconds = enc.prepareAudio(audio, out)
                                enc.start(out)
                                encoder = enc
                                videoOut = out
                                runOnUiThread { result.success(seconds) }
                            } catch (e: Throwable) {
                                encoder = null
                                runOnUiThread { result.error("video", e.message ?: "failed", null) }
                            }
                        }
                    }
                    "frame" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        videoExec.execute {
                            try {
                                if (bytes != null) encoder?.frame(bytes)
                                runOnUiThread { result.success(true) }
                            } catch (e: Throwable) {
                                runOnUiThread { result.error("video", e.message ?: "failed", null) }
                            }
                        }
                    }
                    "finish" -> {
                        val name = call.argument<String>("name") ?: "baseera"
                        videoExec.execute {
                            val saved = try {
                                val enc = encoder ?: return@execute
                                val out = videoOut ?: return@execute
                                enc.finish(out)
                                encoder = null
                                saveVideo(out, name)
                            } catch (e: Throwable) {
                                false
                            }
                            runOnUiThread { result.success(saved) }
                        }
                    }
                    "cancel" -> {
                        videoExec.execute {
                            encoder?.cancel()
                            encoder = null
                            runOnUiThread { result.success(true) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        // The launcher icon is an activity-alias per occasion; exactly one is enabled at a time.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/icon")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "set" -> result.success(setIcon(call.argument<String>("id")))
                    "get" -> result.success(currentIcon())
                    else -> result.notImplemented()
                }
            }
    }

    /// Puts the PNG in the phone's gallery (Pictures/Baseera) through MediaStore.
    private fun saveImage(bytes: ByteArray, name: String): Boolean = try {
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, "$name.png")
            put(MediaStore.MediaColumns.MIME_TYPE, "image/png")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/Baseera")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }
        val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
        if (uri == null) return false
        contentResolver.openOutputStream(uri)?.use { it.write(bytes) } ?: return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
        }
        true
    } catch (e: Exception) {
        false
    }

    /// Writes the plain text copy next to it, in Downloads/Baseera.
    private fun saveText(text: String, name: String): Boolean = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, "$name.txt")
                put(MediaStore.MediaColumns.MIME_TYPE, "text/plain")
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/Baseera")
            }
            val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            if (uri == null) return false
            contentResolver.openOutputStream(uri)?.use { it.write(text.toByteArray()) } ?: return false
            true
        } else {
            val dir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: return false
            val file = java.io.File(dir, "$name.txt")
            file.writeText(text)
            true
        }
    } catch (e: Exception) {
        false
    }

    /// Puts the MP4 in the phone's gallery (Movies/Baseera) through MediaStore.
    private fun saveVideo(file: File, name: String): Boolean = try {
        if (!file.exists() || file.length() < 1024) return false
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, "$name.mp4")
            put(MediaStore.MediaColumns.MIME_TYPE, "video/mp4")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_MOVIES + "/Baseera")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }
        val uri = contentResolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
            ?: return false
        contentResolver.openOutputStream(uri)?.use { out ->
            file.inputStream().use { it.copyTo(out) }
        } ?: return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
        }
        true
    } catch (e: Exception) {
        false
    }

    /// normal / vibrate / silent, so the app can stay quiet when the phone is.
    private fun ringerMode(): String {
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return "normal"
        return when (am.ringerMode) {
            AudioManager.RINGER_MODE_SILENT -> "silent"
            AudioManager.RINGER_MODE_VIBRATE -> "vibrate"
            else -> "normal"
        }
    }

    private val iconAliases = mapOf(
        "default" to "IconDefault",
        "ramadan" to "IconRamadan",
        "fitr" to "IconFitr",
        "adha" to "IconAdha",
    )

    private fun iconComponent(alias: String) = ComponentName(packageName, "$packageName.$alias")

    private fun isEnabled(alias: String): Boolean =
        when (packageManager.getComponentEnabledSetting(iconComponent(alias))) {
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            PackageManager.COMPONENT_ENABLED_STATE_DISABLED -> false
            else -> alias == "IconDefault"
        }

    private fun currentIcon(): String =
        iconAliases.entries.firstOrNull { isEnabled(it.value) }?.key ?: "default"

    /// Enables the wanted alias first and hides the rest, so the launcher never ends up with none.
    private fun setIcon(id: String?): Boolean {
        val target = iconAliases[id ?: "default"] ?: return false
        packageManager.setComponentEnabledSetting(
            iconComponent(target),
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
            PackageManager.DONT_KILL_APP
        )
        for (alias in iconAliases.values) {
            if (alias == target) continue
            packageManager.setComponentEnabledSetting(
                iconComponent(alias),
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP
            )
        }
        return true
    }

    private fun pin(provider: String?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val cls = when (provider) {
            "PrayerWidgetProvider" -> PrayerWidgetProvider::class.java
            "AllWidgetProvider" -> AllWidgetProvider::class.java
            "QuranWidgetProvider" -> QuranWidgetProvider::class.java
            else -> return false
        }
        val mgr = AppWidgetManager.getInstance(this)
        if (!mgr.isRequestPinAppWidgetSupported) return false
        return mgr.requestPinAppWidget(ComponentName(this, cls), null, null)
    }
}

/** قناة إشعار مشغّل التلاوة: ظاهرة على شاشة القفل، وبنفس الأهمية الواطية اللي مالهاش صوت. */
object PlayerChannels {
    const val QURAN = "com.hematechno.baseera.quran"

    fun ensure(ctx: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        if (nm.getNotificationChannel(QURAN) != null) return
        val ch = android.app.NotificationChannel(QURAN, "تلاوة القرآن", android.app.NotificationManager.IMPORTANCE_LOW)
        ch.setShowBadge(false)
        ch.setSound(null, null)
        ch.enableVibration(false)
        ch.lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
        nm.createNotificationChannel(ch)
    }
}
