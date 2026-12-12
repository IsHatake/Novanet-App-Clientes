package com.prestaditonovanet.novanet

import org.junit.Assert.*
import org.junit.Test

class TuyaPreviewHealthTest {
    @Test fun framesResetTheStallTimerAndKeepTheLargestGap() {
        val health = TuyaPreviewHealth(0)
        assertFalse(health.shouldReconnect(30_000)) // Startup has its own timeout.
        health.frame(100); health.frame(200)
        assertFalse(health.stalled(10_000))
        assertTrue(health.stalled(10_201))
        assertTrue(health.shouldReconnect(20_200))
        health.frame(20_201)
        assertFalse(health.shouldReconnect(20_202))
        assertEquals(3L, health.stats(20_202)["frames"])
        assertEquals(20_001L, health.stats(20_202)["maxGapMs"])
    }
}
