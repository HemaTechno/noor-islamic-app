# بصيرة — Flutter port of `main` (exact copy + better icons/animations/logo/localized name)

He rejected "inspired by main". The Flutter app must reproduce `main` (the React Native app) exactly:
same 7 tabs, same screens, same content, same settings and behaviour. What improves: the icon system,
the animations (ui-moments), the app logo, and the app name localized (Arabic on Arabic devices,
English otherwise). One bundled release, quality over speed.

`main` is READ-ONLY source material (his words, 12:25). Never commit or push to it. Work stays on
branch `flutter`. RN source clone: `/tmp/repo` (main, shallow).

## Tab set in main (App.tsx)
1. الصلوات Prayer — PrayerScreen (363 l) + home/Shapes.tsx (406 l, 5 home shapes)
2. القرآن Quran — QuranScreen (123) → MushafView (152), QuranAudioScreen (387), TarteelScreen (777)
3. الأذكار Azkar — AzkarScreen (197) + DhikrAudioScreen (97)
4. أدوات Tools — ToolsScreen: Sidebar with الحديث HadithScreen (224), القبلة QiblaScreen (200),
   السبحة TasbihScreen (175), الصلاة ﷺ SalawatScreen (146), ذكر صوتي DhikrAudioScreen (97)
5. المنبهات Reminders — RemindersScreen (70) over settings.reminders
6. الإعدادات Settings — SettingsScreen (689)
7. مرشد Guide — GuideScreen (129), badge dot until seen

App-level, all in main: Onboarding (86), PermissionsGate (413), RestorePrompt (107),
BackgroundGuide (108), RemoteUI WelcomeAndUpdate (166), Dialog (93), AyahShare (197),
ColorPicker (79), dailyAyah (141), daily-hadith.json, hifz (100), compass (—), sheikh (140),
tarteelAlign (228), sounds, notifications (203), backup (178), secureStorage (205), native (133,
widgets + route from notification), installPing, doneSync, ota/remote, autostartGuide, guide (—).

## Shared vocabulary to mirror (already ported in spirit)
- theme.ts palettes → lib/theme.dart (8 themes: nest/emerald/night/royal/gold/rose/amoled/light).
  Cards use rgba(bgMid,0.78); tabBg rgba(bgMid,0.97). Light theme overrides.
- Glass: translucent card + top sheen gradient (white 10%→0, 64 px tall) + 1 px border.
- AppBackground: 3 radial glows (primary/gold/primary) — main HAS them, keep them.
- ui.tsx: Title, Section, Chip, Swatch, ToggleRow, Stepper, Card, Segmented, Sidebar (60 px pill bar,
  5 items), useTopPad = statusBar + 16, fmtHM, pad2.
- motion.tsx: RollingNumber, StrokeCheck, InkSwitch, TideBar, Pressable (fixed: fires once).

## Status
- [x] 0.4.0 shipped (5 tabs) — superseded by this port, but the theme/icons/motion/golden harness carry over.
- [x] Golden harness loads DejaVu too, so Latin letters and parentheses render in renders
      (test/golden_test.dart). Keep main's exact Arabic copy, parentheses included.
- [ ] settings model → lib/settings.dart (all of main's Settings type + DEFAULTS + mirror/quarantine keys)
- [ ] 7-tab shell (Dock with 7 items) + Screen/Title/Section/Chip/Segmented/Stepper/ToggleRow/Sidebar
- [ ] Prayer: 5 home shapes, iqama countdown, pre-alert, lock question, nudge, prayer-done map + streak
- [ ] Azkar + dhikr audio
- [ ] Tools: hadith, qibla, tasbih, salawat, dhikr audio
- [ ] Reminders
- [ ] Quran: list, mushaf, audio (19 reciters), tarteel
- [ ] Wird + groups (server https://baseera-ward.hematechno-baseera.workers.dev)
- [ ] Settings (all rows) + backup/restore + guide
- [ ] Onboarding, permissions gate, restore prompt, welcome/update
- [ ] Logo (assets/icon.png, adaptive-foreground/background from main) + launcher mipmaps
- [ ] Localized app name: res/values/strings.xml "Basira", res/values-ar/strings.xml "بصيرة",
      manifest android:label="@string/app_name"
- [ ] Release: version 1.0.0+<n>, tag flutter-1.0.0, prerelease asset Baseera-Flutter-1.0.0.apk

## Build / release (workspace box)
export PATH=/tmp/flutter/bin:$PATH PUB_CACHE=/tmp/pubcache
flutter analyze --no-fatal-infos --no-fatal-warnings && flutter test test/app_test.dart
flutter test test/golden_test.dart --update-goldens   # then tools read each PNG
rsync lib/ assets/ android/app/src/main/ pubspec.yaml test/ → /tmp/repo2, commit, push origin flutter
CI: .github/workflows/flutter-apk.yml (~6 min). Download artifact, check cert
11D38B2CDE1BBD1342B1F9DAE21F528AC251E382C73CC5C77F0B8A63D724315E + versionCode,
create tag on the full sha, POST release, upload asset to uploads.github.com, confirm anonymous 200.
Never attach the APK; link only. Report to main in short Egyptian Arabic.
