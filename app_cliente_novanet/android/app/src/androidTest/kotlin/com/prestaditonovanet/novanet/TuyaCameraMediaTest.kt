package com.prestaditonovanet.novanet

import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.thingclips.smart.camera.middleware.p2p.IThingSmartCameraP2P
import com.thingclips.smart.camera.camerasdk.thingplayer.callback.OperationDelegateCallBack
import io.flutter.plugin.common.MethodChannel
import java.lang.reflect.Proxy
import java.util.concurrent.atomic.AtomicBoolean
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

/** Fake P2P callbacks: no camera connection, capture, microphone or media saved. */
@RunWith(AndroidJUnit4::class)
class TuyaCameraMediaTest {
    @Test fun closingWaitsForTheRecorderToFinalize() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val methods = mutableListOf<String>()
        var start: OperationDelegateCallBack? = null
        var stop: OperationDelegateCallBack? = null
        var throwOnStop = false
        @Suppress("UNCHECKED_CAST")
        val camera = Proxy.newProxyInstance(IThingSmartCameraP2P::class.java.classLoader,
            arrayOf(IThingSmartCameraP2P::class.java)) { _, method, arguments ->
            methods.add(method.name)
            if (method.name == "startRecordLocalMp4") start = arguments!!.last() as OperationDelegateCallBack
            if (method.name == "stopRecordLocalMp4") {
                if (throwOnStop) throw IllegalStateException("Disconnected fake P2P")
                stop = arguments!!.last() as OperationDelegateCallBack
            }
            null
        } as IThingSmartCameraP2P<Any>
        lateinit var media: TuyaCameraMedia
        val closed = AtomicBoolean(false)
        val started = AtomicBoolean(false)
        instrumentation.runOnMainSync {
            media = TuyaCameraMedia(ApplicationProvider.getApplicationContext()) { }
            media.toggle(camera, object : MethodChannel.Result {
                override fun success(value: Any?) { started.set(true) }
                override fun error(code: String, message: String?, details: Any?) { fail(code) }
                override fun notImplemented() { fail("Not implemented") }
            })
        }
        assertFalse(started.get())
        instrumentation.runOnMainSync { start!!.onSuccess(0, 0, null) }
        instrumentation.waitForIdleSync()
        assertTrue(started.get())
        assertTrue(media.recording)
        instrumentation.runOnMainSync { media.close(camera) { closed.set(true) } }
        assertFalse(closed.get())
        assertFalse(media.recording)
        assertEquals(listOf("startRecordLocalMp4", "stopRecordLocalMp4"), methods)
        instrumentation.runOnMainSync { stop!!.onSuccess(0, 0, null) }
        instrumentation.waitForIdleSync()
        assertTrue(closed.get())

        // Connection loss can throw synchronously instead of delivering an SDK
        // callback. Background/navigation must still finish releasing the view.
        closed.set(false)
        instrumentation.runOnMainSync {
            media.toggle(camera, object : MethodChannel.Result {
                override fun success(value: Any?) { }
                override fun error(code: String, message: String?, details: Any?) { fail(code) }
                override fun notImplemented() { fail("Not implemented") }
            })
            start!!.onSuccess(0, 0, null)
        }
        instrumentation.waitForIdleSync()
        throwOnStop = true
        instrumentation.runOnMainSync { media.close(camera) { closed.set(true) } }
        instrumentation.waitForIdleSync()
        assertTrue(closed.get())
        assertFalse(media.recording)
    }
}
