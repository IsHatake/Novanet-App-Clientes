package com.prestaditonovanet.novanet

import android.os.Bundle
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.thingclips.smart.home.sdk.ThingHomeSdk
import com.thingclips.smart.home.sdk.bean.HomeBean
import com.thingclips.smart.home.sdk.callback.IThingGetHomeListCallback
import com.thingclips.smart.home.sdk.callback.IThingHomeResultCallback
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

/** Explicit, read-only check of the signed-in app's Cloud region and device IDs.
 * Does not pair/unpair devices, open video, or expose session credentials.
 */
@RunWith(AndroidJUnit4::class)
class TuyaCloudLinkTest {
    @Test
    fun reportsRegionAndLinkedDevices() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        assumeTrue(InstrumentationRegistry.getArguments().getString("cloudLink") == "true")
        assertTrue("Sign into Hogar inteligente first", ThingHomeSdk.getUserInstance().isLogin)
        val region = ThingHomeSdk.getUserInstance().user?.domain?.regionCode ?: "unknown"
        val homes = AtomicReference<List<HomeBean>>(emptyList())
        val failure = AtomicReference<String?>(null)
        val queried = CountDownLatch(1)
        ThingHomeSdk.getHomeManagerInstance().queryHomeList(object : IThingGetHomeListCallback {
            override fun onSuccess(list: MutableList<HomeBean>?) {
                homes.set(list ?: emptyList()); queried.countDown()
            }
            override fun onError(code: String?, message: String?) {
                failure.set("Home query: $code"); queried.countDown()
            }
        })
        assertTrue("Home query timed out", queried.await(30, TimeUnit.SECONDS))
        assertNull(failure.get())
        val devices = mutableSetOf<String>()
        for (home in homes.get()) {
            val done = CountDownLatch(1)
            val instance = ThingHomeSdk.newHomeInstance(home.homeId)
            instance.getHomeDetail(object : IThingHomeResultCallback {
                override fun onSuccess(bean: HomeBean?) {
                    for (device in bean?.deviceList ?: emptyList()) {
                        devices.add("owned:${device.devId}:${device.productId}")
                    }
                    for (device in bean?.sharedDeviceList ?: emptyList()) {
                        devices.add("shared:${device.devId}:${device.productId}")
                    }
                    done.countDown()
                }
                override fun onError(code: String?, message: String?) {
                    failure.set("Device query: $code"); done.countDown()
                }
            })
            try {
                assertTrue("Device query timed out", done.await(30, TimeUnit.SECONDS))
                assertNull(failure.get())
            } finally { instance.onDestroy() }
        }
        instrumentation.sendStatus(0, Bundle().apply {
            putString("cloudRegion", region)
            putInt("homeCount", homes.get().size)
            putString("linkedDevices", devices.joinToString(","))
        })
        assertTrue("No linked devices in the signed-in account", devices.isNotEmpty())
    }
}
