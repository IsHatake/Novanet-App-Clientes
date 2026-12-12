package com.prestaditonovanet.novanet

import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.thingclips.smart.home.sdk.ThingHomeSdk
import org.junit.Assert.assertTrue
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertSame
import com.thingclips.smart.api.MicroContext
import com.thingclips.smart.call.module.api.bean.ThingCall
import com.thingclips.smart.call.module.api.ui.ICallInterfaceProvider
import com.thingclips.smart.android.camera.sdk.ThingIPCSdk
import com.thingclips.smart.camera.middleware.widget.ThingCameraView
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class TuyaStartupTest {
    @Test
    fun userStorageSurvivesActivityCreationAndRecreation() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val app = instrumentation.targetContext.applicationContext as NovanetApplication
        assertTrue("Local Tuya credentials are required for this device test", app.tuyaConfigured)
        assertTrue("SDK context must exist before the first Activity", app.tuyaInitialized)
        assertSame("Call framework must receive Application before any Activity", app, MicroContext.getApplication())

        // Exercise the same registration path as Videollamar, without calling
        // a person or starting capture. It used to throw "Must call onCreate".
        instrumentation.runOnMainSync {
            val service = ThingIPCSdk.getVideoCall()
            assertNotNull(service)
            service!!.registerCallModuleProvider("screen_ipc", object : ICallInterfaceProvider {
                override fun launchUI(call: ThingCall) { }
            })
            try {
                service.registerMessageHandler()
                service.canLaunchCall()
            } finally { service.unRegisterMessageHandler() }
        }

        // This is the actual SDK, not a mocked Flutter channel. The previous
        // deferred init crashed its user singleton in Optimus.onActivityCreated.
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            scenario.onActivity {
                app.initializeTuya()
                ThingHomeSdk.getUserInstance().isLogin
                ThingHomeSdk.getUserInstance().user
                assertNotNull("IPC module must load with the initialized SDK context", ThingIPCSdk.getCameraInstance())
                // Load the renderer without opening a real camera or microphone.
                ThingCameraView(it).onPause()
            }
            scenario.recreate()
            scenario.onActivity {
                assertTrue(app.tuyaInitialized)
                assertSame(app, MicroContext.getApplication())
                ThingHomeSdk.getUserInstance().isLogin
            }
        }
        instrumentation.waitForIdleSync()
    }
}
