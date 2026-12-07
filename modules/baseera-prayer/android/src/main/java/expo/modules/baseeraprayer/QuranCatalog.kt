package expo.modules.baseeraprayer

import android.content.Context
import java.io.File

/**
 * The reciter list and the 114 surah names, in Kotlin, so the lock-screen picker can start playback
 * while the app is closed. It mirrors src/quranAudio.ts and the surah names used by the Quran screen.
 */
object QuranCatalog {
  class Reciter(val id: String, val name: String, val base: String, val alt: String)

  val RECITERS: List<Reciter> = listOf(
    Reciter("ar.alafasy", "مشاري راشد العفاسي", "https://cdn.mp3quran.net/audio/mishary-alafasy/r1/", "https://server8.mp3quran.net/mishary-alafasy/"),
    Reciter("ar.abdulbasitmurattal", "عبد الباسط عبد الصمد (مرتّل)", "https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r3/", "https://server8.mp3quran.net/abdulbasit-abdulsamad/"),
    Reciter("ar.abdulbasitmujawwad", "عبد الباسط عبد الصمد (مجوّد)", "https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r1/", "https://server8.mp3quran.net/abdulbasit-abdulsamad/"),
    Reciter("ar.ahmedalajmi", "أحمد بن علي العجمي", "https://cdn.mp3quran.net/audio/ahmad-ajmi/r1/", "https://server8.mp3quran.net/ahmad-ajmi/"),
    Reciter("ar.abdullahbasfar", "عبد الله بصفر", "https://cdn.mp3quran.net/audio/abdullah-basfar/r1/", "https://server8.mp3quran.net/abdullah-basfar/"),
    Reciter("mq.sudais", "عبد الرحمن السديس", "https://cdn.mp3quran.net/audio/abdulrahman-sudais/r1/", "https://server8.mp3quran.net/abdulrahman-sudais/"),
    Reciter("mq.shuraim", "سعود الشريم", "https://cdn.mp3quran.net/audio/saud-shuraim/r1/", "https://server8.mp3quran.net/saud-shuraim/"),
    Reciter("mq.maher", "ماهر المعيقلي", "https://cdn.mp3quran.net/audio/maher-muaiqly/r1/", "https://server8.mp3quran.net/maher-muaiqly/"),
    Reciter("mq.husary", "محمود خليل الحصري", "https://cdn.mp3quran.net/audio/mahmoud-husary/r1/", "https://server8.mp3quran.net/mahmoud-husary/"),
    Reciter("mq.minshawi", "محمد صديق المنشاوي", "https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/", "https://server8.mp3quran.net/muhammad-minshawi/"),
    Reciter("mq.hudhaify", "علي الحذيفي", "https://cdn.mp3quran.net/audio/ali-hudhaifi/r1/", "https://server8.mp3quran.net/ali-hudhaifi/"),
    Reciter("mq.dosari", "ياسر الدوسري", "https://cdn.mp3quran.net/audio/yasser-dosari/r1/", "https://server8.mp3quran.net/yasser-dosari/"),
    Reciter("mq.qatami", "ناصر القطامي", "https://cdn.mp3quran.net/audio/nasser-qatami/r1/", "https://server8.mp3quran.net/nasser-qatami/"),
    Reciter("mq.rifai", "هاني الرفاعي", "https://cdn.mp3quran.net/audio/hani-rifai/r1/", "https://server8.mp3quran.net/hani-rifai/"),
    Reciter("mq.abkar", "إدريس أبكر", "https://cdn.mp3quran.net/audio/idrees-abkar/r1/", "https://server8.mp3quran.net/idrees-abkar/"),
    Reciter("mq.shatri", "أبو بكر الشاطري", "https://cdn.mp3quran.net/audio/abubakr-shatri/r1/", "https://server8.mp3quran.net/abubakr-shatri/"),
    Reciter("mq.luhaidan", "محمد اللحيدان", "https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/", "https://server8.mp3quran.net/muhammad-luhaidan/"),
    Reciter("mq.ayyub", "محمد أيوب", "https://cdn.mp3quran.net/audio/muhammad-ayyub/r1/", "https://server8.mp3quran.net/muhammad-ayyub/"),
    Reciter("mq.jibreel", "محمد جبريل", "https://cdn.mp3quran.net/audio/muhammad-jibreel/r1/", "https://server8.mp3quran.net/muhammad-jibreel/")
  )

