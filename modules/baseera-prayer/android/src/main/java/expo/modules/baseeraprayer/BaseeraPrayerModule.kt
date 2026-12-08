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
      val rn = Core.rawName(ctx, name) ?: return false
      val id = ctx.resources.getIdentifier(rn, "raw", ctx.packageName)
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

    Function("widgetLog") { WidgetLog.read(ctx) }

    Function("clearWidgetLog") { WidgetLog.clear(ctx) }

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

    Function("alarmVolume") {
      try {
        val am = ctx.getSystemService(android.content.Context.AUDIO_SERVICE) as android.media.AudioManager
        val cur = am.getStreamVolume(android.media.AudioManager.STREAM_ALARM)
        val max = am.getStreamMaxVolume(android.media.AudioManager.STREAM_ALARM).coerceAtLeast(1)
        cur.toDouble() / max
      } catch (e: Throwable) { -1.0 }
    }

    /** The adhan plays on the alarm stream: if that stream is at zero nothing can be heard, so the app offers the sound settings instead of changing the volume itself. */
    Function("openSoundSettings") {
      try {
        val i = Intent(Settings.ACTION_SOUND_SETTINGS)
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(i)
      } catch (e: Throwable) {}
      true
    }

    Function("openDndSettings") {
      try {
        val i = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(i)
      } catch (e: Throwable) {}
    }

    AsyncFunction("tarteelInit") { dir: String -> Tarteel.init(dir) }
    Function("tarteelStart") { Tarteel.start() }
    Function("tarteelPoll") { Tarteel.poll() }
    AsyncFunction("tarteelStop") { Tarteel.stop() }

    // Launcher icon variants. The four icons are activity-alias entries added by
    // plugins/withLauncherIcons.js; Android only shows the enabled ones. The chosen
    // alias is enabled before the others are disabled, so the app never loses its icon.
    AsyncFunction("setAppIcon") { variant: String ->
      val names = listOf("IconDefault", "IconNavy", "IconBlack", "IconCream")
      val chosen = if (names.contains(variant)) variant else "IconDefault"
      val pkg = ctx.packageName
      val pm = ctx.packageManager
      try {
        pm.setComponentEnabledSetting(
          android.content.ComponentName(pkg, "$pkg.$chosen"),
          android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
          android.content.pm.PackageManager.DONT_KILL_APP
        )
        for (n in names) {
          if (n == chosen) continue
          pm.setComponentEnabledSetting(
            android.content.ComponentName(pkg, "$pkg.$n"),
            android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            android.content.pm.PackageManager.DONT_KILL_APP
          )
        }
        true
      } catch (e: Throwable) {
        false
      }
    }

    AsyncFunction("getAppIcon") {
      val names = listOf("IconDefault", "IconNavy", "IconBlack", "IconCream")
      val pkg = ctx.packageName
      val pm = ctx.packageManager
      names.firstOrNull { n ->
        when (pm.getComponentEnabledSetting(android.content.ComponentName(pkg, "$pkg.$n"))) {
          android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
          android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> n == "IconDefault"
          else -> false
        }
      } ?: "IconDefault"
    }
    Function("tarteelCancel") { Tarteel.cancel() }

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
    Function("takeRoute") { Core.takeRoute(ctx) }
    Function("pinWidget") { name: String ->
      var ok = false
      try {
        if (Build.VERSION.SDK_INT >= 26) {
          val cls = Class.forName("expo.modules.baseeraprayer." + name)
          val comp = android.content.ComponentName(ctx, cls)
          val am = android.appwidget.AppWidgetManager.getInstance(ctx)
          if (am.isRequestPinAppWidgetSupported) ok = am.requestPinAppWidget(comp, null, null)
        }
      } catch (e: Throwable) { ok = false }
      ok
    }
    Function("quranPicked") {
      val sp = ctx.getSharedPreferences("baseera_quran_last", android.content.Context.MODE_PRIVATE)
      org.json.JSONObject()
        .put("reciter", sp.getString("reciter", "") ?: "")
        .put("surah", sp.getInt("surah", 0))
        .toString()
    }
    Function("quranSetReciter") { id: String ->
      try {
        ctx.getSharedPreferences("baseera_quran_last", android.content.Context.MODE_PRIVATE).edit().putString("reciter", id).apply()
      } catch (e: Throwable) {}
      true
    }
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

    // The folder is «بصيرة» in shared Documents, so it survives an uninstall and the person can
