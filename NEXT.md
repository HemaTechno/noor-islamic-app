# بصيرة — state (last updated 9 Dec, 3:20 PM EET)

## Shipped
- **0.8.0** (`flutter-0.8.0`, commit fd91d4e, release 475457315, asset 856133048, 79,967,266 bytes): standing prayer notification with the iqama countdown, the adhan really armed (AdhanAlarm.arm in refreshAll — 0.7.9 shipped with a silent adhan), Chronometer widget counters, the widget in the home card's order, the player widget banner/progress/±30s, ayah hit test by painted boxes, reciter picker on the ayah menu, tinted logo on the cards and widgets, our monochrome media-notification icons, and the sunnah streak separated from the fard one.
- **0.7.9 was deleted** (release, asset and tag): it shipped with a silent adhan and a frozen widget counter because a scripted edit silently failed. Never trust an edit: read the file back before building.
- **0.7.9** (`flutter-0.7.9`, commit d097b57, release 475391479, asset 855948406, 80,009,162 bytes, cert 11d38b2c…): widget counters Latin Chronometer in all three styles, Hijri day turns at maghrib everywhere (widget, app icon, home, Hijri card), the adhan plays from the app's own MediaPlayer service with a 0-100 level, 2.2s fade-in, preview and stop (silent notification channel; falls back to the old sounded channel if the service cannot start), and the player widget has a banner, a live progress line, elapsed/total and ±30s steps. `/tmp/repo2` is at 0.7.9 now.
- **0.7.8** (`flutter-0.7.8`, +259, cert 11d38b2c…, release 475136214, asset 855245539): cards resized to 2.18:1, Hijri card first, «مضى ١٧٦ يوم» back under the bar, lower-left arcs off the Hijri card, dim moons lifted.
- /tmp/repo2 (push repo) is at 0.7.8. Do not re-release.

## His standing order
**Everything in one release.** No partial pushes, no link to him until it all lands. `/tmp/bf` is NOT a git repo; sync to `/tmp/repo2` and bump only at release time.

## Done in /tmp/bf (unpushed)
1. **Iqama**: scheduled at adhan + `iqamaMins[k]` (ids 900+), channels `iqama_tone`/`iqama_sound`/`iqama_silent`. His recording is the default (`assets/sounds/iqama_tone.mp3` + `res/raw/iqama_tone.mp3`, 18.7s, keep full length); `iqama_1.mp3` stays as the alternative behind `settings.iqamaTone`.
2. **Permissions**: `Notify.notificationsAllowed()/exactAllowed()` (+ `notifTestOk`/`exactTestOk`), `lib/perm_sheet.dart` asks one at a time only when missing, Settings has «الأذونات» with three rows + «إصلاح» (`_permRow`).
3. **Gate**: `lib/screens/perm_gate.dart` (guide → gate → tabs, dock hidden, progress bar, step counter, checklist, safe area). Wired in `main.dart` (`_permOk`, `gated`).
4. **Full-screen adhan**: `lib/screens/adhan_screen.dart` (name, time, real-duration progress bar + remaining, «إيقاف الصوت» → `Notify.cancel(id)`, «أو أي زر من أزرار الصوت»). `fullScreenIntent: true`, manifest `USE_FULL_SCREEN_INTENT` + `showWhenLocked`/`turnScreenOn`, `Notify.launchedByAlarm()` opens it.
5. **Volume-button stop**: `MainActivity.dispatchKeyEvent` swallows VOLUME_UP/DOWN while `com.hematechno.baseera/adhan` says the screen is showing, calls back `stopped`. Limit: only while our screen is in front.
6. **Version string**: `appVersion`/`appBuild` were stuck at 0.7.5/256 → now 0.7.8/259; `test/version_test.dart` guards it. Bump both with every release.
7. **Share button**: padding 20/13, gap 10, icon 16, text 13.5, radius 15; carousel slot `kHijriCardH + 64`.
8. **Prayer rows**: future → muted clock, passed & unlogged → 5px faint dot; countdown drops the zero hours («٤٥:١٢» not «٠٠:٤٥»). `HomeRing.left` uses `d.now` so the screen has one clock. `test/clock_consistency_test.dart` + `goldens/25_clock_consistency.png` lock it in. (The "wrong next prayer" scare was my misread: Asr is ٢:٣٦ م.)
9. **ﷺ**: `salawat()` in `lib/util.dart` replaces U+FDFA with «صلى\u00a0الله\u00a0عليه\u00a0وسلم» (NBSP, never splits); applied in `lib/daily.dart`.
10. **Status-bar scrim**: 28dp gradient in `lib/screens/prayer.dart` over the scroll so the ring fades instead of being cut. A taller one dimmed the header — do not grow it.
11. **Island**: native `Island.kt` + `IslandReceiver.kt` + `res/layout/island.xml` (+ `island_bg`, `island_dot`). High-importance silent channel `dhikr_island`, RemoteViews pill, inexact repeating alarm, phrases alternate per fire, re-armed on launch. Dart: `lib/island.dart`, Settings «الأذكار فوق الشاشة» (`islandOn` default **false**, `islandMin` 30). Do not add 5-second updates (his call: static, changes per fire).
12. **Sunnah**: `lib/sunnah_card.dart` (8 rows: fajr 2, dhuhr before 4 / after 2, maghrib 2, isha 2, witr 3, duha 2, tahajjud 2), keys `sun-…` in the same done map, no lock and no confirm dialog, card on the home column.
13. **Wird empty state**: «ولا صفحة» instead of «٠ / ٦», «لسه ما بدأتش» in both stat boxes. Counters verified by `test/wird_test.dart` (add, undo, persist, never negative, streak follows target).
14. **Quran panel**: `androidNotificationOngoing: false` + `androidStopForegroundOnPause: false` so the panel survives pause (audio_service forbids ongoing with stopOnPause false). Swipable instead of pinned — his call.