  val SURAHS: List<String> = listOf(
    "سُورَةُ ٱلْفَاتِحَةِ",
    "سُورَةُ البَقَرَةِ",
    "سُورَةُ آلِ عِمۡرَانَ",
    "سُورَةُ النِّسَاءِ",
    "سُورَةُ المَائـِدَةِ",
    "سُورَةُ الأَنۡعَامِ",
    "سُورَةُ الأَعۡرَافِ",
    "سُورَةُ الأَنفَالِ",
    "سُورَةُ التَّوۡبَةِ",
    "سُورَةُ يُونُسَ",
    "سُورَةُ هُودٍ",
    "سُورَةُ يُوسُفَ",
    "سُورَةُ الرَّعۡدِ",
    "سُورَةُ إِبۡرَاهِيمَ",
    "سُورَةُ الحِجۡرِ",
    "سُورَةُ النَّحۡلِ",
    "سُورَةُ الإِسۡرَاءِ",
    "سُورَةُ الكَهۡفِ",
    "سُورَةُ مَرۡيَمَ",
    "سُورَةُ طه",
    "سُورَةُ الأَنبِيَاءِ",
    "سُورَةُ الحَجِّ",
    "سُورَةُ المُؤۡمِنُونَ",
    "سُورَةُ النُّورِ",
    "سُورَةُ الفُرۡقَانِ",
    "سُورَةُ الشُّعَرَاءِ",
    "سُورَةُ النَّمۡلِ",
    "سُورَةُ القَصَصِ",
    "سُورَةُ العَنكَبُوتِ",
    "سُورَةُ الرُّومِ",
    "سُورَةُ لُقۡمَانَ",
    "سُورَةُ السَّجۡدَةِ",
    "سُورَةُ الأَحۡزَابِ",
    "سُورَةُ سَبَإٍ",
    "سُورَةُ فَاطِرٍ",
    "سُورَةُ يسٓ",
    "سُورَةُ الصَّافَّاتِ",
    "سُورَةُ صٓ",
    "سُورَةُ الزُّمَرِ",
    "سُورَةُ غَافِرٍ",
    "سُورَةُ فُصِّلَتۡ",
    "سُورَةُ الشُّورَىٰ",
    "سُورَةُ الزُّخۡرُفِ",
    "سُورَةُ الدُّخَانِ",
    "سُورَةُ الجَاثِيَةِ",
    "سُورَةُ الأَحۡقَافِ",
    "سُورَةُ مُحَمَّدٍ",
    "سُورَةُ الفَتۡحِ",
    "سُورَةُ الحُجُرَاتِ",
    "سُورَةُ قٓ",
    "سُورَةُ الذَّارِيَاتِ",
    "سُورَةُ الطُّورِ",
    "سُورَةُ النَّجۡمِ",
    "سُورَةُ القَمَرِ",
    "سُورَةُ الرَّحۡمَٰن",
    "سُورَةُ الوَاقِعَةِ",
    "سُورَةُ الحَدِيدِ",
    "سُورَةُ المُجَادلَةِ",
    "سُورَةُ الحَشۡرِ",
    "سُورَةُ المُمۡتَحنَةِ",
    "سُورَةُ الصَّفِّ",
    "سُورَةُ الجُمُعَةِ",
    "سُورَةُ المُنَافِقُونَ",
    "سُورَةُ التَّغَابُنِ",
    "سُورَةُ الطَّلَاقِ",
    "سُورَةُ التَّحۡرِيمِ",
    "سُورَةُ المُلۡكِ",
    "سُورَةُ القَلَمِ",
    "سُورَةُ الحَاقَّةِ",
    "سُورَةُ المَعَارِجِ",
    "سُورَةُ نُوحٍ",
    "سُورَةُ الجِنِّ",
    "سُورَةُ المُزَّمِّلِ",
    "سُورَةُ المُدَّثِّرِ",
    "سُورَةُ القِيَامَةِ",
    "سُورَةُ الإِنسَانِ",
    "سُورَةُ المُرۡسَلَاتِ",
    "سُورَةُ النَّبَإِ",
    "سُورَةُ النَّازِعَاتِ",
    "سُورَةُ عَبَسَ",
    "سُورَةُ التَّكۡوِيرِ",
    "سُورَةُ الانفِطَارِ",
    "سُورَةُ المُطَفِّفِينَ",
    "سُورَةُ الانشِقَاقِ",
    "سُورَةُ البُرُوجِ",
    "سُورَةُ الطَّارِقِ",
    "سُورَةُ الأَعۡلَىٰ",
    "سُورَةُ الغَاشِيَةِ",
    "سُورَةُ الفَجۡرِ",
    "سُورَةُ البَلَدِ",
    "سُورَةُ الشَّمۡسِ",
    "سُورَةُ اللَّيۡلِ",
    "سُورَةُ الضُّحَىٰ",
    "سُورَةُ الشَّرۡحِ",
    "سُورَةُ التِّينِ",
    "سُورَةُ العَلَقِ",
    "سُورَةُ القَدۡرِ",
    "سُورَةُ البَيِّنَةِ",
    "سُورَةُ الزَّلۡزَلَةِ",
    "سُورَةُ العَادِيَاتِ",
    "سُورَةُ القَارِعَةِ",
    "سُورَةُ التَّكَاثُرِ",
    "سُورَةُ العَصۡرِ",
    "سُورَةُ الهُمَزَةِ",
    "سُورَةُ الفِيلِ",
    "سُورَةُ قُرَيۡشٍ",
    "سُورَةُ المَاعُونِ",
    "سُورَةُ الكَوۡثَرِ",
    "سُورَةُ الكَافِرُونَ",
    "سُورَةُ النَّصۡرِ",
    "سُورَةُ المَسَدِ",
    "سُورَةُ الإِخۡلَاصِ",
    "سُورَةُ الفَلَقِ",
    "سُورَةُ النَّاسِ"
  )

  fun reciter(id: String?): Reciter = RECITERS.firstOrNull { it.id == id } ?: RECITERS[0]

  fun title(n: Int): String = SURAHS.getOrElse(n - 1) { "سورة " + n }

  /** The downloaded file when the surah is saved on the phone, otherwise the streaming URL. */
  fun uri(ctx: Context, reciterId: String, n: Int): String {
    try {
      val f = File(File(ctx.filesDir, "quran-audio"), reciterId + "-" + n + ".mp3")
      if (f.exists() && f.length() > 10000L) return f.absolutePath
    } catch (e: Throwable) {}
    return reciter(reciterId).base + String.format("%03d", n) + ".mp3"
  }

  /** Same surah on the backup host, used for one retry when the main host fails. */
  fun altUri(ctx: Context, reciterId: String, n: Int): String =
    reciter(reciterId).alt + String.format("%03d", n) + ".mp3"

  fun tracks(ctx: Context, reciterId: String): List<QuranMedia.Track> {
    val r = reciter(reciterId)
    val out = ArrayList<QuranMedia.Track>(114)
    for (n in 1..114) out.add(QuranMedia.Track(uri(ctx, r.id, n), title(n), r.name))
    return out
  }
}
