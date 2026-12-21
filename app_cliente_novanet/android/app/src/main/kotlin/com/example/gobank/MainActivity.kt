package com.prestaditonovanet.novanet

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel
import java.lang.ref.WeakReference
import java.util.WeakHashMap

class MainActivity: FlutterFragmentActivity() {
    companion object {
        private val cameraFactories = WeakHashMap<FlutterEngine, WeakReference<TuyaCameraFactory>>()
    }
    private var deviceBridge: TuyaDeviceBridge? = null
    private var cameraFactory: TuyaCameraFactory? = null
    private var chatVideo: ChatVideo? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ChatAndroid(this).register(flutterEngine.dartExecutor.binaryMessenger)
        chatVideo = ChatVideo(flutterEngine)
        val app = application as NovanetApplication
        val library = TuyaMediaLibrary(this)
        val devices = TuyaDeviceBridge(app, this)
        deviceBridge = devices
        val cameras = cameraFactories[flutterEngine]?.get()?.also { factory -> factory.attach(this) { devices.cameraDevice(it) } }
            ?: TuyaCameraFactory(this, flutterEngine.dartExecutor.binaryMessenger) { devices.cameraDevice(it) }.also { factory ->
                flutterEngine.platformViewsController.registry.registerViewFactory("novanet/tuya_camera", factory)
                cameraFactories[flutterEngine] = WeakReference(factory)
            }
        cameraFactory = cameras
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "novanet/tuya_devices").setStreamHandler(devices)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "novanet/tuya")
            .setMethodCallHandler { call, result ->
                val app = application as NovanetApplication
                when (call.method) {
                    "getStatus" -> result.success(mapOf(
                        "configured" to app.tuyaConfigured,
                        "initialized" to app.tuyaInitialized
                    ))
                    "initialize" -> {
                        if (!app.tuyaConfigured) {
                            result.error("TUYA_NOT_CONFIGURED",
                                "Completa android/tuya.properties con las claves Android de Get Key.", null)
                        } else {
                            try {
                                app.initializeTuya()
                                result.success(null)
                            } catch (error: Exception) {
                                result.error("TUYA_INIT_FAILED",
                                    "No se pudo inicializar el SDK Tuya. Revisa la configuración Android.", null)
                            }
                        }
                    }
                    else -> {
                        if (library.handles(call.method)) library.handle(call, result)
                        else if (call.method == "devicePolicy") {
                            val id = call.argument<String>("deviceId") ?: ""
                            try {
                                devices.cameraDevice(id)
                                TuyaAccessPolicy.read(id, fresh = true) { policy, error ->
                                    if (policy == null) result.error("ACCESS_NOT_VERIFIED", error, null)
                                    else result.success(mapOf("blocked" to policy.blocked.toList(), "version" to policy.version))
                                }
                            } catch (_: Exception) { result.error("ACCESS_NOT_VERIFIED", TuyaAccessPolicy.unavailable, null) }
                        }
                        else if (devices.handles(call.method)) {
                            val action = TuyaAccessPolicy.deviceAction(call.method)
                            val id = call.argument<String>("deviceId")
                            if (action == null) devices.handle(call, result)
                            else TuyaAccessPolicy.authorize(if (id != null) listOf(id) else devices.policyDeviceIds(), action, result) {
                                devices.handle(call, result)
                            }
                        }
                        else TuyaAuthBridge(app, this) { cameras.disposeAll(); devices.dispose() }.handle(call, result)
                    }
                }
            }
    }
    override fun onStop() {
        cameraFactory?.pauseAll(this)
        deviceBridge?.stopCameraMovement()
        super.onStop()
    }
    override fun onDestroy() {
        chatVideo?.dispose()
        chatVideo = null
        cameraFactory?.detach(this)
        cameraFactory = null
        deviceBridge?.dispose()
        deviceBridge = null
        super.onDestroy()
    }
}
