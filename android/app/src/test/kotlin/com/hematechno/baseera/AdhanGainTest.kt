package com.hematechno.baseera

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** منطق الجهارة للأذان والإقامة: نفس الحساب للاتنين لأنهم بيمروا على نفس المشغّل. */
class AdhanGainTest {
    @Test
    fun gainFollowsTheLevel() {
        assertEquals(0, AdhanGain.targetGainMb(0f))
        assertEquals(300, AdhanGain.targetGainMb(0.3f))
        assertEquals(800, AdhanGain.targetGainMb(0.8f))
        assertEquals(1000, AdhanGain.targetGainMb(1f))
    }

    @Test
    fun gainIsBounded() {
        assertEquals(0, AdhanGain.targetGainMb(-3f))
        assertEquals(1000, AdhanGain.targetGainMb(9f))
        for (pct in 0..100) {
            val g = AdhanGain.targetGainMb(pct / 100f)
            assertTrue("gain=$g", g in 0..AdhanGain.MAX_MB)
        }
    }

    @Test
    fun unsupportedEnhancerKeepsTheChosenLevel() {
        // الجهاز مش بيدعم المعزّز: المستوى يفضل زي ما هو، مش ١٠٠٪.
        assertEquals(0.3f, AdhanGain.playerVolume(0.3f, enhancerOk = false), 1e-6f)
        assertEquals(0.8f, AdhanGain.playerVolume(0.8f, enhancerOk = false), 1e-6f)
    }

    @Test
    fun zeroStaysSilent() {
        assertEquals(0f, AdhanGain.playerVolume(0f, enhancerOk = false), 1e-6f)
        assertEquals(0f, AdhanGain.playerVolume(0f, enhancerOk = true), 1e-6f)
        assertEquals(0, AdhanGain.targetGainMb(0f))
    }

    @Test
    fun liveChangeAppliesImmediately() {
        // سحب الشريط أثناء الأذان: القيمة الجديدة بتتحسب من نفس الدالة.
        assertEquals(600, AdhanGain.targetGainMb(0.6f))
        assertEquals(0.6f, AdhanGain.playerVolume(0.6f, enhancerOk = true), 1e-6f)
        // والمكتوم بيفضل مكتوم
        assertEquals(0f, AdhanGain.playerVolume(0f, enhancerOk = true), 1e-6f)
    }
}
