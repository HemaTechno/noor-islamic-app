package expo.modules.baseeraprayer

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition

class BaseeraPrayerModule : Module() {
  private val ctx get() = appContext.reactContext ?: throw IllegalStateException("no context")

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
