# Third-party fonts

Every font bundled in Baseera is free for commercial use and for bundling inside an app under the
SIL Open Font License 1.1. The full licence texts are in `licenses/`.

| Font | Where | Licence |
| --- | --- | --- |
| Aref Ruqaa (Bold) | `modules/baseera-prayer/android/src/main/res/font/aref_ruqaa_bold.ttf`, fetched for the app preview by `scripts/fetch-fonts.mjs` | `licenses/aref-ruqaa-OFL.txt` |
| Amiri (Bold) | `modules/baseera-prayer/android/src/main/res/font/amiri_bold.ttf`, fetched for the app preview by `scripts/fetch-fonts.mjs` | `licenses/amiri-OFL.txt` |
| Almarai (Regular, Bold) | `modules/baseera-prayer/android/src/main/res/font/` | `licenses/almarai-OFL.txt` |
| Amiri Quran (Regular) | fetched at build time by `scripts/fetch-fonts.mjs` for the Mushaf page | SIL OFL 1.1 |
| IBM Plex Sans Arabic (Regular, SemiBold) | fetched at build time by `scripts/fetch-fonts.mjs` for the app UI | SIL OFL 1.1 |

The widget day-name face is a user choice in the app: Almarai, Aref Ruqaa or Amiri. The three faces
are shipped inside the APK, and the same face is used in the widget preview in Settings.

## Weather data (not a font)
Current conditions come from Open-Meteo (https://open-meteo.com/), CC BY 4.0, no API key. See
`THIRD_PARTY_LICENSES.md` and `LICENSES/Open-Meteo-CC-BY-4.0.txt`.
