/// صور القراء المتاحة: تلاتاشر من ويكيميديا كومنز بترخيص حر، وستة من صفحة كل قارئ
/// على ar.assabile.com بطلب صاحب التطبيق — مش بترخيص حر، ومصدر كل صورة في
/// assets/reciters/CREDITS.md.
/// الترخيص والمصدر لكل صورة مكتوبين في assets/reciters/CREDITS.md.
/// القارئ اللي مفيش له صورة بيظهر بأيقونة شخص، مش بصورة من عندنا.
const reciterPhotos = <String, String>{
  'ar.alafasy': 'assets/reciters/ar.alafasy.jpg',
  'ar.abdulbasitmurattal': 'assets/reciters/ar.abdulbasitmurattal.jpg',
  'ar.abdulbasitmujawwad': 'assets/reciters/ar.abdulbasitmurattal.jpg',
  'mq.husary': 'assets/reciters/mq.husary.jpg',
  'mq.minshawi': 'assets/reciters/mq.minshawi.jpg',
  'mq.maher': 'assets/reciters/mq.maher.jpg',
  'mq.sudais': 'assets/reciters/mq.sudais.jpg',
  'ar.ahmedalajmi': 'assets/reciters/ar.ahmedalajmi.jpg',
  'mq.shuraim': 'assets/reciters/mq.shuraim.jpg',
  'mq.dosari': 'assets/reciters/mq.dosari.jpg',
  'mq.qatami': 'assets/reciters/mq.qatami.jpg',
  'mq.jibreel': 'assets/reciters/mq.jibreel.jpg',
  'mq.hudhaify': 'assets/reciters/mq.hudhaify.jpg',
  'ar.abdullahbasfar': 'assets/reciters/ar.abdullahbasfar.jpg',
  'mq.rifai': 'assets/reciters/mq.rifai.jpg',
  'mq.shatri': 'assets/reciters/mq.shatri.jpg',
  'mq.ayyub': 'assets/reciters/mq.ayyub.jpg',
  'mq.abkar': 'assets/reciters/mq.abkar.jpg',
  'mq.luhaidan': 'assets/reciters/mq.luhaidan.jpg',
};

/// مسار صورة القارئ، أو null لو مفيش صورة مرخّصة له.
String? reciterPhoto(String reciterId) => reciterPhotos[reciterId];
