package expo.modules.baseeraprayer

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition

class BaseeraPrayerModule : Module() {
  private val ctx get() = appContext.reactContext ?: throw IllegalStateException("no context")
  private var preview: android.media.MediaPlayer? = null

  private fun stopPreview() {
    try { preview?.stop() } catch (e: Throwable) {}
    try { preview?.release() } catch (e: Throwable) {}
    preview = null
  }

  /** Plays a bundled res/raw sound once, for in-app previews (adhan, dhikr, success). */
  private fun playRaw(name: String): Boolean {
    stopPreview()
    return try {
      val id = ctx.resources.getIdentifier(name, "raw", ctx.packageName)
      if (id == 0) return false
      val mp = android.media.MediaPlayer.create(ctx, id) ?: return false
      mp.setOnCompletionListener { stopPreview() }
      mp.start()
      preview = mp
      true
    } catch (e: Throwable) { false }
  }

  override fun definition() = ModuleDefinition {
    Name("BaseeraPrayer")

    Function("schedule") { json: String ->
      Core.save(ctx, json)
      Core.refresh(ctx)
    }

    Function("importSound") { src: String, title: String ->
      Core.importSound(ctx, src, title)
    }

    Function("canScheduleExact") {
      Core.canExact(ctx)
    }

    Function("hasOverlayPermission") {
      LockOverlay.canDraw(ctx)
    }

    Function("openOverlaySettings") {
      LockOverlay.openSettings(ctx)
    }

    Function("hasDndAccess") {
      if (Build.VERSION.SDK_INT < 23) true
      else {
        val nm = ctx.getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        nm.isNotificationPolicyAccessGranted
      }
    }

    Function("openDndSettings") {
      try {
        val i = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(i)
      } catch (e: Throwable) {}
    }

    Function("quranPlay") { payload: String, index: Int ->
      val i = Intent(ctx, QuranMediaService::class.java).setAction(QuranMediaService.ACTION_START)
        .putExtra(QuranMediaService.EXTRA_PAYLOAD, payload)
        .putExtra(QuranMediaService.EXTRA_INDEX, index)
      try {
        if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
        true
      } catch (e: Throwable) { false }
    }
    Function("quranCommand") { action: String ->
      val i = Intent(ctx, QuranMediaService::class.java).setAction(action)
      try {
        if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
        true
      } catch (e: Throwable) { false }
    }
    Function("quranSeek") { seconds: Double ->
      try { QuranMedia.player?.seekTo((seconds * 1000).toInt()); true } catch (e: Throwable) { false }
    }
    Function("quranState") { QuranMedia.state().toString() }
    Function("previewSound") { name: String -> playRaw(name) }
    Function("testDhikr") { clip: String, title: String, body: String ->
      Core.postEvent(ctx, Core.Event(System.currentTimeMillis(), title, body, clip))
      true
    }

    Function("stopPreview") { stopPreview() }
    Function("downloadNotify") { text: String, done: Int, total: Int -> try { Core.downloadNotify(ctx, text, done, total) } catch (e: Throwable) {}; true }
    Function("downloadClear") { try { Core.downloadClear(ctx) } catch (e: Throwable) {}; Core.dlCancel = false; true }
    Function("downloadCancelled") { Core.dlCancel }
    Function("downloadResetCancel") { Core.dlCancel = false; true }

    Function("testLock") {
      LockOverlay.show(ctx, "الفجر")
    }

    Function("isIgnoringBattery") {
      val pm = ctx.getSystemService(android.content.Context.POWER_SERVICE) as android.os.PowerManager
      pm.isIgnoringBatteryOptimizations(ctx.packageName)
    }

    Function("openBatterySettings") {
      try {
        val i = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:${ctx.packageName}"))
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(i)
      } catch (e: Throwable) {
        try {
          val i = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
          i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
          ctx.startActivity(i)
        } catch (e2: Throwable) {}
      }
    }

    Function("openAutostartSettings") {
      val tries = listOf(
        "com.huawei.systemmanager" to "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
        "com.huawei.systemmanager" to "com.huawei.systemmanager.appcontrol.activity.StartupAppControlActivity",
        "com.huawei.systemmanager" to "com.huawei.systemmanager.startupmgr.ui.StartupAwakedAppListActivity",
        "com.huawei.systemmanager" to "com.huawei.systemmanager.optimize.process.ProtectActivity",
        "com.huawei.systemmanager" to "com.huawei.systemmanager.power.ui.HwPowerManagerActivity",
        "com.hihonor.systemmanager" to "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
        "com.miui.securitycenter" to "com.miui.permcenter.autostart.AutoStartManagementActivity",
        "com.coloros.safecenter" to "com.coloros.safecenter.permission.startup.StartupAppListActivity",
        "com.coloros.safecenter" to "com.coloros.safecenter.startupapp.StartupAppListActivity",
        "com.oppo.safe" to "com.oppo.safe.permission.startup.StartupAppListActivity",
        "com.oplus.battery" to "com.oplus.powermanager.fuelgaue.PowerUsageModelActivity",
        "com.iqoo.secure" to "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity",
        "com.iqoo.secure" to "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager",
        "com.vivo.permissionmanager" to "com.vivo.permissionmanager.activity.BgStartUpManagerActivity",
        "com.samsung.android.lool" to "com.samsung.android.sm.ui.battery.BatteryActivity",
        "com.samsung.android.sm_cn" to "com.samsung.android.sm.ui.ram.AutoRunActivity",
        "com.asus.mobilemanager" to "com.asus.mobilemanager.autostart.AutoStartActivity",
        "com.asus.mobilemanager" to "com.asus.mobilemanager.powersaver.PowerSaverSettings",
        "com.oneplus.security" to "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity",
        "com.letv.android.letvsafe" to "com.letv.android.letvsafe.AutobootManageActivity",
        "com.evenwell.powersaving.g3" to "com.evenwell.powersaving.g3.exception.PowerSaverExceptionActivity",
        "com.transsion.phonemaster" to "com.cyin.himgr.autostart.AutoStartActivity",
        "com.itel.autostart" to "com.itel.autostart.MainActivity",
        "com.htc.pitroad" to "com.htc.pitroad.landingpage.activity.LandingPageActivity"
      )
      var done = false
      for ((pkg, cls) in tries) {
        if (done) break
        try {
          val i = Intent().setClassName(pkg, cls)
          i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
          ctx.startActivity(i)
          done = true
        } catch (e: Throwable) {}
      }
      if (!done) {
        try {
          val i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${ctx.packageName}"))
          i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
          ctx.startActivity(i)
        } catch (e: Throwable) {}
      }
      done
    }

    Function("openExactAlarmSettings") {
      if (Build.VERSION.SDK_INT >= 31) {
        val i = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${ctx.packageName}"))
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(i)
      }
    }
  }
}
