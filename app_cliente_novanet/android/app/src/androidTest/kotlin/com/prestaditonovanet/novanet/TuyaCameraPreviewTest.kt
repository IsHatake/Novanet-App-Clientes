package com.prestaditonovanet.novanet

import android.widget.FrameLayout
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.thingclips.smart.android.camera.sdk.ThingIPCSdk
import com.thingclips.smart.home.sdk.ThingHomeSdk
import com.thingclips.smart.home.sdk.bean.HomeBean
import com.thingclips.smart.home.sdk.callback.IThingGetHomeListCallback
import com.thingclips.smart.home.sdk.callback.IThingHomeResultCallback
import com.thingclips.smart.sdk.bean.DeviceBean
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import com.alibaba.fastjson.JSON
import io.flutter.plugin.common.StandardMethodCodec
import java.nio.ByteBuffer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import org.junit.Assert.assertTrue
import org.junit.Assert.assertNull
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

/** Opt-in device test: opens live video without microphone or recording.
 * cameraControls=true checks the real Flutter bridge instead of video;
 * cameraMovement=true additionally requests one short PTZ pulse and stop.
 * Run explicitly with -e class ...TuyaCameraPreviewTest. Regular connected
 * tests skip it unless the instrumentation argument cameraPreview=true exists.
 */
