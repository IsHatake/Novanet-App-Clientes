package com.prestaditonovanet.novanet

import android.os.Bundle
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

/** Read-only Wi-Fi discovery. Does not connect, change permissions or pair devices. */
@RunWith(AndroidJUnit4::class)
class TuyaWifiScannerTest {
    @Test fun discoveryCompletesWithoutReturningNetworkIdentifiersToTheTestLog() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val scanner = TuyaWifiScanner(instrumentation.targetContext)
        val completed = CountDownLatch(1)
        var result: Map<String, Any?>? = null
        var error: String? = null
        val activity = ActivityScenario.launch(MainActivity::class.java)
        instrumentation.runOnMainSync {
            scanner.scan { value, code, _ -> result = value; error = code; completed.countDown() }
        }
        try {
            assertTrue("Wi-Fi discovery must finish within its timeout", completed.await(12, TimeUnit.SECONDS))
            val payload = result
            if (payload == null) {
                assertTrue("Expected a useful permission/settings error", error in setOf("WIFI_PERMISSION", "WIFI_LOCATION_DISABLED", "WIFI_DISABLED"))
                instrumentation.sendStatus(0, Bundle().apply { putString("wifiDiscoveryPrerequisite", error) })
            } else {
                assertNull(error)
                assertTrue(payload["cached"] is Boolean)
                val networks = payload["networks"] as List<*>
                val names = mutableSetOf<String>()
                networks.forEach { entry ->
                    val network = entry as Map<*, *>
                    assertEquals(setOf("ssid", "signal", "connected", "secured"), network.keys)
                    assertTrue((network["ssid"] as String).isNotBlank())
                    assertTrue("Duplicate SSID", names.add(network["ssid"] as String))
                    assertTrue(network["connected"] is Boolean)
                    assertTrue(network["secured"] is Boolean)
                    assertTrue((network["signal"] as Int) in 0..3)
                }
                instrumentation.sendStatus(0, Bundle().apply {
                    putBoolean("wifiDiscoveryCompleted", true)
                    putInt("networkCount", networks.size)
                    putBoolean("cached", payload["cached"] == true)
                })
            }
        } finally {
            instrumentation.runOnMainSync { scanner.dispose() }
            activity.close()
        }
    }
}
