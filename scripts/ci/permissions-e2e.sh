#!/usr/bin/env bash
# Clean-install permission flow on a real Android system image (emulator).
#
# Proves, without a phone in hand:
#   1. a fresh install lands on «صلاحيات بصيرة» and the app screens are not reachable yet
#   2. the screen lists all five permissions
#   3. denying one brings the screen back
#   4. granting all five lets the app through
#   5. the «مرشد» tab opens, steps forward and is skippable
#   6. «دخلني على التطبيق» opens the app with a permission still closed (the way in that must never be dead)
#   7. nothing crashes along the way
#   8. in full mode, the passkey backup round trip (uninstall, reinstall, restore)
#
# Exits non-zero on the first broken expectation, and always leaves screenshots,
# the UI dumps and the logcat in e2e-out/ for the job artifact.
set -uo pipefail

# gate = the permission screen, the guide, and the way in without a permission (fast).
# full = all of that plus the passkey backup round trip (slow, needs the ward server).
E2E_MODE=${E2E_MODE:-gate}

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


# wait_until <text> <seconds> <name> - polls the UI dump for a string
wait_until() {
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

launch() {
  adb shell am force-stop "$PKG"
  sleep 2
  adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
}

alive() { adb shell pidof "$PKG" >/dev/null 2>&1; }

# ---------------------------------------------------------------- clean install
# On software emulation "boot completed" arrives long before the package service answers.
# Wait until the system really is ready, and retry the install, instead of failing on the first broken pipe.
log "waiting for the system services"
ready=0
for i in $(seq 1 60); do
  if adb shell pm path android 2>/dev/null | grep -q package: && adb shell cmd package list packages >/dev/null 2>&1 \
     && [ "$(adb shell getprop init.svc.bootanim 2>/dev/null | tr -d '\r')" = "stopped" ]; then ready=1; break; fi
  sleep 15
done
[ "$ready" = 1 ] && log "system services answer" || log "WARN: system services never answered cleanly, trying anyway"
sleep 30

log "uninstalling any previous copy so the install is clean"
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

# The bug this guards against: the welcome card used to be a second dialog on top of this screen,
# and taps on it never reached the app. The two must never be on screen at the same time.
if echo "$FIRST_UI" | grep -qF 'أهلاً بك في بصيرة'; then
  fail "the welcome card is on screen together with the permission gate (two dialogs at once)"
fi
log "no second dialog on top of the gate"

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
  # The welcome card can be sitting on top of the app here. It has to close on one tap.
  if wait_until 'أهلاً بك في بصيرة' 30 after-grant-welcome; then
    log "the welcome card is up; one tap has to close it"
    shot 03-welcome
    tap_text 'ابدأ' || fail "the welcome card is on screen but «ابدأ» cannot be tapped"
    sleep 2
    if ui_dump after-welcome | grep -qF 'أهلاً بك في بصيرة'; then
      fail "the welcome card did not close after tapping its button"
    fi
    log "PASS: the welcome card closed on one tap"
    wait_until "$HOME" 60 after-grant-home || fail "the app did not come through after closing the welcome card"
  else
    shot 03-after-grant-blocked
    ui_dump 03-after-grant-blocked-ui || true
    fail "the app stayed behind the gate after every permission was granted"
  fi
fi
shot 03-after-grant
if cat "$OUT/after-grant.xml" 2>/dev/null | grep -qF "$GATE"; then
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

# ------------------------------------- 5b. the welcome card closes on one tap
# The gate is behind us, so the welcome card is what the person sees. One tap must close it: a card
# whose button does nothing is the thing that blocked the phone.
shot 04-after-gate
if tap_text 'ابدأ'; then
  sleep 2
  if ui_dump 04b-after-welcome | grep -qF 'ابدأ'; then
    fail "the welcome card did not close after tapping its button"
  fi
  log "PASS: the welcome card closed on one tap"
else
  log "no welcome card on this launch (already seen), skipping its tap"
fi

# ------------------------------------------------------ 5c. the guide tab
# The «مرشد» tab: it opens, it steps forward, and it can be skipped back into the app.
log "the guide tab"
tap_text 'مرشد' || fail "no «مرشد» tab in the dock"
wait_until 'مرشد بصيرة' 60 guide-open || fail "the «مرشد» tab did not open the guide"
shot 05-guide-1
ui_dump guide-1 >/dev/null
grep -qF 'المواقيت والأذان' "$OUT/guide-1.xml" || fail "the first guide step is not the prayer times step"
tap_text 'التالي' || fail "the guide has no «التالي» button"
wait_until 'المصحف' 40 guide-2 || fail "the guide did not move to its second step"
shot 05-guide-2
tap_text 'تخطي' || fail "the guide has no «تخطي» button"
sleep 3
alive || fail "the app died when the guide was skipped"
wait_until "$HOME" 60 guide-exit || fail "skipping the guide did not return to the app"
log "PASS: the guide opens, steps forward, and is skippable"

# ----------------------------- 5d. a way into the app without any permission
# This is the screen that froze on the phone. Whatever the permissions do, the button that goes in
# has to answer, and the app behind it has to be reachable.
log "the way in with a permission still closed"
adb shell pm revoke "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
launch
wait_until "$GATE" 60 gate-again || fail "revoking notifications did not bring the permission screen back"
tap_text 'دخلني على التطبيق' || fail "the permission screen has no «دخلني على التطبيق» button"
wait_until "$HOME" 60 in-without-permissions || fail "tapping «دخلني على التطبيق» did not open the app"
if ui_dump in-without-permissions | grep -qF "$GATE"; then
  fail "the permission screen stayed on top after «دخلني على التطبيق»"
fi
alive || fail "the app died after going in without the permissions"
shot 05-in-without-permissions
log "PASS: the app is reachable with a permission still closed"

dump_logs
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then
  grep -A 30 "FATAL EXCEPTION" "$OUT/logcat.txt" | head -60
  fail "the app threw a fatal exception during the gate and guide flow"
fi
if grep -qE "ReactNativeJS.*(TypeError|undefined is not|is not a function)" "$OUT/logcat.txt"; then
  grep -E "ReactNativeJS.*(TypeError|undefined is not|is not a function)" "$OUT/logcat.txt" | head -20
  fail "a JavaScript error was logged during the gate and guide flow"
fi

if [ "$E2E_MODE" != "full" ]; then
  log "PASS (gate mode): clean install -> gate -> deny -> grant -> app -> guide -> skip -> in without a permission"
  exit 0
fi

log "putting the permissions back before the backup flow"
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
launch
wait_until "$HOME" 90 before-backup || fail "the app did not start for the backup flow"

# ---------------------------------------------------------- 6. backup round trip
# What he tries first: set a passkey, delete the app, install it again, type the passkey, and see
# his ward and the group come back. Every step below asserts; screenshots are only evidence.

PASS_OK='Passkey-2026-ok'
PASS_BAD='Wrong-passkey-1'

read -r SW SH < <(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1 | tr 'x' ' ')
SW=${SW:-1080}; SH=${SH:-2400}

scroll_down() { adb shell input swipe $((SW/2)) $((SH*7/10)) $((SW/2)) $((SH*3/10)) 350; sleep 1; }
scroll_up()   { adb shell input swipe $((SW/2)) $((SH*3/10)) $((SW/2)) $((SH*8/10)) 350; sleep 1; adb shell input swipe $((SW/2)) $((SH*3/10)) $((SW/2)) $((SH*8/10)) 350; sleep 1; }

tap_text() { # $1 = text to tap (matches text or content-desc)
  ui_dump tap >/dev/null
  local xy
  xy=$(python3 - "$OUT/tap.xml" "$1" <<'PY'
import re,sys,xml.etree.ElementTree as ET
path,needle=sys.argv[1],sys.argv[2]
try:
    t=ET.parse(path)
except Exception:
    print(''); raise SystemExit
for n in t.iter('node'):
    tx=(n.get('text') or '')+' '+(n.get('content-desc') or '')
    if needle in tx:
        m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
        if m:
            x1,y1,x2,y2=map(int,m.groups())
            print((x1+x2)//2,(y1+y2)//2); break
PY
)
  [ -n "$xy" ] || return 1
  adb shell input tap $xy
  sleep 2
}

# tap_text_scroll <text>: look for it, scrolling down up to 6 times
tap_scroll() {
  local i
  for i in 0 1 2 3 4 5 6; do
    tap_text "$1" && return 0
    scroll_down
  done
  return 1
}

# tap_edit <hint>: taps the first EditText whose text/hint is exactly the placeholder (labels with the same words are ignored)
tap_edit() {
  ui_dump edit >/dev/null
  local xy
  xy=$(python3 - "$OUT/edit.xml" "$1" <<'PY'
import re,sys,xml.etree.ElementTree as ET
path,needle=sys.argv[1],sys.argv[2]
try: t=ET.parse(path)
except Exception:
    print(''); raise SystemExit
for n in t.iter('node'):
    if 'EditText' not in (n.get('class') or ''): continue
    if needle in ((n.get('text') or '')+' '+(n.get('hint') or '')+' '+(n.get('content-desc') or '')):
        m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
        if m:
            x1,y1,x2,y2=map(int,m.groups()); print((x1+x2)//2,(y1+y2)//2); break
PY
)
  [ -n "$xy" ] || return 1
  adb shell input tap $xy
  sleep 1
}

# type_into <placeholder> <value>: scrolls to the field if needed, taps it and types ASCII
type_into() {
  local i
  for i in 0 1 2 3 4 5 6; do
    if tap_edit "$1"; then
      adb shell input text "$2"; sleep 1
      adb shell input keyevent 4 >/dev/null 2>&1 || true
      sleep 1
      return 0
    fi
    scroll_down
  done
  return 1
}

# page_has <text> [scrolls]: true if the text shows up on the current screen or while scrolling down
page_has() {
  local i
  for i in 0 1 2 3 4 5; do
    ui_dump page >/dev/null
    grep -qF "$1" "$OUT/page.xml" && return 0
    scroll_down
  done
  return 1
}

# value_after <label>: the number shown right before a label like «يوم متواصل» in the UI dump
ward_snapshot() { # $1 = name  -> writes $OUT/$1.snap with "done/target", streak and the group code
  scroll_up
  ui_dump "$1-top" >/dev/null
  python3 - "$OUT/$1-top.xml" >"$OUT/$1.snap" <<'PY'
import re,sys,xml.etree.ElementTree as ET
t=ET.parse(sys.argv[1]); texts=[(n.get('text') or '').strip() for n in t.iter('node')]
texts=[x for x in texts if x]
prog=next((x for x in texts if re.fullmatch(r'\d+\s*/\s*\d+',x)),'')
streak=''
for i,x in enumerate(texts):
    if x=='يوم متواصل' and i>0: streak=texts[i-1]
    if x=='يوم متواصل' and i+1<len(texts) and not streak: streak=texts[i+1]
print('progress='+prog.replace(' ',''))
print('streak='+streak)
PY
  cat "$OUT/$1.snap"
}

go_to_ward() {
  tap_text 'القرآن' || return 1
  sleep 2
  tap_text 'الورد اليومي' || return 1
  sleep 2
}

grant_all() {
  adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
  adb shell pm grant "$PKG" android.permission.ACCESS_FINE_LOCATION >/dev/null 2>&1 || true
  adb shell pm grant "$PKG" android.permission.ACCESS_COARSE_LOCATION >/dev/null 2>&1 || true
  adb shell appops set "$PKG" SCHEDULE_EXACT_ALARM allow >/dev/null 2>&1 || true
  adb shell dumpsys deviceidle whitelist "+$PKG" >/dev/null 2>&1 || true
  adb shell cmd notification allow_dnd "$PKG" >/dev/null 2>&1 || true
}

log "ward: finish today's pages"
go_to_ward || fail "could not open the daily ward screen (القرآن > الورد اليومي)"
shot 04a-ward-open
for i in 1 2 3; do tap_text '+٥' || fail "the +٥ chip is not on the ward screen"; done
sleep 2

log "ward: create a group"
type_into 'اسم المجموعة' 'E2E-Group' || fail "no group-name field"
type_into 'اسمك' 'Tester' || fail "no name field"
tap_scroll 'اعمل المجموعة' || fail "no create-group button"
sleep 6
page_has 'E2E-Group' || fail "the group card did not appear after creating a group (is the ward server reachable?)"
ui_dump group-card >/dev/null
GROUP_CODE=$(grep -oE 'BSR[0-9]{3,6}' "$OUT/group-card.xml" | head -1)
[ -n "$GROUP_CODE" ] || fail "the group has no code on its card"
log "group code $GROUP_CODE"

ward_snapshot before >/dev/null
BEFORE_PROGRESS=$(grep '^progress=' "$OUT/before.snap" | cut -d= -f2)
BEFORE_STREAK=$(grep '^streak=' "$OUT/before.snap" | cut -d= -f2)
log "before: progress=$BEFORE_PROGRESS streak=$BEFORE_STREAK"
[ -n "$BEFORE_PROGRESS" ] || fail "could not read today's progress from the ward screen"
[ -n "$BEFORE_STREAK" ] || fail "could not read the streak from the ward screen"
shot 04-state-before-uninstall

log "settings: set the passkey and write the backup"
tap_text 'الإعدادات' || fail "no settings tab"
sleep 2
type_into 'الباسكي' "$PASS_OK" || fail "no passkey field in settings"
type_into 'تأكيد الباسكي' "$PASS_OK" || fail "no passkey confirmation field"
tap_scroll 'احفظ الباسكي واعمل نسخة' || fail "no save-passkey button"
sleep 4
page_has 'اتحفظت نسختك' || { shot 04b-backup-not-saved; fail "the app did not confirm that the backup was saved"; }
tap_text 'تمام' || true
shot 04c-backup-saved

BK=$(adb shell find /sdcard/Documents -name 'baseera-backup*' 2>/dev/null | tr -d '\r' | head -1)
[ -n "$BK" ] || fail "no backup file in shared Documents after the app said it saved"
adb shell cat "$BK" >"$OUT/backup-before.json" 2>/dev/null
[ -s "$OUT/backup-before.json" ] || fail "the backup file is empty"
log "backup file $(wc -c <"$OUT/backup-before.json") bytes"
if grep -qa 'E2E-Group' "$OUT/backup-before.json" || grep -qa "$GROUP_CODE" "$OUT/backup-before.json"; then
  fail "the backup file contains readable data: it is not sealed"
fi
log "the backup file is sealed (no group name or code in clear)"

log "uninstalling the app"
adb uninstall "$PKG" >/dev/null 2>&1 || true
adb shell pm list packages | grep -q "$PKG" && fail "the package is still installed after uninstall"
log "reinstalling"
inst=0
for i in $(seq 1 12); do adb install "$APK" && { inst=1; break; }; sleep 20; done
[ "$inst" = 1 ] || fail "the apk did not install again"
adb logcat -c
grant_all
launch

wait_until 'عندك نسخة احتياطية' 90 restore-card || { shot 05-no-restore-card; fail "after a reinstall the restore card did not appear (backup file not found by the new install)"; }
shot 05-restore-card
log "the restore card is up"

log "wrong passkey must not restore anything"
type_into 'الباسكي' "$PASS_BAD" || fail "no passkey field on the restore card"
tap_text 'استرجاع' || fail "no restore button"
wait_until 'الباسكي غلط' 30 wrong-pass || fail "a wrong passkey was not rejected with «الباسكي غلط»"
grep -qF 'عندك نسخة احتياطية' "$OUT/wrong-pass.xml" || fail "the restore card closed after a wrong passkey"
shot 06-wrong-passkey
log "wrong passkey rejected, card still up"

log "right passkey restores"
adb shell input keyevent KEYCODE_CTRL_LEFT KEYCODE_A >/dev/null 2>&1 || true
for i in $(seq 1 20); do adb shell input keyevent 67; done
type_into 'الباسكي' "$PASS_OK" || fail "no passkey field to retype"
tap_text 'استرجاع' || fail "no restore button (second try)"
sleep 12
ui_dump after-restore >/dev/null
if grep -qF 'عندك نسخة احتياطية' "$OUT/after-restore.xml"; then
  shot 07-restore-failed
  fail "the right passkey did not restore the backup"
fi
alive || { launch; sleep 8; }
wait_until "$HOME" 90 after-restore-home || fail "the app did not come back after the restore"

go_to_ward || fail "could not open the ward screen after the restore"
ward_snapshot after >/dev/null
AFTER_PROGRESS=$(grep '^progress=' "$OUT/after.snap" | cut -d= -f2)
AFTER_STREAK=$(grep '^streak=' "$OUT/after.snap" | cut -d= -f2)
log "after: progress=$AFTER_PROGRESS streak=$AFTER_STREAK"
shot 08-after-restore
[ "$AFTER_PROGRESS" = "$BEFORE_PROGRESS" ] || fail "today's pages changed across the restore: $BEFORE_PROGRESS -> $AFTER_PROGRESS"
[ "$AFTER_STREAK" = "$BEFORE_STREAK" ] || fail "the streak changed across the restore: $BEFORE_STREAK -> $AFTER_STREAK"
log "pages and streak are identical before and after"

page_has 'العضوية محتاجة لمسة واحدة' || { shot 09-no-rejoin; fail "the group card is not in the one-tap rejoin state after the restore"; }
ui_dump rejoin >/dev/null
grep -qF "$GROUP_CODE" "$OUT/rejoin.xml" || fail "the group card shows a different code than $GROUP_CODE"
grep -qF 'ادخل تاني بالكود' "$OUT/rejoin.xml" || fail "the rejoin button is missing"
log "the group card says one tap rejoins, with the same code"

tap_text 'ادخل تاني بالكود' || fail "could not tap the rejoin button"
sleep 6
page_has 'E2E-Group' || fail "the group did not load after rejoining"
if page_has 'ادخل تاني بالكود'; then fail "still asking to rejoin after tapping"; fi
shot 10-rejoined

log "automatic saves must survive an app restart (the Keystore holds the passkey, nobody types it)"
BK2=$(adb shell find /sdcard/Documents -name 'baseera-backup*' 2>/dev/null | tr -d '\r' | head -1)
SUM1=$(adb shell md5sum "$BK2" 2>/dev/null | cut -d' ' -f1)
[ -n "$SUM1" ] || fail "cannot read the backup file before the restart test"
adb shell am force-stop "$PKG"; sleep 2
launch
wait_until "$HOME" 120 after-force-stop || fail "the app did not start after being force-stopped"
go_to_ward || fail "could not open the ward screen after the restart"
tap_text '+١' || fail "no +١ chip after the restart"
sleep 3
adb shell input keyevent KEYCODE_HOME; sleep 20
SUM2=$(adb shell md5sum "$BK2" 2>/dev/null | cut -d' ' -f1)
[ "$SUM1" != "$SUM2" ] || fail "the backup file was not refreshed after a restart: the passkey was not kept on the phone"
log "the backup file was refreshed by itself after a restart"

dump_logs
if grep -q "FATAL EXCEPTION" "$OUT/logcat.txt"; then
  grep -A 30 "FATAL EXCEPTION" "$OUT/logcat.txt" | head -60
  fail "the app threw a fatal exception during the backup flow"
fi
log "PASS: passkey backup -> uninstall -> reinstall -> wrong passkey rejected -> right passkey restores pages, streak and group card -> backup keeps refreshing after a restart"
