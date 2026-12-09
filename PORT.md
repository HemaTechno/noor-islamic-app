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
- [x] settings model → lib/settings.dart (all of main's Settings type + DEFAULTS + mirror/quarantine keys)
- [x] 7-tab shell (Dock with 7 items) + AppTitle/Section/Chip2/Segmented/AppStepper/ToggleRow/Sidebar/Glass/AppBackground
- [x] fonts: main's own IBM Plex Sans Arabic (UIReg/UIBold) + AmiriQuran/Ruqaa/Amiri, set as the app-wide
      DefaultTextStyle family (Text outside a Material has no theme font, that is what produced tofu).
- [x] reminders screen (all rows), guide screen (7 steps verbatim), salawat ring counter, tasbih (6 phrases),
      dhikr audio (his own dhikr_1..3 recordings, assembled from assets/b64)
- [ ] Prayer: 5 home shapes, iqama countdown, pre-alert, lock question, nudge, prayer-done map + streak
- [x] Azkar: category grid + detail with per-dhikr counters, daily reset (lib/screens/azkar.dart)
- [x] Tools: hadith, qibla (sensors_plus, tilt-compensated heading, drawn Kaaba, manual offset)
- [x] Tools: tasbih, salawat, dhikr audio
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

## Traps found while porting (read before writing more screens)
- RN `lineHeight` is pixels; Flutter `TextStyle.height` is a MULTIPLE of fontSize. Convert (px / fontSize).
- Scrollables must pass `primary: false`, otherwise every screen shares the PrimaryScrollController and a
  screen opens already scrolled (this is why content appeared at the bottom).
- Any full-size overlay (flash, glow) must be wrapped in IgnorePointer or it swallows taps.
- `Stack` inside `Glass` shrank the content; the sheen is now a CustomPaint behind the padded child.
- Bidi: a string like "٠ / ٣٣" needs `textDirection: TextDirection.ltr` or it flips.
- Text with no Material ancestor uses the root DefaultTextStyle (no font family) — the app sets it once in
  MaterialApp.builder.

- Numbers: main prints plain digits for counters/stats (tasbih) and Arabic-Indic only for prayer times.
  Arabic-Indic zero ٠ is a dot, so it must never be the big counter glyph.
- Long labels break the tools Sidebar (two lines push the icon); keep sub-tool labels to one short word.

- Settings: main's الويدجت tab, backup/restore, encryption report, boot log and app-icon switch are native
  Android work (Kotlin AppWidget + Keystore + shortcut icons) and are NOT ported yet. Say so if asked.
- Settings: main has 5 home shapes; only ring and list exist here, so the picker offers those two.

- Big data files (quran.json, hadith/*.json) hang under `flutter test` when read through rootBundle.
  lib/asset_io.dart is the seam: production uses rootBundle, the render tests swap in a file read.
  Still confirm the files are inside the APK before shipping.
- QURAN ASSET NOT YET VERIFIED: assets/quran.json (1.4 MB, from scripts/fetch-quran.mjs) is declared in
  pubspec, but `flutter test` hangs when loading it through rootBundle here (jsonDecode itself takes 100ms,
  so it is the test harness, not the data). Before the release, build the APK and confirm the file is inside
  (unzip -l app-release.apk | grep quran.json) and that the tab opens on a device/emulator. Do not call the
  Quran tab done until that check passes.

## Release 0.5.0 (build 249)
- first build where all seven tabs render: prayer (5 shapes), quran (mushaf + surah list), azkar, tools
  (hadith, qibla, tasbih, salawat, dhikr audio), reminders, settings (4 tabs), guide.
- still missing: daily wird + tarteel audio inside the Quran tab, the Android widget tab, backup/restore.

## Wird (lib/wird.dart + lib/screens/wird.dart) — ported after 0.5.0
- model/store: target, time, days, goals, streak, best, group session under its own key (like main),
  pending queue for reads made offline, streakOf() same arithmetic as src/wird.ts.
- API: same worker (baseera-ward...), same endpoints and same error strings (not_found / group_full / network).
- screen: today card (+1/+2/+5/تراجع, TideBar), streak/best card, create-group card (ختمة/أجزاء/صفحات,
  amount + days steppers, live share hint), join-by-code card with a 400 ms debounce preview,
  rejoin card, group card (code + copy, goal/share/progress/daysLeft, share-changed and
  members-changed notes, streak_broke line, owner limit stepper, turn, members, تحديث / اخرج).
- rail: Quran tab is now المصحف / السور / الورد اليومي.
- numbers: streak counters stay plain digits (main prints {w.streak} raw); goal/share labels are
  Arabic-Indic like main's toLocaleString('ar-EG').
- NOT tested: no network in the render harness, so create/join/sync paths have only been read, not run.
  The group card is rendered from a seeded fixture (wirdTestGroup in lib/screens/wird.dart, set only by
  test/golden_test.dart -> goldens/2h_wird_group.png) and was inspected; the network paths are still
  unexercised. Members' streak numbers are plain digits like main's {m.streak}; goal/share labels are
  Arabic-Indic like main's toLocaleString('ar-EG').

## Tilawa (lib/screens/quran_audio_view.dart) — ported after 0.5.0
- Quran tab rail is now المصحف / السور / الورد اليومي / تلاوة (main's four).
- banner (now playing / reciter / كل السور | المفضلة / sleep timer 15-30-60), reciter picker bottom
  sheet (19 reciters, same ids and CDN bases as src/quranAudio.ts), bulk download with the same
  warning text, surah rows (badge, آية count, أون لاين / محفوظة على الجهاز, favourite star, per-surah
  download with % progress, long-press to delete), player bar (title · reciter, saved/online line,
  times, seek by tap, prev/next, play/pause, close).
- player: audioplayers (the app's single Audio.player), streaming from the mp3quran CDN or the saved
  file. RN used a Kotlin foreground service with lock-screen controls; there is NO lock-screen /
  notification player here yet, and playback stops when Android kills the app.
- audioPlugin flag in lib/audio.dart lets the render tests build the tab without the plugin.
- ALSO FIXED: Audio.playDhikr had an escaped `\$clip`, so dhikr audio looked for a file literally
  named "$clip.mp3". It now interpolates.
- NOT tested: actual playback, seek, downloads (no device, no network here). Only the layout was rendered.

## Background recitation (lib/player.dart) — audio_service + just_audio
- QuranPlayer is a BaseAudioHandler: the mushaf is one queue per reciter (saved files or CDN urls),
  media notification with play/pause, previous, next and stop, lock-screen controls, keeps playing
  with the screen off or the app closed (foreground service, mediaPlayback type).
- initQuranPlayer() runs in main() inside try/catch; audioPlugin=false in tests skips it.
- sleep timer now lives in the service (setSleepTimer), so it still stops after the app is closed.
- MainActivity now extends AudioServiceActivity; manifest has the AudioService service,
  MediaButtonReceiver, FOREGROUND_SERVICE and FOREGROUND_SERVICE_MEDIA_PLAYBACK.
- NOT verified on a device: notification, lock-screen controls, surviving a kill.

## Next: home-screen widget (plan)
`main` has no android/ folder in the repo (managed workflow), so there is no widget code to copy —
it has to be written here, matching main's widget as it looks on his phone (ask for a screenshot if
the look matters). Plan:
1. Dart side: when prayer times are computed (lib/prayer.dart) write a small JSON to SharedPreferences
   (today's five times + hijri date + city + the next prayer) under key `widget-v1`, then call a
   method channel `baseera/widget` with `refresh`.
2. Kotlin: AppWidgetProvider `BaseeraWidget` reading that key, three RemoteViews layouts
   (small: next prayer + time; medium: five times row; large: + hijri date), tap opens the app.
   Update on APPWIDGET_UPDATE, on the Dart `refresh` call, and by an AlarmManager set to the next
   prayer time so it rolls over without opening the app.
3. Manifest: receiver + appwidget-provider XML (minWidth/minHeight, updatePeriodMillis 0,
   previewImage, resizeMode).
4. Verify: `unzip -l app-release.apk | grep -i widget` after the CI build, and render the layouts
   with `aapt`/screenshot if possible; otherwise say plainly it is unverified on a device.

## Home-screen widgets — first pass (done)
- Dart: lib/widget_bridge.dart writes one JSON blob to shared prefs (`widget-v1`: hijri, next key/time/
  minutes, the five times, wird) and asks the launcher to redraw through MethodChannel
  com.hematechno.baseera/widget. Called from the prayer screen right after nextPrayer().
- Kotlin: BaseeraWidgets.kt — WidgetData (reads the Flutter shared-prefs key), Widgets.buildPrayer /
  buildAll, PrayerWidgetProvider and AllWidgetProvider; MainActivity handles `refresh` and `pin`
  (requestPinAppWidget on API 26+).
- res: layout/widget_prayer.xml, layout/widget_all.xml, drawable/widget_bg.xml, values/widget_styles.xml,
  xml/widget_{prayer,all}_info.xml, widget strings in both locales, two receivers in the manifest.
- Settings: new الويدجت tab with the two pin buttons and the honest line that the recitation widget is
  not there yet.
- NOT done / NOT verified: the recitation (Quran player) widget, widget background photo + colours from
  main's widget tab, the battery/alarm roll-over so the widget updates at the next prayer without opening
  the app, and the actual RemoteViews rendering (no Android SDK or device here — only the Kotlin compile
  on CI proves it builds).

## Backup / restore (lib/backup.dart + settings > معلومات) — done
- A backup is one JSON file: every shared-preference entry with its type, so a restore is exact.
  The group membership token is stripped from the wird record on export and never written back, so a
  shared file cannot carry someone's group session; after a restore the group needs one tap to rejoin.
- Export writes to a temp file and opens the share sheet (share_plus); import picks a .json
  (file_picker 13 static API) and writes the entries back, then reloads SettingsStore.
- NOT done: main's encrypted "save now" (Keystore passkey) — this port stores plainly and does not
  encrypt at rest, by decision after the Huawei Keystore freeze. Say so if asked about encryption.

## Recitation widget (QuranWidgetProvider) — done
- layout/widget_quran.xml: surah title, reciter, progress bar, prev / play-pause / next.
- Its buttons are Android media-button broadcasts aimed at audio_service's MediaButtonReceiver, so
  play/pause and skip work from the home screen with the app closed.
- Dart writes the now-playing state into the same widget JSON (`quran` object) at most every 5 s and
  on every play/pause/surah change (lib/widget_bridge.dart pushQuranNow).
- Settings widget tab has the third pill.
- NOT verified: the RemoteViews look, and whether the media-button broadcast really drives the service
  from a widget. That needs a phone.

## Widget style (colour, opacity, text colour, accent, photo) — done
- WidgetCfg was already ported in lib/settings.dart; the payload now carries a `style` copy, and
  pushWidgetStyle() rewrites it when the person changes something in the widget tab.
- Layouts are a FrameLayout with a w_bg ImageView behind the content; Kotlin draws a rounded-rect
  bitmap in the chosen colour/opacity, or the chosen photo dimmed, so corners and alpha survive
  RemoteViews. Text and accent colours are applied per widget, and the hijri line hides when off.
- Settings > الويدجت: colour swatches for card/text/accent, opacity chips (معتم/وسط/شفاف), the hijri
  toggle, and a photo picker that copies the picture into app storage.
- NOT done from main's widget tab: photo crop/zoom (photoZoom/X/Y), font choice (Ruqaa/Amiri), icon
  style, per-row toggles, city/weather lines (no weather data in the widget), separate styles for the
  prayer-row and marker widgets, and the live preview card.

## Widget tab — full (main's tab, complete)
Everything main's widget tab offers is now in the Flutter settings tab and carried to the native
widget through the `style` block of the `widget-v1` JSON:
- live preview card at the top of the tab: photo or card colour + opacity, corner radius, dates,
  next prayer in the chosen font, countdown, city + temperature. It is drawn from the settings being
  edited (draft state, like main: nothing reaches the widget until حفظ التعديلات).
- card colour / text colour / accent colour from main's exact palettes, opacity slider + the two
  chips, and the four line toggles (city, hijri, gregorian, weather).
- photo: pick from the phone (copied into app support as widget-bg-<ms>.jpg, old file deleted),
  then crop it: drag to move, slider to zoom, saved as photoZoom/photoX/photoY. The same
  cover+zoom+centre arithmetic is implemented twice on purpose — lib/widget_ui.dart (preview and
  crop frame) and BaseeraWidgets.kt cardBitmap — so the card on the home screen matches the frame.
- font for the prayer name: المرعي / رقعة / أميري. RemoteViews cannot set a font at runtime, so the
  two card layouts exist in three font variants (widget_{prayer,all}{,_ruqaa,_amiri}.xml) and the
  fonts are also copied into res/font/. If the base layout changes, regenerate the variants:
  `for f in prayer all; do sed 's|@font/ui_bold|@font/ruqaa|' widget_$f.xml > widget_${f}_ruqaa.xml; done`
  (same for amiri).
- icons: shape (accent / text colour / none) and on-off, drawn in Kotlin as tinted bitmaps
  (sunrise, sun, sunset, moon, bell, weather) so no icon font or drawable has to ship.
- prayer card (الشاملة): icons on/off, countdown instead of the clock for the next prayer, accent
  highlight on the next prayer, per-prayer on/off (a hidden column is GONE, so the rest spread out),
  icon tint, card background colour and radius.
- counter card (الصلاة): prayer name above the counter in the chosen font (showDay), bell icon,
  its own background colour and radius.
- city + temperature line: temperature comes from open-meteo (no key) in lib/widget_bridge.dart,
  cached 30 minutes in prefs (`widget-weather`), and simply absent when there is no network.
  City name follows the language chips (عربي / English) through cityLabel().
- Bell only, not main's bell+pin pair: there is nothing behind a pin on our side.
- NOT verified: RemoteViews rendering (no Android SDK or device here), the fonts inside the widget,
  the photo crop on the home screen, the weather fetch, and the countdown rollover. CI only proves
  it compiles. Say so plainly when delivering.

## Backup is encrypted (0.7.1)
- The export is no longer a plaintext dump. The file is an envelope: v2, aes-256-gcm,
  pbkdf2-hmac-sha256 with 120000 iterations, salt/nonce/mac/ciphertext in base64 (lib/backup.dart).
- The key comes from a passphrase the person types at export (with confirmation) and again at
  restore. Nothing is stored, nothing touches the Keystore, so the Huawei Keystore freeze cannot
  come back. A wrong passphrase fails the GCM tag and nothing is written.
- Old plaintext v1 files still restore, so a backup he already has is not stranded.
- test/backup_test.dart proves the round trip, that the file does not contain the data in the clear,
  that a wrong passphrase opens nothing, and that a plain v1 file still restores. CI runs it.

## In-place upgrade from the React Native app: nothing is migrated
- The RN app keeps its data in AsyncStorage (SQLite `databases/RKStorage`), the Flutter app in
  SharedPreferences (`shared_prefs/FlutterSharedPreferences.xml`, keys prefixed `flutter.`), and the
  key names differ too (RN `settings-v4` vs the port's `settings-v1`). So installing the Flutter APK
  over the RN one leaves his old data on disk untouched, but the Flutter app starts fresh: settings,
  wird target/streak, favourites and group membership all look reset.
- Nothing is destroyed: going back to the RN version shows his old data again, as long as app data
  was never cleared. There is no importer from the RN store yet.

## Migration from the React Native app (0.7.2)
- The old app keeps everything in AsyncStorage, which on Android is a SQLite file in our own app
  data dir (`databases/RKStorage`, table `catalystLocalStorage`). lib/rn_migrate.dart opens it
  read-only (also tries `AsyncStorage` / `AsyncStorage.sqlite`) and copies the rows.
- Both apps already share key names, so the copy is direct: settings-v4, settings-mirror-v1,
  settings-saved-at, wird-v1, wird-group-v1, prayer-done, tasbih-v2, salawat-v2, quran-mark.
  Two exceptions: `quran-audio-reciter` becomes `quran-reciter`, and `mushaf-page` comes back as an
  int and `quran-favs` as a string list, because the new app reads those types (a copied string
  would silently read as missing).
- Two paths, as main asked: on first launch the migration runs by itself only when the new app is
  still empty (isFreshInstall); when the new app already has data, the معلومات tab shows a one-time
  "استرجع بيانات النسخة القديمة" button instead of overwriting anything. A flag (rn-migrated-v1)
  stops it running twice.
- test/rn_migrate_test.dart builds rows shaped exactly like the old app's own keys/values and proves:
  the types come back right, SettingsStore.load() then reads his theme/homeShape/preMin/widget/
  reminders, a second run does nothing, and a used app is not treated as fresh. CI runs it.
- NOT verified: the real SQLite read on a phone (no Android device or plugin here) — the file name
  and the query are the thin part, and only he can confirm the data really appears after installing
  over 1.1.244.

## 0.7.3 — the home cards, the widget fix, the guide

- **Home cards** (`lib/daily.dart`): `DailyHadithCard` (the same 118 KB list as main's
  `src/data/daily-hadith.json`, picked by day number so the hadith matches main's), `AyahOfDayCard`
  (the 25 curated ayahs from `src/dailyAyah.ts`, heart + share), `PrayerStreakCard` (the same
  `streakStats` maths as `src/prayer.ts`, week strip lettered like `toLocaleDateString('ar-EG',
  {weekday:'narrow'})`). Wired into the home tab in the same order as `PrayerScreen.tsx`.
- **Widget "Problem loading widget"**: `android.widget.Space` is not a RemoteViews-supported view,
  so the launcher threw while inflating `widget_prayer*.xml` and `widget_all*.xml`. Replaced with an
  empty weighted `TextView`. The Quran widget's `?android:attr/progressBarStyleHorizontal` became
  `@android:style/Widget.ProgressBar.Horizontal` (theme attrs are not reliable in the host), and the
  two small widgets' background bitmap dropped from 600x320 to 480x256 to keep the update parcel small.
- **Guide is a first-run screen**: it is no longer a tab. `main.dart` reads `guide-seen` before the
  first frame, shows the guide full screen on a fresh install, and drops it for good afterwards;
  it stays reachable from Settings → معلومات → افتح المرشد.
- **Permissions**: `lib/perm_sheet.dart` explains notifications + exact alarms before the system
  dialogs; shown after the guide, and on demand from Settings → معلومات.
- **Motion**: `AnimatedSwitcher` between tabs, `FadeSlideIn` (in `lib/motion.dart`) staggering the
  three home cards.

### 0.7.3 release
- build 254, tag `flutter-0.7.3`, sha `62e60aba9f496785e8353bdf42c5c6fffa15862b`,
  release id 474748196, asset id 853981397, 76,612,308 B,
  sha256 `95ae6a90572019a77a4d64d889b9ab4cf681f618cbb57b816028212aa3f50461`,
  cert `11D38B2C…315E`, anonymous download 200.

## Launcher icons per occasion (unreleased)
- Four icons ship in the APK: `default`, `ramadan`, `fitr`, `adha` — each an adaptive icon
  (`mipmap-anydpi-v26/ic_launcher_<v>.xml`) plus legacy square/round PNGs at every dpi, generated
  from the app's own cream line-art mark (same arch, same lettering) with a per-occasion palette
  and, on the round variant, a thin gold ring.
- The manifest gives each one an `<activity-alias>` (`.IconDefault/.IconRamadan/.IconFitr/.IconAdha`)
  carrying the LAUNCHER filter; `MainActivity` no longer has it. Only the default alias is enabled in
  the manifest, so a fresh install always has a launcher entry.
- `MainActivity` channel `com.hematechno.baseera/icon` (`set`/`get`) enables the wanted alias first
  and then disables the rest, with `DONT_KILL_APP`, so the launcher never has zero.
- `lib/app_icon.dart`: `autoIconId` uses the hijri calendar (Ramadan = month 9, Eid al-Fitr = 1-3
  Shawwal, Eid al-Adha = 10-13 Dhu al-Hijjah), `wantedIcon` lets a manual pick win, and
  `syncAppIcon()` runs at boot and after a pick. Test `test/app_icon_test.dart` walks 400 days.
- Settings → المظهر → «أيقونة التطبيق» shows a preview chip per variant (assets/icons/*.png).

## Splash and the animated start-up screen (unreleased)
- The native launch logo is now 200dp (was 140dp) at every dpi, and `values-v31/styles.xml` uses
  `windowSplashScreenAnimatedIcon` so Android 12+ keeps it that size instead of shrinking it.
- `lib/splash.dart` is the app's own start-up screen: the logo breathing over a gold glow with a
  sweeping arc, shown while the stored flags load (`_guideSeen == null` in `main.dart`).
- Goldens that show `Image.asset` must `precacheImage` inside `tester.runAsync` before the capture,
  or the tiles come out empty (that is how the icon picker rendered blank the first time).

## Hijri date card (unreleased)
- `lib/hijri_card.dart`: hijri day + month big, the hijri year under it, a hairline, then the
  Gregorian date, with a drawn crescent in a soft glow on the leading side and faint rings clipped
  inside the card. It sits on the home tab after the ayah card, fed the same `_now` as the rest.
- Share renders the card itself through a `RepaintBoundary` at 3x to a PNG in the temp dir and
  hands it to the system share sheet (`share_plus`), so what is shared is the card, not a link.
- The date comes from `HijriCalendar.fromDate(now)` — the device's own calculation, no hardcoding.

## Loading and download states (unreleased)
- `lib/loading.dart`: `BaseeraLoading` — a gold arc sweeping a quiet ring, with a label and an
  optional determinate value. Replaced every bare `CircularProgressIndicator` (prayer times,
  mushaf, wird, hadith, the wird member sheet).
- Tilawa: while the whole mushaf downloads, a panel shows the determinate ring, "بنزّل المصحف كامل",
  `done من total سورة · n٪` and a وقف button; the outline button above hides so the stop action is
  not said twice. Per-surah rows keep their percent + TideBar.
- Render hook `quranTestBulk` (like `quranTestPlaying`) lets the goldens show the panel at a fixed
  point.

## Press feedback and a still clock (unreleased)
- `Pressable` now backs every tappable `Glass`, so any card gives a little under the finger and
  springs back, the same everywhere. Nothing moves at rest, so no golden changes.
- `lib/clock.dart`: `clockNow()` replaced every `DateTime.now()` in the app. Production behaviour is
  identical; the golden test pins `testNow` to one instant so the renders stop drifting with the
  wall clock (they used to fail on every run as the countdown moved).

### 0.7.4 release
- build 255, tag `flutter-0.7.4`, sha `ee6e07748abe3a061e38637583e2ebe1ea3fe65a`,
  release id 474785309, asset id 854131102, 77,788,824 B,
  sha256 `c9f7fb5e75d6591cda31b914c64bab6b304f0605ad5b60d1c0bedea1e0d5d4c1`,
  cert `11D38B2C…315E`, anonymous download 200.
- In it: equal-width dock with an inset pill and a soft floor under the bar, countdown that scales
  instead of clipping, Arabic-Indic words in the settings card, the branded loading state and the
  tilawa download panel, occasion icons, splash, hijri card, home cards, widget fix, guide.
- Open for the next build: the city label says «القاهرة» even after a location fix. Show
  «موقعك الحالي» once a fix exists (no reverse geocoding, the app stays offline), and keep the manual
  city picker.

## City name, top mask, version honesty (unreleased, on top of the 0.7.4 tag)
- `Loc.label`: a name the user typed wins, else «موقعك الحالي» once a real fix exists, else the
  القاهرة fallback. `Loc.setName` saves/clears the `loc-city` key that `Loc.load` already reads.
  No reverse geocoding: the app stays offline and never invents a name.
- Settings → المواقيت → «اسم المدينة» row with a «تغيير» dialog (empty = back to auto).
  `widget_bridge.cityLabel` now maps «موقعك الحالي» → "Your location" for the English widget.
- `Sidebar` paints a top scrim, so a scrolling list no longer shows through the gaps around the pill.
- The about screen printed a hardcoded 0.7.2/253 while the build was 0.7.4/255. It now reads
  `appVersion`/`appBuild`, and `test/version_test.dart` fails if they drift from pubspec.
- pubspec still says 0.7.4+255: bump to 0.7.5+256 only when main says ship.

## Hand-written values swept (unreleased)
Class of bug: a number or name typed into the code that should come from state.
- About screen version/build: was 0.7.2/253 in code while shipping 0.7.4/255 → `appVersion`/`appBuild`
  plus `test/version_test.dart` against pubspec.
- City: `Loc.label` (typed name → «موقعك الحالي» → القاهرة) instead of a fixed string; the home
  source note and the widget both read it.
- Streak card: `/٥` and `5 - doneToday` → `fardKeys.length`.
- Surah count: four `114` literals in the player → `surahs.length`.
- Mushaf pages: `List.generate(605, …)` → built from the data's last page, and the page counter
  shows `Quran.pages.length - 1` instead of a typed `604`.
- The ayah card printed a like count of «١» that never changed → the heart is a private mark now,
  no invented tally.

## Share, success tone, and the hijri card (unreleased, staged for 0.7.5)
- `lib/card_share.dart`: one sheet for آية اليوم and حديث اليوم — share the card as a picture, save
  the picture to the gallery, share the words, save the words. The picture is flattened over the
  theme background (a translucent card would otherwise arrive see-through) and the card is wrapped
  in a `RepaintBoundary` keyed per card.
- Native `com.hematechno.baseera/gallery` channel: `saveImage` (MediaStore → Pictures/Baseera),
  `saveText` (MediaStore → Download/Baseera on Q+, app folder below), `ringer`.
- Success tone: `assets/sounds/done.mp3` (0.55s, two soft partials, no melody), `Audio.playDone`
  checks the phone's ringer through the channel and stays quiet on silent/vibrate. Settings →
  الأذان → «نغمة قصيرة لما تعلّم صلاة» (`Settings.doneSound`, on by default).
- Hijri card: the content column was a non-positioned Stack child, so it took its width from its
  own content, sat flush right and pushed the Gregorian year past the card's padding where the
  ClipRRect cut it. It is now pinned to the content width; the date and the hijri line use
  FittedBox(scaleDown) instead of ellipsis, and the card clamps the system text scale to 1.2.
  Rendered at 320dp with a 135% font (`11b_hijri_card_narrow.png`) to prove nothing clips.
- The card carries the arch from `assets/logo_mark.png` (the mark without the wordmark, cut from
  logo.png) small on the left, balancing the crescent.

## ويدجت واحدة: العدّاد + التلاوة (مرحلة ٠.٧.٥)

- القرار: ويدجت واحدة بدل اتنين. العدّاد هو البطل، وتحته سطر واحد «هجري · ميلادي · المكان»،
  وسطر صغير لاسم الشيخ والسورة، وخمسة أزرار في صف واحد متساوي المسافات:
  الشيخ السابق / السورة السابقة / تشغيل-إيقاف / السورة التالية / الشيخ التالي.
  الضغط على جسم الويدجت يفتح شاشة الذكر الصوتي جوه التطبيق.
- `lib/widget_now.dart` هو الرسم المرجعي للويدجت بالـdp الحقيقي (٤×٢ = ٣٢٨×١٥٢، ٤×٤ = ٣٢٨×٣٢٨).
  الـlayout الأصلي في `android/app/src/main/res/layout/` لازم يطابق هذا الملف سطر بسطر،
  وأي تعديل في المقاسات يتم هنا الأول وبعده في الـXML.
- علامة «الله» المائية: `assets/calligraphy_allah.png` (خط الرقعة، كريمي، شفاف، مقصوص على الحبر)،
  شفافية ٥.٥٪ ومرفوعة لفوق شوية عشان الأرقام تفضل نضيفة. مش صورة من النت.
- العدّاد لازم `textDirection: ltr` (وفي الـXML `android:textDirection="ltr"`)،
  وإلا الـbidi بيقلب الدقايق والثواني في جملة عربية.
- الكعبة في شاشة القبلة: `assets/kaaba.png` رسم نضيف بمحيط ذهبي (مش صورة فوتوغرافية، مفيش أشخاص،
  شغال أوفلاين)، نفس مكان وحجم المكعب القديم، والحلقة لسه تحتها لما تكون في اتجاه القبلة.

## 0.7.5 (build 256)

- ويدجت واحدة: عدّاد الصلاة القادمة بطل، وتحته سطر «هجري · ميلادي · المكان»، وسطر صغير للشيخ والسورة،
  وخمسة أزرار (الشيخ السابق/السورة السابقة/تشغيل-إيقاف/السورة التالية/الشيخ التالي).
  الأزرار بتروح لخدمة التلاوة نفسها (أزرار ميديا)، والشيخ بيتغير بـrewind/fast-forward
  اللي مش ظاهرين في الإشعار. الضغط على الجسم بيفتح التطبيق.
- قسم «التشغيل في الخلفية» في الإعدادات + استثناء البطارية من النظام، وسطر إرشاد لهواوي.
- الكعبة في شاشة القبلة: صورة مرسومة بمحيط ذهبي فاتح بدل المكعب، مع رفع أرضية الشفافية من ٢٠٪ لـ٤٥٪.
- مش متجرّب على جهاز: الويدجت على الهوم سكرين، وأزراره، وحالة سحب التطبيق من قائمة التطبيقات.
