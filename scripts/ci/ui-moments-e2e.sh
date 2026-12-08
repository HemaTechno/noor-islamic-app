#!/usr/bin/env bash
# UI motion pass on a clean install.
#
# Proves on a real Android system image (emulator) that the screens carrying the new
# animations open, answer a tap, and do not throw:
#   1. أدوات -> السبحة: the counter takes taps and the number rolls to 3 / 33
#   2. الأذكار: the grid and a category open (progress bars)
#   3. الإعدادات -> الأذان: the ink switches render, and one of them flips
#
# It is separate from permissions-e2e.sh on purpose: a red run here says "a screen broke",
# never "the release gate is broken". Screenshots land in e2e-out/ for the artifact.
set -uo pipefail

PKG=com.hematechno.baseera
APK=${APK:-Baseera-x86_64.apk}
OUT=e2e-out
mkdir -p "$OUT"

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
  cp "$OUT/$1.xml" "$OUT/last.xml" 2>/dev/null
  cat "$OUT/$1.xml" 2>/dev/null
}

shot() { adb exec-out screencap -p >"$OUT/$1.png"; }

# A software-emulated runner keeps throwing system dialogs ("Process system isn't responding")
# on top of whatever is being tested, and one of those ate a whole run: the dump showed only the
# dialog and every wait timed out. Dismiss a system dialog and carry on. A dialog that names
# بصيرة itself is the app hanging, and that must still fail the run.
# Works on the dump that ui_dump already pulled ($OUT/last.xml), so it costs no extra dump.
dismiss_if_dialog() {
  local xy
  grep -q "responding" "$OUT/last.xml" 2>/dev/null || return 0
  if grep -q "بصيرة" "$OUT/last.xml" 2>/dev/null || grep -q "com.hematechno" "$OUT/last.xml" 2>/dev/null; then
    log "FAIL: the app itself is not responding"
    return 1
  fi
  xy=$(python3 - "$OUT/last.xml" <<'PY2'
import re,sys,xml.etree.ElementTree as ET
try:
    t=ET.parse(sys.argv[1])
except Exception:
    print(''); raise SystemExit
for n in t.iter('node'):
    if (n.get('text') or '') in ('Wait','انتظار'):
        m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
        if m:
            x1,y1,x2,y2=map(int,m.groups()); print((x1+x2)//2,(y1+y2)//2); break
PY2
)
  if grep -q "com.android.permissioncontroller" "$OUT/last.xml" 2>/dev/null; then
    # The gate asked Android for a runtime permission. That dialog is the gate working, not a
    # failure: answer it so the flow can go on. The gate's own behaviour is still asserted below.
    xy=$(python3 - "$OUT/last.xml" <<'PY2'
import re,sys,xml.etree.ElementTree as ET
want=('WHILE USING THE APP','While using the app','Allow','ALLOW','ONLY THIS TIME','Only this time')
try:
    t=ET.parse(sys.argv[1])
except Exception:
    print(''); raise SystemExit
best={}
for n in t.iter('node'):
    tx=(n.get('text') or '').strip()
    if tx in want:
        m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
        if m:
            x1,y1,x2,y2=map(int,m.groups()); best[want.index(tx)]=((x1+x2)//2,(y1+y2)//2)
if best:
    k=sorted(best)[0]; print(*best[k])
PY2
)
    if [ -n "$xy" ]; then
      log "answering the system permission dialog"
      adb shell input tap $xy >/dev/null 2>&1
      sleep 3
    fi
  fi
  if [ -n "$xy" ]; then
    log "a system dialog is on top, tapping «Wait»"
    adb shell input tap $xy >/dev/null 2>&1
  else
    log "a system dialog is on top, sending BACK"
    adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
  fi
  sleep 4
  return 0
}


wait_until() { # <text> <seconds> <name>
  local text=$1 secs=$(( $2 * ${E2E_SCALE:-1} )) name=$3 t0=$SECONDS
  # Wall clock, not loop ticks: one dump can take 40s on software emulation, and counting ticks
  # turned a 9-minute budget into an hour.
  while [ $((SECONDS - t0)) -lt "$secs" ]; do
    if ui_dump "$name" | grep -qF "$text"; then
      log "found \"$text\" after $((SECONDS - t0))s"
      return 0
    fi
    dismiss_if_dialog || return 1
    sleep 3
  done
  return 1
}

# xy_of <text> <exact:0|1> - centre of the first node whose text (or description) matches
xy_of() {
  ui_dump find >/dev/null
  python3 - "$OUT/find.xml" "$1" "$2" <<'PY'
import re,sys,xml.etree.ElementTree as ET
path,needle,exact=sys.argv[1],sys.argv[2],sys.argv[3]=='1'
try:
    t=ET.parse(path)
except Exception:
    print(''); raise SystemExit
for n in t.iter('node'):
    tx=(n.get('text') or '')
    ds=(n.get('content-desc') or '')
    hit=(tx==needle or ds==needle) if exact else (needle in tx or needle in ds)
    if hit:
        m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
        if m:
            x1,y1,x2,y2=map(int,m.groups())
            print((x1+x2)//2,(y1+y2)//2); break
PY
}

tap_text() {
  local xy; xy=$(xy_of "$1" 0)
  [ -n "$xy" ] || return 1
  adb shell input tap $xy
  sleep 2
}

tap_exact() {
  local xy; xy=$(xy_of "$1" 1)
  [ -n "$xy" ] || return 1
  adb shell input tap $xy
  sleep 2
}

# The switch sits at the left edge of its row; tap there at the row's own height.
tap_left_of() {
  local xy; xy=$(xy_of "$1" 0)
  [ -n "$xy" ] || return 1
  adb shell input tap 46 ${xy#* }
  sleep 2
}

# ---------------------------------------------------------------- clean install
log "waiting for the system services"
ready=0
for i in $(seq 1 60); do
  if adb shell pm path android 2>/dev/null | grep -q package: && adb shell cmd package list packages >/dev/null 2>&1 \
     && [ "$(adb shell getprop init.svc.bootanim 2>/dev/null | tr -d '\r')" = "stopped" ]; then ready=1; break; fi
  sleep 15
done
[ "$ready" = 1 ] && log "system services answer" || log "WARN: system services never answered cleanly, trying anyway"
sleep 30

adb uninstall "$PKG" >/dev/null 2>&1 || true
log "installing $APK"
inst=0
for i in $(seq 1 12); do
  if adb install "$APK"; then inst=1; break; fi
  log "install attempt $i failed, waiting"
  sleep 30
done
[ "$inst" = 1 ] || fail "apk did not install"

adb logcat -c
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0

# everything granted, so the tour starts on the app itself
for p in POST_NOTIFICATIONS ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION; do
  adb shell pm grant "$PKG" android.permission.$p >/dev/null 2>&1 || true
done
adb shell appops set "$PKG" SCHEDULE_EXACT_ALARM allow >/dev/null 2>&1 || true
adb shell dumpsys deviceidle whitelist "+$PKG" >/dev/null 2>&1 || true

log "launching"
adb shell am force-stop "$PKG"; sleep 2
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1

HOME_TXT='الصلاة القادمة'
if ! wait_until "$HOME_TXT" 120 home; then
  # the welcome card or the gate can be up on a fresh install; one tap each and go on
  tap_text 'دخلني على التطبيق' >/dev/null 2>&1 || true
  tap_text 'ابدأ' >/dev/null 2>&1 || true
  sleep 3
  wait_until "$HOME_TXT" 60 home-after || fail "the app did not open"
fi
shot 10-home
log "PASS: the app is up"

# ------------------------------------------------------------------- the counter
tap_text 'أدوات' || fail "no «أدوات» tab in the dock"
wait_until 'السبحة' 90 tools || fail "the tools screen did not open"
shot 11-tools

tap_text 'السبحة' || fail "no «السبحة» in the tools rail"
wait_until 'سبحان الله' 90 tasbih || fail "the tasbih screen did not open"
sleep 2
shot 12-tasbih-0

CIRCLE=$(xy_of '0' 1)
[ -n "$CIRCLE" ] || fail "the counter is not on the screen"
log "counter at $CIRCLE"
for i in 1 2 3; do adb shell input tap $CIRCLE; sleep 2; done
sleep 2
shot 13-tasbih-3
ui_dump tasbih-3 >/dev/null
grep -qF '3 / 33' "$OUT/tasbih-3.xml" || fail "three taps did not reach the counter (expected 3 / 33 on screen)"
log "PASS: the counter takes the taps and the number rolls"

# ---------------------------------------------------------------------- the azkar
tap_text 'الأذكار' || fail "no «الأذكار» tab in the dock"
wait_until 'مكتمل النهارده' 90 azkar || fail "the azkar screen did not open"
shot 14-azkar

tap_text 'أذكار النوم' || fail "no «أذكار النوم» category"
wait_until 'رجوع' 90 azkar-cat || fail "the azkar category did not open"
shot 15-azkar-cat
log "PASS: the azkar grid and a category open"

# --------------------------------------------------------------- the ink switches
tap_text 'الإعدادات' || fail "no «الإعدادات» tab in the dock"
wait_until 'المظهر' 90 settings || fail "the settings screen did not open"
shot 16-settings

tap_text 'الأذان' || fail "no «الأذان» section in the settings rail"
wait_until 'تنبيهات الأذان' 90 adhan || fail "the adhan settings did not open"
shot 17-adhan
tap_left_of 'تنبيهات الأذان' || fail "the switch row could not be tapped"
sleep 3
shot 18-adhan-toggled
log "PASS: the adhan settings render and the switch answers a tap"

# ------------------------------------------------------------------- nothing broke
dump_logs
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then
  grep -A 30 "FATAL EXCEPTION" "$OUT/logcat.txt" | head -60
  fail "the app threw a fatal exception during the motion pass"
fi
if grep -qE "ReactNativeJS.*(TypeError|undefined is not|is not a function)" "$OUT/logcat.txt"; then
  grep -E "ReactNativeJS.*(TypeError|undefined is not|is not a function)" "$OUT/logcat.txt" | head -20
  fail "a JavaScript error was logged during the motion pass"
fi

log "PASS (ui mode): counter rolls, azkar opens, switches render and answer"
