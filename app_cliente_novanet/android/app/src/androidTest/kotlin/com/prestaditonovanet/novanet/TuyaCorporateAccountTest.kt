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
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

/** Explicit read-only corporate identity check. Never emits session credentials. */
@RunWith(AndroidJUnit4::class)
class TuyaCorporateAccountTest {
    @Test fun preparesCorporateValidationHome() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        assumeTrue(InstrumentationRegistry.getArguments().getString("prepareCorporateHome") == "true")
        assertTrue("Corporate account must be signed in", ThingHomeSdk.getUserInstance().isLogin)
        assertEquals("we1796848547872be8HW", ThingHomeSdk.getUserInstance().user?.uid)
        assertEquals("sistemasprestadito.tuya@gmail.com", ThingHomeSdk.getUserInstance().user?.email?.lowercase())
        val homes = AtomicReference<List<HomeBean>>(emptyList())
        val failure = AtomicReference<String?>(null)
        val listed = CountDownLatch(1)
        ThingHomeSdk.getHomeManagerInstance().queryHomeList(object : IThingGetHomeListCallback {
            override fun onSuccess(list: MutableList<HomeBean>?) { homes.set(list ?: emptyList()); listed.countDown() }
            override fun onError(code: String?, message: String?) { failure.set(code ?: "HOME_QUERY_FAILED"); listed.countDown() }
        })
        assertTrue("Home query timed out", listed.await(30, TimeUnit.SECONDS))
        assertEquals(null, failure.get())
        val name = "Novanet validacion"
        val home = AtomicReference(homes.get().firstOrNull { it.name == name })
        if (home.get() == null) {
            val created = CountDownLatch(1)
            ThingHomeSdk.getHomeManagerInstance().createHome(name, 0.0, 0.0, "", emptyList(), object : IThingHomeResultCallback {
                override fun onSuccess(value: HomeBean?) { home.set(value); created.countDown() }
                override fun onError(code: String?, message: String?) { failure.set(code ?: "HOME_CREATE_FAILED"); created.countDown() }
            })
            assertTrue("Home creation timed out", created.await(30, TimeUnit.SECONDS))
            assertEquals(null, failure.get())
        }
        assertTrue("Missing corporate home", (home.get()?.homeId ?: 0) > 0)
        instrumentation.sendStatus(0, Bundle().apply { putLong("corporateValidationHomeId", home.get()!!.homeId) })
    }

    @Test fun reportsVerifiedCorporateUid() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        assumeTrue(InstrumentationRegistry.getArguments().getString("corporateIdentity") == "true")
        assertTrue("Sign into the corporate account first", ThingHomeSdk.getUserInstance().isLogin)
        val user = ThingHomeSdk.getUserInstance().user
        assertEquals("Corporate email does not match", "sistemasprestadito.tuya@gmail.com", user?.email?.lowercase())
        assertTrue("Missing UID", !user?.uid.isNullOrBlank())
        instrumentation.sendStatus(0, Bundle().apply {
            putString("corporateUid", user?.uid)
            putString("cloudRegion", user?.domain?.regionCode ?: "unknown")
        })
    }
}
