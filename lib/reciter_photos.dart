/// صور القراء المتاحة، من ويكيميديا كومنز، وكلها بترخيص يسمح بالاستخدام.
/// القارئ اللي مفيش له صورة بيظهر بدايرة فيها علامة التطبيق، مش بصورة من عندنا.
const reciterPhotos = <String, String>{
  'ar.alafasy': 'assets/reciters/ar.alafasy.jpg',
  'ar.abdulbasitmurattal': 'assets/reciters/ar.abdulbasitmurattal.jpg',
  'ar.abdulbasitmujawwad': 'assets/reciters/ar.abdulbasitmurattal.jpg',
  'mq.husary': 'assets/reciters/mq.husary.jpg',
  'mq.minshawi': 'assets/reciters/mq.minshawi.jpg',
  'mq.maher': 'assets/reciters/mq.maher.jpg',
  'mq.sudais': 'assets/reciters/mq.sudais.jpg',
};

/// مسار صورة القارئ، أو null لو مفيش صورة مرخّصة له.
String? reciterPhoto(String reciterId) => reciterPhotos[reciterId];
