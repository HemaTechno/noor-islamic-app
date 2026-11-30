# Noor - Islamic mobile app

React Native (Expo, TypeScript). One codebase for iOS (App Store) and Android (Google Play).

## Features
- Prayer times (Egyptian method, auto location, live countdown) using `adhan`
- Quran (all surahs, Uthmani text from alquran.cloud, cached offline after first read)
- Azkar (morning, evening, after prayer, sleep) with counters
- Qibla compass (magnetometer + location)
- Tasbih counter with haptics

## Run
```
npm install
npx expo start
```
Scan the QR with Expo Go.

## Build for the stores
```
npm i -g eas-cli
eas build --platform android   # .aab for Google Play
eas build --platform ios       # needs Apple Developer account
```
Bundle id / package: `com.hematechno.noor` (change in app.json before publishing).

## Roadmap
Adhan notifications, more azkar, Quran audio and bookmarks, Hijri calendar, widgets, Arabic/English toggle.

## Before publishing
Icons are not included yet. Add `assets/icon.png` (1024x1024), `assets/adaptive-icon.png` and a splash image, then reference them in `app.json` (`icon`, `android.adaptiveIcon`, `splash`).
