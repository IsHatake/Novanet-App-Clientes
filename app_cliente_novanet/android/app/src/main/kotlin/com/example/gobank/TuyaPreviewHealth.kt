package com.prestaditonovanet.novanet

import java.util.concurrent.atomic.AtomicLong

/** Counts decoded frames without copying pixels or sending per-frame events. */
internal class TuyaPreviewHealth(private val started: Long) {
    private val last = AtomicLong(started)
    private val count = AtomicLong(0)
    private val largestGap = AtomicLong(0)
    fun frame(now: Long) {
        val gap = (now - last.getAndSet(now)).coerceAtLeast(0)
        if (count.getAndIncrement() > 0) {
            var old = largestGap.get()
            while (gap > old && !largestGap.compareAndSet(old, gap)) old = largestGap.get()
        }
    }
    fun age(now: Long) = (now - last.get()).coerceAtLeast(0)
    fun stalled(now: Long) = count.get() > 0 && age(now) >= 10_000
    fun shouldReconnect(now: Long) = count.get() > 0 && age(now) >= 20_000
    fun stats(now: Long) = mapOf("frames" to count.get(), "elapsedMs" to now - started,
        "lastFrameAgeMs" to age(now), "maxGapMs" to largestGap.get())
}