@RunWith(AndroidJUnit4::class)
class TuyaCameraPreviewTest {
    @Test
    fun receivesAFrameFromTheLinkedCameraAndReleasesTheView() {
        val args = androidx.test.platform.app.InstrumentationRegistry.getArguments()
        assumeTrue("Live camera test is opt-in", args.getString("cameraPreview") == "true")
        assumeTrue("Sign into Hogar inteligente first", ThingHomeSdk.getUserInstance().isLogin)
        val homes = AtomicReference<List<HomeBean>>(emptyList())
        val homesDone = CountDownLatch(1)
        val error = AtomicReference<String?>(null)
        ThingHomeSdk.getHomeManagerInstance().queryHomeList(object : IThingGetHomeListCallback {
            override fun onSuccess(list: MutableList<HomeBean>?) { homes.set(list ?: emptyList()); homesDone.countDown() }
            override fun onError(code: String?, message: String?) { error.set("Home query failed ($code)"); homesDone.countDown() }
        })
        assertTrue("Home query timed out", homesDone.await(30, TimeUnit.SECONDS))
        assertTrue(error.get() ?: "Home query failed", error.get() == null)
        val cameras = mutableListOf<DeviceBean>()
        for (home in homes.get()) {
            val done = CountDownLatch(1)
            val instance = ThingHomeSdk.newHomeInstance(home.homeId)
            instance.getHomeDetail(object : IThingHomeResultCallback {
                override fun onSuccess(bean: HomeBean?) {
                    val list = (bean?.deviceList ?: emptyList()) + (bean?.sharedDeviceList ?: emptyList())
                    cameras.addAll(list.filter { ThingIPCSdk.getCameraInstance()?.isIPCDevice(it.devId) == true })
                    done.countDown()
                }
                override fun onError(code: String?, message: String?) { error.set("Device query failed ($code)"); done.countDown() }
            })
            assertTrue("Device query timed out", done.await(30, TimeUnit.SECONDS))
            instance.onDestroy()
            assertTrue(error.get() ?: "Device query failed", error.get() == null)
        }
        val unique = cameras.distinctBy { it.devId }
        val target = unique.firstOrNull { it.name?.contains("NHC-IP20", true) == true }
            ?: unique.singleOrNull()
        assumeTrue("Link the NHC-IP20 or identify it unambiguously first", target != null)
        val device = target!!
        if (args.getString("cameraFeatures") == "true") {
            ActivityScenario.launch(MainActivity::class.java).use { scenario ->
                lateinit var bridge: TuyaDeviceBridge
                scenario.onActivity { bridge = TuyaDeviceBridge(it.application as NovanetApplication, it) }
                fun read(method: String, arguments: Map<String, Any> = emptyMap()): String {
                    val done = CountDownLatch(1)
                    val response = AtomicReference<String>("null")
                    val failure = AtomicReference<String?>(null)
                    scenario.onActivity { bridge.handle(MethodCall(method, arguments), object : MethodChannel.Result {
                        override fun success(result: Any?) { response.set(result as? String ?: "null"); done.countDown() }
                        override fun error(code: String, message: String?, details: Any?) { failure.set("$method: $code: $message"); done.countDown() }
                        override fun notImplemented() { failure.set("Not implemented: $method"); done.countDown() }
                    }) }
                    assertTrue("$method timed out", done.await(35, TimeUnit.SECONDS))
                    assertTrue(failure.get() ?: "Feature query failed", failure.get() == null)
                    return response.get()
                }
                try {
                    read("listHomes")
                    var homeId: Long? = null
                    for (h in homes.get()) {
                        if (JSON.parseArray(read("listDevices", mapOf("homeId" to h.homeId))).any {
                            (it as com.alibaba.fastjson.JSONObject).getString("id") == device.devId
                        }) { homeId = h.homeId; break }
                    }
                    assertTrue("Camera home not found", homeId != null)
                    val dev = mapOf<String, Any>("deviceId" to device.devId)
                    val routines = JSON.parseArray(read("listScenes", mapOf("homeId" to homeId!!)))
                    val actions = JSON.parseArray(read("sceneOptions", dev + ("condition" to false)))
                    val conditions = JSON.parseArray(read("sceneOptions", dev + ("condition" to true)))
                    val schedules = JSON.parseArray(read("listTimers", dev))
                    val firmware = JSON.parseArray(read("firmwareInfo", dev))
                    val end = System.currentTimeMillis() / 1000
                    val alerts = JSON.parseArray(read("securityAlerts", dev + mapOf("start" to end - 86400, "end" to end, "offset" to 0)))
                    val withPhotos = alerts.map { it as com.alibaba.fastjson.JSONObject }.filter { it.getIntValue("imageCount") > 0 }
                    if (args.getString("cameraAlertPhoto") == "true") {
                        assertTrue("No alert photos available in the last 24 hours", withPhotos.isNotEmpty())
                        val photoDone = CountDownLatch(1)
                        val photoError = AtomicReference<String?>()
                        val imageBytes = AtomicReference<ByteArray?>()
                        scenario.onActivity { bridge.handle(MethodCall("securityAlertImage", dev + mapOf("alertId" to withPhotos.first().getString("id"), "thumbnail" to true)), object : MethodChannel.Result {
                            override fun success(value: Any?) { imageBytes.set(value as? ByteArray); photoDone.countDown() }
                            override fun error(code: String, message: String?, details: Any?) { photoError.set("$code: $message"); photoDone.countDown() }
                            override fun notImplemented() { photoError.set("Not implemented"); photoDone.countDown() }
                        }) }
                        assertTrue("Alert image timed out", photoDone.await(35, TimeUnit.SECONDS))
                        assertNull(photoError.get())
                        val bytes = imageBytes.get()!!
                        val bitmap = android.graphics.BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                        assertTrue("Alert image could not be decoded", bitmap != null && bitmap.width > 0)
                        bitmap.recycle()
                    }
                    androidx.test.platform.app.InstrumentationRegistry.getInstrumentation().sendStatus(0,
                        android.os.Bundle().apply {
                            putString("featureQueries", "scenes=${routines.size}, actionOptions=${actions.size}, conditionOptions=${conditions.size}, schedules=${schedules.size}, firmwareModules=${firmware.size}, alertsLast24h=${alerts.size}, alertsWithPhotos=${withPhotos.size}")
                        })
                } finally { scenario.onActivity { bridge.dispose() } }
            }
            return
        }
        if (args.getString("cameraCallSupport") == "true") {
            val done = CountDownLatch(1)
            val support = AtomicReference<Boolean?>(null)
            val service = ThingIPCSdk.getVideoCall()
            assertTrue("Video call module unavailable", service != null)
            service!!.fetchSupportVideoCall(device.devId, object : com.thingclips.smart.home.sdk.callback.IThingResultCallback<Boolean> {
                override fun onSuccess(value: Boolean?) { support.set(value); done.countDown() }
                override fun onError(code: String?, message: String?) { error.set("Video call support query failed ($code)"); done.countDown() }
            })
            assertTrue("Video call support query timed out", done.await(30, TimeUnit.SECONDS))
            assertTrue(error.get() ?: "Video call support query failed", error.get() == null)
            androidx.test.platform.app.InstrumentationRegistry.getInstrumentation().sendStatus(0,
                android.os.Bundle().apply { putString("videoCallSupported", "${support.get()}") })
            return
        }
        if (args.getString("cameraControls") == "true") {
            // Regression: a home-list bean can have no schemaMap while the
            // SDK's product cache contains all controls. Exercise the bridge
            // used by Flutter, not a separately constructed list of points.
            ActivityScenario.launch(MainActivity::class.java).use { scenario ->
                lateinit var bridge: TuyaDeviceBridge
                scenario.onActivity { bridge = TuyaDeviceBridge(it.application as NovanetApplication, it) }
                fun call(method: String, arguments: Map<String, Any> = emptyMap()): String {
                    val done = CountDownLatch(1)
                    val response = AtomicReference<String>("null")
                    val failure = AtomicReference<String?>(null)
                    scenario.onActivity { bridge.handle(MethodCall(method, arguments), object : MethodChannel.Result {
                        override fun success(result: Any?) { response.set(result as? String ?: "null"); done.countDown() }
                        override fun error(code: String, message: String?, details: Any?) { failure.set("$code: $message"); done.countDown() }
                        override fun notImplemented() { failure.set("Not implemented: $method"); done.countDown() }
                    }) }
                    assertTrue("$method timed out", done.await(30, TimeUnit.SECONDS))
                    assertTrue(failure.get() ?: "Bridge failed", failure.get() == null)
                    return response.get()
                }
                try {
                    call("listHomes")
                    for (home in homes.get()) {
                        val list = JSON.parseArray(call("listDevices", mapOf("homeId" to home.homeId)))
                        if (list.any { (it as? Map<*, *>)?.get("id") == device.devId }) break
                    }
                    val detail = JSON.parseObject(call("deviceDetail", mapOf("deviceId" to device.devId)))
                    val points = detail.getJSONArray("points").map { it as Map<*, *> }
                    assertTrue("Movement must reach Flutter", points.any { it["code"] == "ptz_control" && it["mode"] == "rw" })
                    assertTrue("Stop must reach Flutter", points.any { it["code"] == "ptz_stop" && it["mode"] == "rw" })
                    if (args.getString("cameraMovement") == "true") {
                        call("moveCamera", mapOf("deviceId" to device.devId, "direction" to "2"))
                        // Await the native stop deadline without blocking UI.
                        CountDownLatch(1).await(700, TimeUnit.MILLISECONDS)
                        call("stopCameraMovement")
                    }
                } finally { scenario.onActivity { bridge.dispose() } }
            }
            return
        }
        assumeTrue("The linked camera must be online", device.isOnline == true)

        val frames = CountDownLatch(1)
        val state = AtomicReference<String?>(null)
        val messenger = ProbeMessenger { status ->
            when (status["state"]) {
                "playing" -> { state.set("playing"); frames.countDown() }
                "error" -> { state.set(status["message"] as? String ?: "Preview failed"); frames.countDown() }
            }
        }
        var view: TuyaCameraView? = null
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            try {
                scenario.onActivity { activity ->
                    view = TuyaCameraView(activity, messenger, 9001, device.devId,
                        { id -> require(id == device.devId); device }, {})
                    activity.addContentView(view!!.getView(), FrameLayout.LayoutParams(
                        FrameLayout.LayoutParams.MATCH_PARENT, (activity.resources.displayMetrics.density * 240).toInt()))
                    messenger.call("novanet/tuya_camera_9001", "play", mapOf("quality" to 2, "requestId" to 1))
                }
                assertTrue("No camera result before timeout", frames.await(45, TimeUnit.SECONDS))
                assertTrue(state.get() ?: "No video frames received", state.get() == "playing")
                if (args.getString("cameraSustained") == "true") {
                    var previous = 0L
                    var health: Map<*, *> = emptyMap<Any, Any>()
                    repeat(3) {
                        CountDownLatch(1).await(10, TimeUnit.SECONDS)
                        scenario.onActivity { health = messenger.request("novanet/tuya_camera_9001", "previewHealth", null) as Map<*, *> }
                        val count = (health["frames"] as Number).toLong()
                        assertTrue("Video stopped receiving frames", count > previous)
                        previous = count
                        assertTrue("Video had a gap of ten seconds", (health["maxGapMs"] as Number).toLong() < 10_000)
                    }
                    androidx.test.platform.app.InstrumentationRegistry.getInstrumentation().sendStatus(0,
                        android.os.Bundle().apply { putString("previewHealth", health.toString()) })
                }
            } finally {
                scenario.onActivity {
                    messenger.call("novanet/tuya_camera_9001", "stop", null)
                    view?.dispose()
                }
            }
        }
    }

    private class ProbeMessenger(private val status: (Map<*, *>) -> Unit) : BinaryMessenger {
        private val handlers = mutableMapOf<String, BinaryMessenger.BinaryMessageHandler>()
        override fun send(channel: String, message: ByteBuffer?) = send(channel, message, null)
        override fun send(channel: String, message: ByteBuffer?, callback: BinaryMessenger.BinaryReply?) {
            if (message != null) {
                message.flip()
                val call = StandardMethodCodec.INSTANCE.decodeMethodCall(message)
                if (call.method == "status") status(call.arguments as Map<*, *>)
            }
            callback?.reply(null)
        }
        override fun setMessageHandler(channel: String, handler: BinaryMessenger.BinaryMessageHandler?) {
            if (handler == null) handlers.remove(channel) else handlers[channel] = handler
        }
        fun request(channel: String, method: String, arguments: Any?): Any? {
            val message = StandardMethodCodec.INSTANCE.encodeMethodCall(MethodCall(method, arguments))
            message.flip()
            var response: Any? = null
            handlers.getValue(channel).onMessage(message) { reply ->
                reply?.flip()
                response = reply?.let { StandardMethodCodec.INSTANCE.decodeEnvelope(it) }
            }
            return response
        }
        fun call(channel: String, method: String, arguments: Any?) {
            val message = StandardMethodCodec.INSTANCE.encodeMethodCall(MethodCall(method, arguments))
            message.flip()
            handlers.getValue(channel).onMessage(message) { }
        }
    }
}
