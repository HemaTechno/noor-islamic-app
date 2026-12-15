/// الرقية الشرعية صوت — مقاطع بصوت القارئ علاء عقل، مستضافة على أرشيف الإنترنت
/// (archive.org) ومتاحة للبث المباشر أو للتنزيل للأوفلاين.
///
/// كل رابط هنا اتأكد وقت الإضافة: بيرجع 206 وaudio/mpeg من archive.org/download،
/// فالبث والتقديم والتأخير شغالين.
class RuqyahTrack {
  final String id;
  final String title;
  final String sub;
  final String url;
  const RuqyahTrack(this.id, this.title, this.sub, this.url);
}

const ruqyahReciter = 'علاء عقل';

const ruqyahTracks = <RuqyahTrack>[
  RuqyahTrack(
    'ruqyah_full',
    'الرقية الشرعية كاملة',
    'من الكتاب والسنة · نحو ٣ ساعات وربع',
    'https://archive.org/download/20240227_20240227_1152/118%20%20%D8%A7%D9%84%D8%B1%D9%82%D9%8A%D8%A9%20%D8%A7%D9%84%D8%B4%D8%B1%D8%B9%D9%8A%D8%A9%20%28%20%D8%A7%D9%84%D8%B5%D8%AD%D9%8A%D8%AD%D8%A9%20%29%20%D9%85%D9%86%20%D8%A7%D9%84%D9%83%D8%AA%D8%A7%D8%A8%20%D9%88%D8%A7%D9%84%D8%B3%D9%86%D8%A9%20-%20%D8%B1%D8%A7%D8%AD%D8%A9%20%D9%86%D9%81%D8%B3%D9%8A%D8%A9%20%D9%88%D8%B4%D9%81%D8%A7%D8%A1%20%D8%A8%D8%A5%D8%B0%D9%86%20%D8%A7%D9%84%D9%84%D9%87%20%20Ruqiah%20%28%20Quran%20%2B%20Sunnah%20%29.mp3',
  ),
  RuqyahTrack(
    'ruqyah_kahf',
    'سورة الكهف',
    'كاملة · نحو نصف ساعة',
    'https://archive.org/download/20240227_20240227_1152/018%20%20%D8%B3%D9%88%D8%B1%D8%A9%20%D8%A7%D9%84%D9%83%D9%87%D9%81%20%28%20%D9%83%D8%A7%D9%85%D9%84%D8%A9%20%29%20%D8%A7%D9%84%D9%82%D8%A7%D8%B1%D8%A6%20%D8%B9%D9%84%D8%A7%D8%A1%20%D8%B9%D9%82%D9%84%20%20Surah%20Al-Kahf%20%28%20Full%20%29%20by%20Alaa%20Aql.mp3',
  ),
  RuqyahTrack(
    'ruqyah_yasin',
    'سورة يس',
    'كاملة · نحو ربع ساعة',
    'https://archive.org/download/20240227_20240227_1152/009%20%2036%20%20_%20%20%D8%B3%D9%88%D8%B1%D8%A9%20%D9%8A%D8%B3.mp3',
  ),
  RuqyahTrack(
    'ruqyah_baqarah',
    'سورة البقرة',
    'رقية للبيت · نحو ٤ ساعات',
    'https://archive.org/download/surah-al-baqarah-mp-3-160-k/%D8%B3%D9%88%D8%B1%D8%A9%20%D8%A7%D9%84%D8%A8%D9%82%D8%B1%D8%A9%20%D9%83%D8%A7%D9%85%D9%84%D8%A9_%20%D8%B1%D9%82%D9%8A%D8%A9%20%D9%84%D9%84%D8%A8%D9%8A%D8%AA_%20%D9%88%D8%B9%D9%84%D8%A7%D8%AC%20%D9%84%D9%84%D8%B3%D8%AD%D8%B1%20_%20%D8%A7%D9%84%D9%82%D8%A7%D8%B1%D8%A6%20%D8%B9%D9%84%D8%A7%D8%A1%20%D8%B9%D9%82%D9%84%20-%20Surah%20Al%20Baqarah%28MP3_160K%29.mp3',
  ),
  RuqyahTrack(
    'ruqyah_doaa',
    'الدعاء الجامع',
    'أدعية خاشعة · نحو ساعة',
    'https://archive.org/download/amazing-doaa-by-alaa-aql-mp-3-160-k/%D8%A7%D9%84%D8%AF%D8%B9%D8%A7%D8%A1%20%D8%A7%D9%84%D8%AC%D8%A7%D9%85%D8%B9%20%D9%85%D8%B9%20%D8%A3%D8%AF%D8%B9%D9%8A%D8%A9%20%D8%AE%D8%A7%D8%B4%D8%B9%D8%A9%20%D8%AA%D9%87%D8%AA%D8%B2%20%D9%84%D9%87%D8%A7%20%D8%A7%D9%84%D9%82%D9%84%D9%88%D8%A8%20%D9%84%D9%84%D9%82%D8%A7%D8%B1%D8%A6%20%D8%B9%D9%84%D8%A7%D8%A1%20%D8%B9%D9%82%D9%84%20_%20Amazing%20Doaa%20by%20Alaa%20Aql%28MP3_160K%29.mp3',
  ),
  RuqyahTrack(
    'ruqyah_four',
    'يس والواقعة والرحمن والملك',
    'تلاوة خاشعة · نحو ٤٠ دقيقة',
    'https://archive.org/download/mp-3-160-k_20230905_1307/%D8%B3%D9%88%D8%B1%D8%A9%20%D9%8A%D8%B3%20%D9%88%D8%A7%D9%84%D9%88%D8%A7%D9%82%D8%B9%D8%A9%20%D9%88%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%88%D8%A7%D9%84%D9%85%D9%84%D9%83%20-%20%D8%A7%D9%84%D9%82%D8%A7%D8%B1%D8%A6%20%D8%B9%D9%84%D8%A7%D8%A1%20%D8%B9%D9%82%D9%84%20-%20%D8%AA%D9%84%D8%A7%D9%88%D8%A9%20%D8%AE%D8%A7%D8%B4%D8%B9%D8%A9%28MP3_160K%29.mp3',
  ),
];