All tests green: 46 passing (goldens + clock, wird, streak letters, app icon, backup, gate/adhan/island/sunnah shots).

Caveat: `test/perm_gate_shot_test.dart` «شاشة الأذان» golden failed once under the full parallel run and passed on rerun and standalone. Flaky under load, not a layout change — check it before a release build.

## In the tree after 0.7.9 (not released)
1. **Standing notification** (`Notify.status`, id 800, channel `status_next`): the next prayer and its time with a ticking countdown, and between the adhan and the iqama it becomes «صلاة X · الإقامة HH:MM» counting to the iqama. `iqamaWindow()` in `lib/prayer.dart` decides which one (tested in `test/status_notif_test.dart`). It re-posts itself after `cancelAll` in `reschedule`. The setting `statusNotif` existed since before with nothing behind it — that was his bug.
2. **Logo** `assets/logo.png` (the app's own file) at 26dp / 0.65 opacity on the Hijri card and the Ramadan banner; on the widgets as `res/drawable/logo.png` — corner ImageView `w_logo` in `widget_now`/`widget_now_tiles`, and drawn into `cardBitmap()` for prayer/all/quran.
3. **Ayah hit test by painted boxes** (`_hitAyah` in `lib/screens/quran.dart`): the character offset used to land on the neighbour at boundaries and on the rosette; now the finger must be inside the ayah's own painted box (or within 12px of it). No more `orElse: last`.
4. **Reciter picker on the ayah menu**: `lib/reciter_picker.dart` (shared with the surah player), a footer row on the menu card showing the voice, persisted to `quran-reciter`.

## Next
- **App icon: shapes, colours, occasion art** (he asked 5:02 PM, deferred by his own choice). Needs one activity-alias + a static mipmap set per variant (e.g. 3 shapes x 6 colours + lantern/sheep/kahk), a picker screen, and a warning that some launchers (Xiaomi, Samsung, older ones) refresh late or not at all.
- **Widget rework, remaining**: shared tree for both styles and every size, artwork on all of them, surah/reciter picker from the widget.
- **Widget rework**: native RemoteViews `Chronometer` countdown (`setChronometer` base = `SystemClock.elapsedRealtime() + remaining`, `setChronometerCountDown(true)`), re-arm on boot/time change, h:mm:ss, one shared tree for both styles and every size, artwork on all of them, surah/reciter picker from the widget. Needs a real launcher; cannot be verified here.
- **Mushaf**: real 15-line Madani page. No page/line data in the repo — generate the asset from quran.com word/line data, draw exact lines, page number stated plainly, peek + fade at the edges.
- **Wird range**: per the group's goal type (khatma → surah to surah, juz → juz to juz, pages → page to page); each member sets their range inside the group range; the group sees who has not set one.
- **App icon**: already built (`lib/app_icon.dart`, 4 activity-aliases in the manifest, `assets/icons/icon_{default,ramadan,fitr,adha}.png`, auto-switch by Hijri month, `syncAppIcon` in `main.dart`, Settings picker) and `test/app_icon_test.dart` covers it.
- **Data backup**: already built (`lib/backup.dart`: encrypted with a user passphrase via `cryptography`, `file_picker` + `share_plus`, Settings «النسخة الاحتياطية», `test/backup_test.dart`).
- Weekday letters: the map is right (`test/streak_letters_test.dart` proves خ ج س ح ن ث ر). «ح» alone at small size reads like «ج»; offer a bigger glyph or «أحد» if he wants.


## QA pass (main's checklist, 9 Dec)
- **Contrast**: only the `light` palette failed (muted 4.17, gold 4.15, primary 3.41 on bg). Deepened to `#8A5F00` / `#0E7A5A` and muted alpha 0x99→0xB3; now 4.70 / 4.99 / 5.72. `test/contrast_test.dart` fails if any of the eight palettes drops under 4.5 on text/muted/gold/primary over bg and card.
- **Touch targets** now 44dp (visual size unchanged, `HitTestBehavior.opaque` + a 44 box): `widgets.dart` stepper btn 34, `dhikr_audio` volume + `_stepBtn` 34, `qibla` `_calBtn` 36, `wird` copy-code 34, `daily` share 30, `quran_audio_view` prev/next chevrons 20, `hadith` clear-search 16, `salawat`/`tasbih` target pills 40→44.
- **Emoji as icon**: one, «تم ✓» in `screens/azkar.dart` → «تم».
- **Visible labels**: `wird` `_field` now draws the name above the box (group name / your name / group code), `hadith` search box has «البحث» above it, backup password dialog has «باسورد النسخة» + «تأكيد الباسورد», city dialog has «اسم المكان».
- **Reduce motion**: `reduceMotion(context)` in `lib/motion.dart` (MediaQuery.disableAnimations). Loading ring and splash stop spinning, tab AnimatedSwitcher / carousel dot / Quran page moves become instant, the completion flash in `RingCounter` and salawat is skipped.
- **Back**: `PopScope` in `main.dart`; back on a sub-tab returns to الصلوات, back there exits, guide and permission gate cannot be skipped with back.
- **Zero as a dot**: tasbih totals read «ولا مرة» / «ولا جولة» / «لسه ما بدأتش» (Arabic-Indic ٠ is a dot).

46 tests green. Verified by eye: hadith search label (4g_hadith_list), tasbih pills and empty states, settings screens. NOT verified by eye: the two settings dialogs and the wird create-group card (the test taps did not open the dialogs). Not tested on a device.


## Ayah menu (new, 9 Dec)
- Hold an ayah on the mushaf page: `lib/ayah_menu.dart` draws the floating card above the selection (app glass + gold, tail pointing at the ayah), a gold wash on the ayah itself, closes on any outside tap. Actions: «اقرأها» and «تفسير».
- Placement, after main's pixel report: the card was opaque and above the text, but its bottom edge landed inside the line above and sliced the letters, and the tail (a `CustomPaint` stretched to the card width) sat over the glyphs. Fixed by taking `BoxHeightStyle.max` boxes, clearing one whole line (`gap: lineH - 7`) and wrapping the tail in a fixed 14x7 `SizedBox`. `menuPlacement()` is now a pure function with `test/ayah_menu_test.dart` covering above/below/edge clamping.
- Hit testing: `_MushafPage` is now stateful; each block of spans has a `GlobalKey`, `RenderParagraph.getPositionForOffset` finds the ayah under the finger, `getBoxesForSelection` gives its on-screen rect. `_AyahRange` keeps per-block ayah offsets (header blocks carry an empty range so indexes stay aligned).
- «اقرأها»: `lib/ayah_audio.dart`. The app's reciters publish whole surahs, so one ayah comes from everyayah (same recordings, split per verse). 16 of 19 reciters mapped; العجمي / اللحيدان / أبكر fall back to العفاسي and a snackbar says whose voice it is. Needs network for the first play of an ayah.
- «تفسير»: `lib/ayah_sheet.dart` + `lib/tafsir.dart` + `assets/tafsir.json`. **التفسير الميسر** (main's pick), 6236 ayahs, 2.73 MB, one file that names its own source; the code never knows the edition, so swapping it is replacing the file.
- **Open item before any store publish**: ask مجمع الملك فهد in writing for permission to redistribute; if no reply, swap the file. Recorded here on purpose.
- Note: the Muyassar edition puts the surah's intro («تسمية السورة، من مقاصد السورة») with ayah 1 of each surah. That is the edition's own arrangement, not an edit.
- Goldens: `qa_ayah_menu.png`, `qa_ayah_tafsir.png` in `test/golden_test.dart` («منيو الآية»), with `Tafsir.load()` inside `runAsync`.
- The adhan-screen golden was flaky because the screen read `DateTime.now()`; it now uses `clockNow()` and its test pins `testNow`. Three full runs green (46 tests).

## Widget rework (in progress, 9 Dec)
His own words behind it (recovered from the transcript): «عاوز كل اشكال و مقاسات الويدجت تكون فخمه» — every shape and every registered size designed for that size (2x2, 4x1, 4x2, the big cards), nothing squeezed; transparent background option; adaptive text colour over the wallpaper; every element switchable and colourable.

**Done this run (Kotlin compiles, Dart tests green, NOT seen on a device):**
- The prayer widget's countdown is now a native `Chronometer`: `widget_prayer.xml` / `_amiri` / `_ruqaa` carry `w_next_in` as a Chronometer, and `buildPrayer` sets `setChronometerCountDown` + `setChronometer(base = elapsedRealtime + left)` from `nextAt`. It ticks every second with no app process and no 5-minute refresh.
- `widget_bridge.dart` now sends `nextAt` (exact epoch ms), `timesMs` (today's five with the app's own labels) and `timesTomorrow` (same for tomorrow, passed from `prayer.dart` which already computes it).
- `WidgetData.nextNow()` picks the next prayer from those instants, so the widget rolls over to the next prayer and to tomorrow's fajr with the app closed.
- `WidgetTick` + `WidgetTickReceiver`: one exact alarm (inexact fallback) at the next prayer, and a re-arm on BOOT_COMPLETED / MY_PACKAGE_REPLACED / TIME_SET / TIMEZONE_CHANGED. Manifest entry added.

**Decision waiting on him (do not silently settle):** a native `Chronometer` always draws Latin digits (0-9). The prayer card's countdown line now ticks live in Latin digits while everything else on the card is Arabic-Indic. The two hero countdowns (`w_now_count`, `w_t_count`, «٠١:٠٩» in Arabic digits) were left alone because switching them changes the card's look, and that is his call. The alternatives are: (a) live ticking with Latin digits, (b) keep Arabic digits and refresh the widget every minute through an alarm (battery cost, and `cardBitmap` redraws each time).

**Still to do:**
1. The other widget styles (all / quran / now / now-tiles) still show the old static countdown text — decide which get the Chronometer.
2. One shared tree for both styles and every size instead of five layouts × three fonts.
3. Artwork on all of them (the quran widget has none yet).
4. Surah / reciter picker from the widget itself.
5. Render proof: the Dart previews (`17_`, `18_`, `8f_` goldens) draw the widget in Flutter and do NOT reflect the native XML, so the Chronometer has no render — say so plainly.
## Rules still in force
- One release with everything; no partial pushes; no link to him until it all lands.
- `main` is read-only source material. Never attach the APK (link only). No store publish.
- No Android device here: say what changed in code and what he should look at on his phone, never "tested".
- Report to main in short plain Egyptian Arabic with the caveats.
