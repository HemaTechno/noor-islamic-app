package com.hematechno.baseera

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// AudioServiceActivity keeps the recitation service alive across configuration changes and
/// lets the media notification reopen the app. The widget channel is the only other native bit.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.hematechno.baseera/widget")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "refresh" -> {
                        Widgets.refreshAll(this)
                        result.success(true)
                    }
                    "pin" -> result.success(pin(call.argument<String>("provider")))
                    else -> result.notImplemented()
                }
            }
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
