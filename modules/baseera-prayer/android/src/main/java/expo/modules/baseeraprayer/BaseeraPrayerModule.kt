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

    Function("testLock") {
      LockOverlay.show(ctx, "الفجر")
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
