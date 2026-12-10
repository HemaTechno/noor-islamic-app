/// صور القراء المتاحة، من ويكيميديا كومنز، وكلها بترخيص يسمح بالاستخدام.
/// الترخيص والمصدر لكل صورة مكتوبين في assets/reciters/CREDITS.md.
/// القارئ اللي مفيش له صورة حرّة بيظهر بأيقونة شخص، مش بصورة من عندنا: صورة غلط أو
/// صورة مش من حقنا أسوأ من مفيش صورة.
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
};

/// مسار صورة القارئ، أو null لو مفيش صورة مرخّصة له.
String? reciterPhoto(String reciterId) => reciterPhotos[reciterId];
