package com.hematechno.baseera

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.pm.PackageManager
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
