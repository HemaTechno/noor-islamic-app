# بصيرة (Baseera) - Islamic mobile app

React Native (Expo, TypeScript). One codebase for Android and iOS.

## Features
- Prayer times (Egyptian method, GPS, Hijri date, live countdown), all offline
- Prayer alerts with adhan sound (4 muezzin recordings to choose from, with preview)
- Status-bar notification with the next prayer
- Android home-screen widget (next prayer and the 5 times)
- Full Quran bundled in the app (works with no internet), reading bookmark
- Azkar with counters, Qibla compass, Tasbih
- Liquid glass design

## Build the APK (no computer needed)
GitHub > Actions > "Build Android APK" > Run workflow. The APK is published under Releases (apk-latest).
Icons, Quran text and adhan sounds are generated/downloaded by `scripts/` during the build.

## Run locally
```
npm install
node scripts/make-icons.mjs && node scripts/fetch-quran.mjs && node scripts/fetch-sounds.mjs
npx expo start
```
(The widget and notification sounds need a real build, not Expo Go.)

## Adhan audio credits (Wikimedia Commons)
- adhan 1: Aishatu98, CC0
- adhan 2: Adam-synagda, CC0
- adhan 3: Andrewler, CC BY-SA 4.0
- adhan 4: Aaqib Azeez (uploaded by Atcovi), CC BY-SA 4.0

## Font licences
The app bundles Almarai, Aref Ruqaa and Amiri (SIL Open Font License 1.1) for the widget day-name face,
which is a user choice in Settings. Full texts are in `licenses/`, summary in `THIRD-PARTY-LICENSES.md`.

## Before the stores
Needs a signed release build (EAS or your own keystore), store listing, privacy policy. Package: com.hematechno.baseera.
