#!/usr/bin/env bash
# Clean-install permission flow on a real Android system image (emulator).
#
# Proves, without a phone in hand:
#   1. a fresh install lands on «صلاحيات بصيرة» and cannot reach the app screens first
#   2. the screen lists all five permissions
#   3. denying one brings the screen back
#   4. granting all five lets the app through
#   5. nothing crashes along the way
#
# Exits non-zero on the first broken expectation, and always leaves screenshots,
# the UI dumps and the logcat in e2e-out/ for the job artifact.
set -uo pipefail

PKG=com.hematechno.baseera
APK=${APK:-Baseera-x86_64.apk}
OUT=e2e-out
mkdir -p "$OUT"

GATE='صلاحيات بصيرة'
HOME='الصلاة القادمة'

log() { echo "--- $*"; }

dump_logs() { adb logcat -d >"$OUT/logcat.txt" 2>/dev/null || true; }

fail() {
  log "FAIL: $*"
  adb exec-out screencap -p >"$OUT/failure.png" 2>/dev/null || true
  ui_dump failure-ui || true
  dump_logs
  exit 1
}

ui_dump() { # $1 = name
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/$1.xml" >/dev/null 2>&1
  cat "$OUT/$1.xml" 2>/dev/null
}

shot() { adb exec-out screencap -p >"$OUT/$1.png"; }

# wait_until <text> <seconds> <name> - polls the UI dump for a string
wait_until() {
  local text=$1 secs=$2 name=$3 t=0
  while [ "$t" -lt "$secs" ]; do
    if ui_dump "$name" | grep -qF "$text"; then
      log "found \"$text\" after ${t}s"
      return 0
    fi
    sleep 3
    t=$((t + 3))
  done
  return 1
}

launch() {
  adb shell am force-stop "$PKG"
  sleep 2
  adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
}

alive() { adb shell pidof "$PKG" >/dev/null 2>&1; }

# ---------------------------------------------------------------- clean install
log "uninstalling any previous copy so the install is clean"
adb uninstall "$PKG" >/dev/null 2>&1 || true
log "installing $APK"
adb install "$APK" || fail "apk did not install"
adb logcat -c
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0

# ------------------------------------------------------- 1. first launch = gate
log "first launch"
launch
wait_until "$GATE" 90 first-launch || fail "the permission screen never appeared on a clean install"
alive || fail "the app process died on first launch"
shot 01-first-launch

FIRST_UI=$(cat "$OUT/first-launch.xml")
for row in 'الإشعارات' 'الموقع' 'المنبهات الدقيقة' 'تشغيل في الخلفية' 'عدم الإزعاج'; do
  echo "$FIRST_UI" | grep -qF "$row" || fail "the permission screen is missing the «$row» row"
done
log "all five rows are on the screen"

# --------------------------------------- 2. the app must not be usable yet
if echo "$FIRST_UI" | grep -qF "$HOME"; then
  fail "the home screen is reachable before the permissions are granted"
fi
log "the app screens are still blocked"

# ----------------------------------------------------------- 3. deny the notifications
log "denying notifications and relaunching"
adb shell pm revoke "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
launch
wait_until "$GATE" 60 after-deny || fail "revoking notifications did not bring the permission screen back"
shot 02-after-deny
alive || fail "the app crashed after a permission was revoked"

# ----------------------------------------------------------- 4. grant everything
log "granting all five"
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
adb shell pm grant "$PKG" android.permission.ACCESS_FINE_LOCATION >/dev/null 2>&1 || true
adb shell pm grant "$PKG" android.permission.ACCESS_COARSE_LOCATION >/dev/null 2>&1 || true
adb shell appops set "$PKG" SCHEDULE_EXACT_ALARM allow >/dev/null 2>&1 || true
adb shell dumpsys deviceidle whitelist "+$PKG" >/dev/null 2>&1 || true
adb shell cmd notification allow_dnd "$PKG" >/dev/null 2>&1 || log "allow_dnd returned non-zero"

launch
if ! wait_until "$HOME" 90 after-grant; then
  shot 03-after-grant-blocked
  ui_dump 03-after-grant-blocked-ui || true
  fail "the app stayed behind the gate after every permission was granted"
fi
shot 03-after-grant
if cat "$OUT/after-grant.xml" | grep -qF "$GATE"; then
  fail "the permission screen is still on top after every permission was granted"
fi
log "the app went through once everything was granted"
alive || fail "the app crashed on the way in"

# ----------------------------------------------------------- 5. no crash anywhere
dump_logs
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then
  grep -A 30 "FATAL EXCEPTION" "$OUT/logcat.txt" | head -60
  fail "the app threw a fatal exception during the flow"
fi
if grep -qE "ReactNativeJS.*(TypeError|undefined is not|is not a function)" "$OUT/logcat.txt"; then
  grep -E "ReactNativeJS.*(TypeError|undefined is not|is not a function)" "$OUT/logcat.txt" | head -20
  fail "a JavaScript error was logged during the flow"
fi

log "PASS: clean install -> gate -> deny -> gate -> grant -> app"
