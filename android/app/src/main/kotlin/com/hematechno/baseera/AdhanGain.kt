package com.hematechno.baseera

/**
 * حساب الجهارة للأذان والإقامة، منفصل عن الخدمة عشان يتختبر من غير جهاز.
 *
 * القاعدة: مستوى المستخدم هو اللي بيحدد كل حاجة. المعزّز (LoudnessEnhancer) بيزوّد فوقه،
 * ولو الجهاز مش بيدعمه بنسيب المستوى زي ما هو — ممنوع نرفعه لأقصى حاجة من نفسنا.
 */
object AdhanGain {
    /** أقصى زيادة: ١٠ ديشبل عند ١٠٠٪. */
    const val MAX_MB = 1000

    /** زيادة المعزّز بالمللي-ديسيبل، مربوطة بمستوى المستخدم. */
    fun targetGainMb(level: Float): Int = (level.coerceIn(0f, 1f) * MAX_MB).toInt()

    /**
     * مستوى المشغّل. نفس القيمة سواء المعزّز اشتغل أو لأ: ٠٪ = سكوت، ٣٠٪ = ٣٠٪،
     * ١٠٠٪ = ١٠٠٪. المعزّز بيزوّد الجهارة فوق المستوى ده، مش بيغيّره.
     */
    fun playerVolume(level: Float, enhancerOk: Boolean): Float {
        val v = level.coerceIn(0f, 1f)
        return if (enhancerOk) v else v
    }
}
