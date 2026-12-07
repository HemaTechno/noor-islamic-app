# Third-party licences

Baseera bundles only free, redistributable assets. Proprietary fonts and icon packs are never included.

## Fonts
- **Almarai** (Regular / Bold) - SIL Open Font License 1.1. https://fonts.google.com/specimen/Almarai
- **Aref Ruqaa** (Bold) - SIL Open Font License 1.1. https://fonts.google.com/specimen/Aref+Ruqaa
- **Amiri** (Bold) - SIL Open Font License 1.1. https://fonts.google.com/specimen/Amiri
- **Poppins** (Regular / SemiBold) - SIL Open Font License 1.1. https://fonts.google.com/specimen/Poppins
  Used for the numerals on the prayer card. Product Sans is proprietary Google software and is deliberately NOT bundled;
  Poppins is the closest free geometric sans (same circular O, near-identical weight rhythm) and is redistributable.

## Icons
- The prayer card icons (`ic_pray_fajr`, `ic_pray_dhuhr`, `ic_pray_asr`, `ic_pray_maghrib`, `ic_pray_isha`) are original
  vector drawables drawn for Baseera in the Fluent line-icon style (24dp grid, 1.6dp rounded strokes). No icon font or
  paid pack is bundled, so no third-party icon licence applies. If a licensed set (for example Fluent System Icons, MIT)
  is adopted later, its licence text must be added here before shipping.

## Weather data
- **Open-Meteo** (current temperature and weather code) - data under CC BY 4.0, https://open-meteo.com/
  Free endpoint, no API key. Attribution is shown in the app under Settings -> التراخيص:
  "بيانات الطقس: Open-Meteo.com (CC BY 4.0)." The free plan is for non-commercial use only; see
  `LICENSES/Open-Meteo-CC-BY-4.0.txt` for the exact terms and what has to change before any ad or
  subscription ships.
- The weather glyphs (`ic_wx_sun`, `ic_wx_moon`, `ic_wx_cloud`, `ic_wx_partly`, `ic_wx_partly_night`,
  `ic_wx_rain`, `ic_wx_snow`, `ic_wx_thunder`, `ic_wx_fog`) are original vector drawables drawn for
  Baseera in the same style as the prayer icons. No third-party artwork is bundled.