// find it in their file manager. Installs made before the rename still read from «Baseera».
    // ---- backup envelope: passkey -> PBKDF2-HMAC-SHA256 -> AES-256-GCM ------------
    // The passkey is never stored: not on the device, not in the file, not in a log. The
    // file carries only the salt, the iteration count, the IV and the ciphertext, so the
    // data can be read back on a fresh install by the person who knows the passkey, and by
    // nobody else. A wrong passkey fails the GCM tag, which is a clean "wrong passkey" and
    // never a partial import.
    val PBKDF2_ITERS = 210000

    fun deriveKey(pass: String, salt: ByteArray): ByteArray {
      val spec = javax.crypto.spec.PBEKeySpec(pass.toCharArray(), salt, PBKDF2_ITERS, 256)
      return javax.crypto.SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded
    }

    fun sealWithPass(json: String, pass: String): String {
      val salt = ByteArray(16).also { java.security.SecureRandom().nextBytes(it) }
      val iv = ByteArray(12).also { java.security.SecureRandom().nextBytes(it) }
      val key = deriveKey(pass, salt)
      val c = javax.crypto.Cipher.getInstance("AES/GCM/NoPadding")
      c.init(javax.crypto.Cipher.ENCRYPT_MODE, javax.crypto.spec.SecretKeySpec(key, "AES"), javax.crypto.spec.GCMParameterSpec(128, iv))
      val ct = c.doFinal(json.toByteArray(Charsets.UTF_8))
      val o = org.json.JSONObject()
      o.put("app", "baseera"); o.put("v", 3); o.put("enc", "AES-256-GCM"); o.put("kdf", "PBKDF2-HMAC-SHA256")
      o.put("iters", PBKDF2_ITERS)
      o.put("salt", android.util.Base64.encodeToString(salt, android.util.Base64.NO_WRAP))
      o.put("iv", android.util.Base64.encodeToString(iv, android.util.Base64.NO_WRAP))
      o.put("ct", android.util.Base64.encodeToString(ct, android.util.Base64.NO_WRAP))
      return o.toString()
    }

    // "" no file · "!need" sealed and no passkey given · "!bad" wrong passkey or tampered ·
    // otherwise the plain JSON (older plain files are returned as they are).
    fun openWithPass(text: String, pass: String): String {
      if (text.isEmpty()) return ""
      return try {
        val o = org.json.JSONObject(text)
        if (o.optInt("v", 0) != 3) return text
        if (pass.isEmpty()) return "!need"
        val salt = android.util.Base64.decode(o.getString("salt"), android.util.Base64.NO_WRAP)
        val iv = android.util.Base64.decode(o.getString("iv"), android.util.Base64.NO_WRAP)
        val ct = android.util.Base64.decode(o.getString("ct"), android.util.Base64.NO_WRAP)
        val key = deriveKey(pass, salt)
        val c = javax.crypto.Cipher.getInstance("AES/GCM/NoPadding")
        c.init(javax.crypto.Cipher.DECRYPT_MODE, javax.crypto.spec.SecretKeySpec(key, "AES"), javax.crypto.spec.GCMParameterSpec(128, iv))
        String(c.doFinal(ct), Charsets.UTF_8)
      } catch (e: Throwable) {
        "!bad"
      }
    }

    fun docsDir(): java.io.File = java.io.File(android.os.Environment.getExternalStoragePublicDirectory(android.os.Environment.DIRECTORY_DOCUMENTS), "بصيرة")
    fun docsDirOld(): java.io.File = java.io.File(android.os.Environment.getExternalStoragePublicDirectory(android.os.Environment.DIRECTORY_DOCUMENTS), "Baseera")
    fun storageOk(): Boolean = if (Build.VERSION.SDK_INT >= 30) android.os.Environment.isExternalStorageManager()
      else ctx.checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE) == android.content.pm.PackageManager.PERMISSION_GRANTED

    Function("openNotificationSettings") {
      try {
        val i = Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, ctx.packageName)
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(i)
      } catch (e: Throwable) {}
    }

    Function("openAppDetails") {
      try {
        val i = Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + ctx.packageName))
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(i)
      } catch (e: Throwable) {}
    }

    Function("hasStorageAccess") { try { storageOk() } catch (e: Throwable) { false } }

    Function("openStorageSettings") {
      try {
        val i = if (Build.VERSION.SDK_INT >= 30) Intent(android.provider.Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION, Uri.parse("package:" + ctx.packageName))
          else Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + ctx.packageName))
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try { ctx.startActivity(i) } catch (e: Throwable) {
          ctx.startActivity(Intent(android.provider.Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
      } catch (e: Throwable) {}
    }

    // ---- passkey kept on this phone, wrapped by the Android Keystore -------------------
    // So the backup keeps saving after the app restarts. The AES key is generated inside the
    // Keystore and cannot be exported; only the wrapped passkey (IV + ciphertext) is stored in
    // the app's private preferences. It is never in the backup file and never logged. An
    // uninstall deletes the key, so a reinstall always asks for the passkey.
    fun ksKey(): javax.crypto.SecretKey {
      val ks = java.security.KeyStore.getInstance("AndroidKeyStore"); ks.load(null)
      (ks.getKey("baseera_backup_pass", null) as? javax.crypto.SecretKey)?.let { return it }
      val g = javax.crypto.KeyGenerator.getInstance(android.security.keystore.KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
      g.init(android.security.keystore.KeyGenParameterSpec.Builder("baseera_backup_pass",
        android.security.keystore.KeyProperties.PURPOSE_ENCRYPT or android.security.keystore.KeyProperties.PURPOSE_DECRYPT)
        .setBlockModes(android.security.keystore.KeyProperties.BLOCK_MODE_GCM)
        .setEncryptionPaddings(android.security.keystore.KeyProperties.ENCRYPTION_PADDING_NONE)
        .setKeySize(256).build())
      return g.generateKey()
    }
    Function("rememberPass") { pass: String ->
      try {
        if (pass.isEmpty()) return@Function false
        val c = javax.crypto.Cipher.getInstance("AES/GCM/NoPadding")
        c.init(javax.crypto.Cipher.ENCRYPT_MODE, ksKey())
        val ct = c.doFinal(pass.toByteArray(Charsets.UTF_8))
        val blob = android.util.Base64.encodeToString(c.iv, android.util.Base64.NO_WRAP) + ":" + android.util.Base64.encodeToString(ct, android.util.Base64.NO_WRAP)
        ctx.getSharedPreferences("baseera_bk", android.content.Context.MODE_PRIVATE).edit().putString("p", blob).commit()
      } catch (e: Throwable) { false }
    }
    Function("recallPass") {
      try {
        val blob = ctx.getSharedPreferences("baseera_bk", android.content.Context.MODE_PRIVATE).getString("p", null) ?: return@Function ""
        val parts = blob.split(":")
        val c = javax.crypto.Cipher.getInstance("AES/GCM/NoPadding")
        c.init(javax.crypto.Cipher.DECRYPT_MODE, ksKey(), javax.crypto.spec.GCMParameterSpec(128, android.util.Base64.decode(parts[0], android.util.Base64.NO_WRAP)))
        String(c.doFinal(android.util.Base64.decode(parts[1], android.util.Base64.NO_WRAP)), Charsets.UTF_8)
      } catch (e: Throwable) { "" }
    }
    Function("forgetPass") {
      try { ctx.getSharedPreferences("baseera_bk", android.content.Context.MODE_PRIVATE).edit().remove("p").commit() } catch (e: Throwable) { false }
    }

    // ---- local data at rest: AES-256-GCM with a non-exportable Android Keystore key -----------
    // Every AsyncStorage value is sealed as "bsr1:" + base64(iv + ciphertext). The key never leaves the Keystore.
    // Kept for the life of the module: loading the AndroidKeyStore and asking the keymaster for the
    // key are Binder round-trips, and on some phones (Huawei's keymaster) each one costs a lot.
    var localKeyCache: javax.crypto.SecretKey? = null
    val localKeyLock = Any()
    // Synchronized: sealing now runs off the JS thread, and two calls that both found no key would
    // generate two keys and leave everything sealed with the first one unreadable.
    fun localKey(): javax.crypto.SecretKey = synchronized(localKeyLock) {
      localKeyCache?.let { return@synchronized it }
      val ks = java.security.KeyStore.getInstance("AndroidKeyStore"); ks.load(null)
      (ks.getKey("baseera_local_data", null) as? javax.crypto.SecretKey)?.let { localKeyCache = it; return@synchronized it }
      val g = javax.crypto.KeyGenerator.getInstance(android.security.keystore.KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
      g.init(android.security.keystore.KeyGenParameterSpec.Builder("baseera_local_data",
        android.security.keystore.KeyProperties.PURPOSE_ENCRYPT or android.security.keystore.KeyProperties.PURPOSE_DECRYPT)
        .setBlockModes(android.security.keystore.KeyProperties.BLOCK_MODE_GCM)
        .setEncryptionPaddings(android.security.keystore.KeyProperties.ENCRYPTION_PADDING_NONE)
        .setKeySize(256).build())
      val k = g.generateKey(); localKeyCache = k; k
    }
    // Async on purpose: these run off the JS thread. As synchronous functions they blocked the JS
    // thread on every single AsyncStorage read and write, and the whole app stopped answering taps.
    AsyncFunction("sealLocal") { plain: String ->
      try {
        val c = javax.crypto.Cipher.getInstance("AES/GCM/NoPadding")
        c.init(javax.crypto.Cipher.ENCRYPT_MODE, localKey())
        val ct = c.doFinal(plain.toByteArray(Charsets.UTF_8))
        "bsr1:" + android.util.Base64.encodeToString(c.iv + ct, android.util.Base64.NO_WRAP)
      } catch (e: Throwable) { "" }
    }
    AsyncFunction("openLocal") { blob: String ->
      try {
        val raw = android.util.Base64.decode(blob.removePrefix("bsr1:"), android.util.Base64.NO_WRAP)
        val c = javax.crypto.Cipher.getInstance("AES/GCM/NoPadding")
        c.init(javax.crypto.Cipher.DECRYPT_MODE, localKey(), javax.crypto.spec.GCMParameterSpec(128, raw.copyOfRange(0, 12)))
        "ok:" + String(c.doFinal(raw.copyOfRange(12, raw.size)), Charsets.UTF_8)
      } catch (e: Throwable) { "" }
    }

    Function("saveBackup") { plain: String, pass: String ->
      if (pass.isEmpty()) return@Function false
      val json = try {
        val sealed = sealWithPass(plain, pass)
        // verify before writing: a backup that cannot be opened again is worse than none
        if (openWithPass(sealed, pass) != plain) return@Function false
        sealed
      } catch (e: Throwable) { return@Function false }
      try {
        // With file access the backup is a plain file that survives uninstall and is found again by a fresh install.
        if (storageOk()) {
          try {
            val dir = docsDir(); dir.mkdirs()
            java.io.File(dir, "baseera-backup.json").writeText(json)
            return@Function true
          } catch (e: Throwable) {}
        }
        val cr = ctx.contentResolver
        if (Build.VERSION.SDK_INT >= 29) {
          val col = android.provider.MediaStore.Files.getContentUri("external")
          var uri: Uri? = null
          cr.query(col, arrayOf(android.provider.MediaStore.MediaColumns._ID), "${android.provider.MediaStore.MediaColumns.DISPLAY_NAME}=? AND ${android.provider.MediaStore.MediaColumns.RELATIVE_PATH} LIKE ?", arrayOf("baseera-backup.json", "Documents/بصيرة%"), null)?.use {
            if (it.moveToFirst()) uri = android.content.ContentUris.withAppendedId(col, it.getLong(0))
          }
          if (uri == null) {
            val v = android.content.ContentValues()
            v.put(android.provider.MediaStore.MediaColumns.DISPLAY_NAME, "baseera-backup.json")
            v.put(android.provider.MediaStore.MediaColumns.MIME_TYPE, "application/json")
            v.put(android.provider.MediaStore.MediaColumns.RELATIVE_PATH, "Documents/بصيرة")
            uri = cr.insert(col, v)
          }
          val u = uri ?: return@Function false
          cr.openOutputStream(u, "wt")!!.use { it.write(json.toByteArray(Charsets.UTF_8)) }
          true
        } else {
          val dir = docsDir(); dir.mkdirs()
          java.io.File(dir, "baseera-backup.json").writeText(json)
          true
        }
      } catch (e: Throwable) { false }
    }

    Function("readBackup") { pass: String ->
      var out = ""
      try {
        val f = java.io.File(docsDir(), "baseera-backup.json")
        if (f.exists() && f.canRead()) out = f.readText()
        if (out.isEmpty()) {
          val old = java.io.File(docsDirOld(), "baseera-backup.json")
          if (old.exists() && old.canRead()) out = old.readText()
        }
      } catch (e: Throwable) {}
      if (out.isEmpty() && Build.VERSION.SDK_INT >= 29) {
        try {
          val cr = ctx.contentResolver
          val col = android.provider.MediaStore.Files.getContentUri("external")
          var uri: Uri? = null
          cr.query(col, arrayOf(android.provider.MediaStore.MediaColumns._ID), "${android.provider.MediaStore.MediaColumns.DISPLAY_NAME}=? AND ${android.provider.MediaStore.MediaColumns.RELATIVE_PATH} LIKE ?", arrayOf("baseera-backup.json", "Documents/بصيرة%"), null)?.use {
            if (it.moveToFirst()) uri = android.content.ContentUris.withAppendedId(col, it.getLong(0))
          }
          val u = uri
          if (u != null) out = cr.openInputStream(u)!!.use { String(it.readBytes(), Charsets.UTF_8) }
        } catch (e: Throwable) {}
      }
      openWithPass(out, pass)
    }

    Function("refreshWidgets") {
      try { ExtraWidgets.updateAll(ctx) } catch (e: Throwable) { android.util.Log.e("BaseeraWidget", "refreshWidgets", e) }
      true
    }
    Function("restartApp") {
      try {
        val i = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)!!
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        val pi = android.app.PendingIntent.getActivity(ctx, 99, i, android.app.PendingIntent.FLAG_CANCEL_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE)
        val am = ctx.getSystemService(android.content.Context.ALARM_SERVICE) as android.app.AlarmManager
        val at = System.currentTimeMillis() + 400
        // set() is inexact: on 12+ and on Huawei it can be delayed for minutes, so the app died and never came back
        var exact = false
        if (android.os.Build.VERSION.SDK_INT >= 31) {
          try { if (am.canScheduleExactAlarms()) { am.setExactAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, at, pi); exact = true } } catch (e: Throwable) {}
        }
        if (!exact) {
          try { am.setExact(android.app.AlarmManager.RTC_WAKEUP, at, pi); exact = true } catch (e: Throwable) {}
        }
        if (!exact) am.set(android.app.AlarmManager.RTC_WAKEUP, at, pi)
      } catch (e: Throwable) {}
      android.os.Process.killProcess(android.os.Process.myPid())
    }

    Function("takePendingDone") { Core.takePendingDone(ctx) }

    Function("cancelLock") { prayer: String -> Core.cancelLock(ctx, prayer) }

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
