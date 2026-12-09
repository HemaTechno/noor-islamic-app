import 'package:audioplayers/audioplayers.dart';

import 'audio.dart';
import 'quran_audio.dart';

/// The app's reciters publish whole surahs, so a single ayah comes from everyayah, which
/// carries the same recordings split verse by verse. A reciter with no per-ayah edition
/// falls back to العفاسي, and the sheet says whose voice will be heard.
const _folders = <String, String>{
  'ar.alafasy': 'Alafasy_128kbps',
  'ar.abdulbasitmurattal': 'Abdul_Basit_Murattal_192kbps',
  'ar.abdulbasitmujawwad': 'Abdul_Basit_Mujawwad_128kbps',
  'mq.husary': 'Husary_128kbps',
  'mq.minshawi': 'Minshawy_Murattal_128kbps',
  'mq.maher': 'MaherAlMuaiqly128kbps',
  'ar.abdullahbasfar': 'Abdullah_Basfar_192kbps',
  'mq.sudais': 'Abdurrahmaan_As-Sudais_192kbps',
  'mq.shuraim': 'Saood_ash-Shuraym_128kbps',
  'mq.dosari': 'Yasser_Ad-Dussary_128kbps',
  'mq.qatami': 'Nasser_Alqatami_128kbps',
  'mq.rifai': 'Hani_Rifai_192kbps',
  'mq.shatri': 'Abu_Bakr_Ash-Shaatree_128kbps',
  'mq.ayyub': 'Muhammad_Ayyoub_128kbps',
  'mq.jibreel': 'Muhammad_Jibreel_128kbps',
  'mq.hudhaify': 'Hudhaify_128kbps',
};

class AyahAudio {
  static const fallback = 'ar.alafasy';

  static bool hasOwnVoice(String reciterId) => _folders.containsKey(reciterId);

  static String folderFor(String reciterId) => _folders[reciterId] ?? _folders[fallback]!;

  static String urlFor(String reciterId, int surah, int ayah) =>
      'https://everyayah.com/data/${folderFor(reciterId)}/'
      '${surah.toString().padLeft(3, '0')}${ayah.toString().padLeft(3, '0')}.mp3';

  /// The reciter who will actually be heard for one ayah.
  static String voiceFor(String reciterId) =>
      reciterById(hasOwnVoice(reciterId) ? reciterId : fallback).name;

  /// Plays one ayah. False when the phone could not start it (no network, for one).
  static Future<bool> play(String reciterId, int surah, int ayah) async {
    if (!audioPlugin) return false;
    try {
      await Audio.stop();
      await Audio.player.play(UrlSource(urlFor(reciterId, surah, ayah)));
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() => Audio.stop();
}
