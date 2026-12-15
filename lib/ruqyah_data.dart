/// الرقية الشرعية صوت — مقاطع بصوت القارئ علاء عقل، مستضافة على أرشيف الإنترنت
/// (archive.org) ومتاحة للبث المباشر بدون تسجيل ولا إعلانات.
///
/// الروابط اتأكدت واحدة واحدة وقت الإضافة: كل ملف بيرجع 206 وaudio/mpeg من
/// archive.org/download، فالبث بيشتغل والملف بيتقدّم ويتأخر عادي.
class RuqyahTrack {
  final String id;
  final String title;
  final String sub;
  final String file;
  const RuqyahTrack(this.id, this.title, this.sub, this.file);

  String get url => '$ruqyahBase${Uri.encodeComponent(file)}';
}

const ruqyahBase = 'https://archive.org/download/20240227_20240227_1152/';
const ruqyahReciter = 'علاء عقل';

const ruqyahTracks = <RuqyahTrack>[
  RuqyahTrack(
    'ruqyah_full',
    'الرقية الشرعية كاملة',
    'من الكتاب والسنة · نحو ٣ ساعات وربع',
    '118  الرقية الشرعية ( الصحيحة ) من الكتاب والسنة - راحة نفسية وشفاء بإذن الله  Ruqiah ( Quran + Sunnah ).mp3',
  ),
  RuqyahTrack(
    'ruqyah_kahf',
    'سورة الكهف',
    'كاملة · نحو نصف ساعة',
    '018  سورة الكهف ( كاملة ) القارئ علاء عقل  Surah Al-Kahf ( Full ) by Alaa Aql.mp3',
  ),
  RuqyahTrack(
    'ruqyah_yasin',
    'سورة يس',
    'كاملة · نحو ربع ساعة',
    '009  36  _  سورة يس.mp3',
  ),
];

/// قائمة جاهزة للمشغل: (id، الاسم، الرابط).
List<({String id, String title, String url})> ruqyahQueue() => [
      for (final t in ruqyahTracks) (id: t.id, title: t.title, url: t.url),
    ];
