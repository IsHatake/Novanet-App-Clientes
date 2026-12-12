package com.prestaditonovanet.novanet

import android.os.Bundle
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.thingclips.smart.home.sdk.ThingHomeSdk
import com.thingclips.smart.home.sdk.bean.HomeBean
import com.thingclips.smart.home.sdk.callback.IThingGetHomeListCallback
import com.thingclips.smart.home.sdk.callback.IThingHomeResultCallback
import com.thingclips.smart.sdk.api.IResultCallback
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

/** Only the explicitly approved empty validation home and recipient are used.
 * Does not pair, reset, unlink, open a camera or change any device setting. */
@RunWith(AndroidJUnit4::class)
class TuyaSharedHomeTest {
    @Test fun customerUsesCommonMembershipWithoutOwnership() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("verifySharedHome") == "true")
        assertTrue("Sign into the approved personal account first", ThingHomeSdk.getUserInstance().isLogin)
        assertEquals("isaacramos191969@gmail.com", ThingHomeSdk.getUserInstance().user?.email?.lowercase())
        assertEquals("we1795806583866Y7AAs", ThingHomeSdk.getUserInstance().user?.uid)
        val homeId = 155010321L
        val homes = AtomicReference<List<HomeBean>>(emptyList())
        val error = AtomicReference<String?>(null)
        val queried = CountDownLatch(1)
        ThingHomeSdk.getHomeManagerInstance().queryHomeList(object : IThingGetHomeListCallback {
            override fun onSuccess(list: MutableList<HomeBean>?) { homes.set(list ?: emptyList()); queried.countDown() }
            override fun onError(code: String?, message: String?) { error.set(code ?: "HOME_QUERY_FAILED"); queried.countDown() }
        })
        assertTrue(queried.await(30, TimeUnit.SECONDS)); assertNull(error.get())
        val invitation = homes.get().firstOrNull { it.homeId == homeId }
        assertNotNull("Corporate validation home is not visible to the recipient", invitation)
        assertEquals("Customer must be a common member", 0, invitation!!.role)
        if (invitation.homeStatus == 1) {
            val accepted = CountDownLatch(1)
            ThingHomeSdk.getMemberInstance().processInvitation(homeId, true, object : IResultCallback {
                override fun onSuccess() { accepted.countDown() }
                override fun onError(code: String?, message: String?) { error.set(code ?: "INVITATION_FAILED"); accepted.countDown() }
            })
            assertTrue(accepted.await(30, TimeUnit.SECONDS)); assertNull(error.get())
        }
        val result = AtomicReference<HomeBean?>(null)
        val loaded = CountDownLatch(1)
        val home = ThingHomeSdk.newHomeInstance(homeId)
        try {
            home.getHomeDetail(object : IThingHomeResultCallback {
                override fun onSuccess(value: HomeBean?) { result.set(value); loaded.countDown() }
                override fun onError(code: String?, message: String?) { error.set(code ?: "HOME_DETAIL_FAILED"); loaded.countDown() }
            })
            assertTrue(loaded.await(30, TimeUnit.SECONDS)); assertNull(error.get())
            assertNotNull(result.get())
            assertEquals(0, result.get()!!.role)
            assertEquals(2, result.get()!!.homeStatus)
            assertTrue("Validation home must remain empty", result.get()!!.deviceList.isNullOrEmpty())
            InstrumentationRegistry.getInstrumentation().sendStatus(0, Bundle().apply {
                putBoolean("commonMemberVerified", true); putBoolean("homeEmpty", true)
            })
        } finally { home.onDestroy() }
    }
}
