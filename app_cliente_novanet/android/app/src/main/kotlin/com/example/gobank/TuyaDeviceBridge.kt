package com.prestaditonovanet.novanet

import android.app.Activity
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import com.alibaba.fastjson.JSON
import com.thingclips.smart.home.sdk.ThingHomeSdk
import com.thingclips.smart.android.camera.sdk.ThingIPCSdk
import com.thingclips.smart.home.sdk.bean.HomeBean
import com.thingclips.smart.home.sdk.builder.ActivatorBuilder
import com.thingclips.smart.home.sdk.builder.ThingCameraActivatorBuilder
import com.thingclips.smart.home.sdk.callback.IThingGetHomeListCallback
import com.thingclips.smart.home.sdk.callback.IThingHomeResultCallback
import com.thingclips.smart.sdk.api.*
import com.thingclips.smart.sdk.bean.DeviceBean
import com.thingclips.smart.sdk.bean.MultiModeActivatorBean
import com.thingclips.smart.sdk.enums.ActivatorModelEnum
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

class TuyaDeviceBridge(private val app: NovanetApplication, private val activity: Activity) : EventChannel.StreamHandler {
    private val handler = Handler(Looper.getMainLooper())
    private val wifiScanner = TuyaWifiScanner(activity)
    private val bleDiscovery = TuyaBleDiscovery(activity, ::emit)
    private var events: EventChannel.EventSink? = null
    private val homes = mutableSetOf<Long>()
    private val devices = mutableMapOf<String, DeviceBean>()
    private val recipientDevices = mutableSetOf<String>()
    private val watchers = mutableMapOf<String, IThingDevice>()
    private var token: String? = null
    private var tokenHome: Long? = null
    private var tokenUntil = 0L
    private var tokenUid: String? = null
    private var tokenMode: String? = null
    private var activator: IThingActivator? = null
    private var cameraActivator: IThingCameraDevActivator? = null
    private var multiModeUuid: String? = null
    private var pendingPair: Reply? = null
    private var pairTimeout: Runnable? = null
    private var pairGeneration = 0
    private var tokenGeneration = 0
    private var movingDevice: IThingDevice? = null
    private var movementStopPoint: String? = null
    private var movingDirection: String? = null
    private var movementTimeout: Runnable? = null

    private val features = TuyaFeaturesBridge(app, ::cameraDevice, { require(it in homes) { "Actualiza la lista de hogares." } }, ::emit)

    fun handles(method: String) = features.handles(method) || method in setOf("listHomes", "createHome", "listDevices", "deviceDetail", "setDeviceValue", "renameDevice", "removeDevice", "preparePairing", "startPairing", "cancelPairing", "startLocalDiscovery", "stopLocalDiscovery", "openWifiSettings", "scanWifiNetworks", "moveCamera", "stopCameraMovement")

    fun cameraDevice(id: String): DeviceBean {
        check(app.tuyaInitialized && ThingHomeSdk.getUserInstance().isLogin) { "Inicia sesión en Hogar inteligente." }
        return devices[id] ?: throw IllegalArgumentException("Actualiza la lista de dispositivos antes de abrir la cámara.")
    }

    fun policyDeviceIds(): List<String> = devices.keys.toList()

    fun stopCameraMovement() {
        movementTimeout?.let { handler.removeCallbacks(it) }; movementTimeout = null
        val device = movingDevice; val point = movementStopPoint
        movingDevice = null; movementStopPoint = null; movingDirection = null
        if (device != null && point != null) device.publishDps(JSON.toJSONString(mapOf(point to true)), object : IResultCallback {
            override fun onSuccess() { }
            override fun onError(code: String?, error: String?) { }
        })
    }

    private inner class Reply(private val result: MethodChannel.Result) {
        private val done = AtomicBoolean(false)
        fun success(value: Any? = null) { if (done.compareAndSet(false, true)) handler.post { result.success(JSON.toJSONString(value)) } }
        fun error(code: String?, message: String?) { if (done.compareAndSet(false, true)) handler.post { result.error(code ?: "TUYA_ERROR", message ?: "No se pudo completar la operación.", null) } }
    }

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) { events = sink }
    override fun onCancel(arguments: Any?) { events = null }
    private fun emit(value: Map<String, Any?>) { handler.post { events?.success(JSON.toJSONString(value)) } }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (features.handles(call.method)) { features.handle(call, result); return }
        val reply = Reply(result)
        try {
            check(app.tuyaInitialized && ThingHomeSdk.getUserInstance().isLogin) { "Inicia sesión en Hogar inteligente." }
            fun text(key: String) = call.argument<String>(key)?.takeIf { it.isNotBlank() } ?: throw IllegalArgumentException("Falta $key")
            fun homeId(): Long = (call.argument<Number>("homeId")?.toLong() ?: 0L).also { require(it in homes) { "Actualiza la lista de hogares." } }
            fun device(): DeviceBean = devices[text("deviceId")] ?: throw IllegalArgumentException("Actualiza la lista de dispositivos.")
            when (call.method) {
                "scanWifiNetworks" -> wifiScanner.scan { value, code, message ->
                    if (value != null) reply.success(value) else reply.error(code, message)
                }
                "listHomes" -> ThingHomeSdk.getHomeManagerInstance().queryHomeList(object : IThingGetHomeListCallback {
                    override fun onSuccess(list: MutableList<HomeBean>?) {
                        handler.post {
                            homes.clear(); homes.addAll((list ?: emptyList()).map { it.homeId })
                            reply.success((list ?: emptyList()).map { homeMap(it) })
                        }
                    }
                    override fun onError(code: String?, error: String?) = reply.error(code, error)
                })
                "createHome" -> {
                    val name = text("name").trim(); require(name.length in 1..25) { "El nombre del hogar admite hasta 25 caracteres." }
                    ThingHomeSdk.getHomeManagerInstance().createHome(name, 0.0, 0.0, "", emptyList(), object : IThingHomeResultCallback {
                        override fun onSuccess(home: HomeBean?) { handler.post { if (home != null) homes.add(home.homeId); reply.success(home?.let { homeMap(it) }) } }
                        override fun onError(code: String?, error: String?) = reply.error(code, error)
                    })
                }
                "listDevices" -> {
                    val home = ThingHomeSdk.newHomeInstance(homeId())
                    home.getHomeDetail(object : IThingHomeResultCallback {
                        override fun onSuccess(bean: HomeBean?) { handler.post {
                            clearWatchers()
                            devices.clear()
                            recipientDevices.clear()
                            val list = ((bean?.deviceList ?: emptyList()) + (bean?.sharedDeviceList ?: emptyList())).distinctBy { it.devId }
                            recipientDevices.addAll(list.filter { TuyaOwnershipRules.recipient(it.isShare, bean?.role) }.map { it.devId })
                            list.forEach { devices[it.devId] = it; watch(it.devId) }
                            reply.success(list.map { deviceMap(it) })
                            home.onDestroy()
                        } }
                        override fun onError(code: String?, error: String?) { home.onDestroy(); reply.error(code, error) }
                    })
                }
                "deviceDetail" -> reply.success(deviceMap(device(), true))
                "moveCamera" -> {
                    val bean = cameraDevice(text("deviceId"))
                    val direction = text("direction")
                    require(direction in setOf("0", "2", "4", "6"))
                    val points = tuyaDeviceSchema(bean).values
                    val movement = points.firstOrNull { it.code == "ptz_control" && (it.mode == "rw" || it.mode == "wo") }
                        ?: throw IllegalArgumentException("Esta cámara no admite movimiento desde la app.")
                    val stop = points.firstOrNull { it.code == "ptz_stop" && (it.mode == "rw" || it.mode == "wo") }
                        ?: throw IllegalArgumentException("Esta cámara no publica un control de parada compatible.")
                    require(JSON.parseObject(movement.property).getJSONArray("range").contains(direction))
                    val control = watchers.getValue(bean.devId)
                    if (movingDevice === control && movingDirection == direction && movementStopPoint == stop.id) {
                        // Heartbeat while the user holds the direction button: extend the
                        // native safety watchdog without interrupting the motor.
                        movementTimeout?.let { handler.removeCallbacks(it) }
                        movementTimeout = Runnable { stopCameraMovement() }.also { handler.postDelayed(it, 1500) }
                        reply.success()
                    } else {
                        stopCameraMovement()
                        movingDevice = control; movementStopPoint = stop.id; movingDirection = direction
                        // Native watchdog still sends stop if Flutter pauses or a
                        // pointer-release event is lost. Never leave a continuous move.
                        movementTimeout = Runnable { stopCameraMovement() }.also { handler.postDelayed(it, 1500) }
                        control.publishDps(JSON.toJSONString(mapOf(movement.id to direction)), resultCallback(reply))
                    }
                }
                "stopCameraMovement" -> { stopCameraMovement(); reply.success() }
                "setDeviceValue" -> {
                    val bean = device()
                    val id = text("pointId")
                    val schema = tuyaDeviceSchema(bean).values.firstOrNull { it.id == id }
                        ?: throw IllegalArgumentException("Este control no está disponible.")
                    require(schema.mode == "rw" || schema.mode == "wo") { "Esta función es de solo lectura." }
                    require(!isRecipient(bean) || !Regex("reset|restore|factory|format|恢复出厂|重置|格式化", RegexOption.IGNORE_CASE).containsMatchIn(schema.code.orEmpty() + " " + schema.name.orEmpty())) { "Esta acción requiere la cuenta propietaria de Novanet." }
                    val property = JSON.parseObject(schema.property ?: "{}")
                    val value = call.argument<Any>("value")
                    when (property.getString("type")?.lowercase()) {
                        "bool", "boolean" -> require(value is Boolean)
                        "enum" -> require(value is String && property.getJSONArray("range")?.contains(value) == true)
                        "value", "integer" -> {
                            require(value is Number && value.toDouble() == value.toLong().toDouble())
                            val n = (value as Number).toLong()
                            val min = property.getLongValue("min"); val max = property.getLongValue("max")
                            val step = property.getLongValue("step").coerceAtLeast(1)
                            require(n in min..max && (n - min) % step == 0L)
                        }
                        else -> throw IllegalArgumentException("Este tipo de control necesita un panel específico.")
                    }
                    val control = watchers.getValue(bean.devId)
                    control.publishDps(JSON.toJSONString(mapOf(id to value)), resultCallback(reply))
                }
                "renameDevice" -> {
                    val bean = device(); require(!isRecipient(bean)) { "El nombre lo administra Novanet." }; val name = text("name").trim(); require(name.length <= 50)
                    val control = watchers.getValue(bean.devId)
                    control.renameDevice(name, resultCallback(reply) { bean.name = name })
                }
                "removeDevice" -> {
                    val bean = device(); require(!isRecipient(bean)) { "La vinculación pertenece a Novanet. Solicita la baja a atención al cliente." }; val control = watchers.getValue(bean.devId)
                    control.removeDevice(resultCallback(reply))
                }
                "startLocalDiscovery" -> {
                    val timeoutMs = (call.argument<Number>("timeoutMs")?.toLong() ?: 60_000L).coerceIn(10_000L, 120_000L)
                    reply.success(bleDiscovery.start(timeoutMs))
                }
                "stopLocalDiscovery" -> {
                    bleDiscovery.stop()
                    reply.success()
                }
                "preparePairing" -> {
                    require(pendingPair == null) { "Ya hay una búsqueda en curso." }
                    val home = call.argument<Number>("homeId")?.toLong() ?: 0L
                    val uid = text("uid")
                    val mode = text("mode")
                    val assembled = text("assembledToken")
                    val expires = call.argument<Number>("expiresIn")?.toLong() ?: 0L
                    require(home > 0 && uid == ThingHomeSdk.getUserInstance().user?.uid)
                    require(mode in setOf("ap", "ez", "camera", "combo") && assembled.startsWith("WE") && assembled.length in 8..256 && expires in 181..300)
                    val preparation = ++tokenGeneration
                    token = null; tokenUid = null; tokenMode = null
                    prepareCorporateHome(home, preparation, reply) {
                        if (uid != ThingHomeSdk.getUserInstance().user?.uid) {
                            reply.error("ACCOUNT_CHANGED", "La cuenta cambió. Prepara de nuevo la conexión.")
                        } else {
                            token = assembled; tokenHome = home; tokenUid = uid; tokenMode = mode
                            tokenUntil = SystemClock.elapsedRealtime() + expires * 1000L - 10_000L
                            reply.success()
                        }
                    }
                }
                "startPairing" -> {
                    require(pendingPair == null) { "Ya hay una búsqueda en curso." }
                    require(homeId() == tokenHome && token != null && SystemClock.elapsedRealtime() + 130_000L < tokenUntil && tokenUid == ThingHomeSdk.getUserInstance().user?.uid) { "Prepara la conexión de nuevo antes de buscar." }
                    val mode = text("mode"); require(mode == tokenMode && mode in setOf("ap", "ez", "camera", "combo"))
                    val ssid = if (mode == "combo") (call.argument<String>("ssid") ?: "") else text("ssid")
                    val password = call.argument<String>("password") ?: ""
                    pendingPair = reply
                    val search = ++pairGeneration
                    pairTimeout = Runnable { if (search == pairGeneration) finishPair(null, "PAIRING_TIMEOUT", "No se encontró el dispositivo. Revisa el modo de conexión y la red Wi-Fi de 2.4 GHz.") }.also { handler.postDelayed(it, 130_000) }
                    when (mode) {
                        "combo" -> {
                            val uuid = text("deviceUuid")
                            val scanned = bleDiscovery.getDevice(uuid)
                                ?: throw IllegalArgumentException("El dispositivo cercano ya no está disponible. Vuelve a buscarlo.")
                            bleDiscovery.stop()
                            multiModeUuid = uuid
                            val bean = MultiModeActivatorBean(scanned).apply {
                                deviceType = scanned.deviceType
                                this.uuid = scanned.uuid
                                address = scanned.address
                                mac = scanned.mac
                                this.ssid = ssid
                                pwd = password
                                this.token = this@TuyaDeviceBridge.token
                                homeId = tokenHome!!
                                timeout = 120_000L
                            }
                            ThingHomeSdk.getActivator().newMultiModeActivator().startActivator(bean, object : IMultiModeActivatorListener {
                                override fun onSuccess(deviceBean: DeviceBean?) {
                                    handler.post { if (search == pairGeneration) finishPair(deviceBean, null, null) }
                                }
                                override fun onFailure(code: Int, msg: String?, handle: Any?) {
                                    handler.post { if (search == pairGeneration) finishPair(null, code.toString(), msg) }
                                }
                            })
                        }
                        "camera" -> {
                            cameraActivator = ThingHomeSdk.getActivatorInstance().newCameraDevActivator(ThingCameraActivatorBuilder()
                                .setContext(activity).setSsid(ssid).setPassword(password).setToken(token).setTimeOut(120)
                                .setListener(object : IThingSmartCameraActivatorListener {
                                    override fun onQRCodeSuccess(qr: String?) { handler.post { if (qr != null && search == pairGeneration) events?.success(JSON.toJSONString(mapOf("type" to "pairingQr", "qr" to qr))) } }
                                    override fun onError(code: String?, error: String?) { handler.post { if (search == pairGeneration) finishPair(null, code, error) } }
                                    override fun onActiveSuccess(bean: DeviceBean?) { handler.post { if (search == pairGeneration) finishPair(bean, null, null) } }
                                }))
                            cameraActivator?.createQRCode()
                            cameraActivator?.start()
                        }
                        else -> {
                            activator = ThingHomeSdk.getActivatorInstance().newActivator(ActivatorBuilder()
                                .setContext(activity).setSsid(ssid).setPassword(password).setToken(token).setTimeOut(120)
                                .setActivatorModel(if (mode == "ap") ActivatorModelEnum.THING_AP else ActivatorModelEnum.THING_EZ)
                                .setListener(object : IThingSmartActivatorListener {
                                    override fun onError(code: String?, error: String?) { handler.post { if (search == pairGeneration) finishPair(null, code, error) } }
                                    override fun onActiveSuccess(bean: DeviceBean?) { handler.post { if (search == pairGeneration) finishPair(bean, null, null) } }
                                    override fun onStep(step: String?, data: Any?) { emit(mapOf("type" to "pairingProgress", "step" to step)) }
                                }))
                            activator?.start()
                        }
                    }
                }
                "cancelPairing" -> { cancelPairing(); reply.success() }
                "openWifiSettings" -> { activity.startActivity(Intent(Settings.ACTION_WIFI_SETTINGS)); reply.success() }
                else -> result.notImplemented()
            }
        } catch (error: IllegalArgumentException) { if (pendingPair === reply) cancelPairing(); reply.error("INVALID_ARGUMENT", error.message) }
        catch (error: IllegalStateException) { reply.error("TUYA_SESSION_REQUIRED", error.message) }
        catch (error: Exception) { if (pendingPair === reply) cancelPairing(); reply.error("TUYA_DEVICE_ERROR", "No se pudo completar la operación del dispositivo.") }
    }

    private fun resultCallback(reply: Reply, onSuccess: () -> Unit = {}) = object : IResultCallback {
        override fun onSuccess() { handler.post { onSuccess(); reply.success() } }
        override fun onError(code: String?, error: String?) { reply.error(code, error) }
    }
    private fun prepareCorporateHome(homeId: Long, preparation: Int, reply: Reply, ready: () -> Unit) {
        ThingHomeSdk.getHomeManagerInstance().queryHomeList(object : IThingGetHomeListCallback {
            override fun onSuccess(list: MutableList<HomeBean>?) { handler.post {
                if (preparation != tokenGeneration) { reply.error("PAIRING_CANCELLED", "Preparación cancelada."); return@post }
                val invited = list?.firstOrNull { it.homeId == homeId }
                if (invited == null || invited.role != 0) {
                    reply.error("SHARED_HOME_REQUIRED", "No se pudo verificar tu acceso compartido al hogar de Novanet."); return@post
                }
                fun verify() {
                    val home = ThingHomeSdk.newHomeInstance(homeId)
                    home.getHomeDetail(object : IThingHomeResultCallback {
                        override fun onSuccess(value: HomeBean?) { handler.post detailReady@ {
                            home.onDestroy()
                            if (preparation != tokenGeneration) { reply.error("PAIRING_CANCELLED", "Preparación cancelada."); return@detailReady }
                            if (value?.homeId != homeId || !TuyaOwnershipRules.corporateAccess(value.role, value.homeStatus)) {
                                reply.error("SHARED_HOME_REQUIRED", "Tu acceso al hogar todavía no está confirmado.")
                            } else { homes.add(homeId); ready() }
                        } }
                        override fun onError(code: String?, error: String?) { home.onDestroy(); reply.error(code, error) }
                    })
                }
                if (invited.homeStatus == 1) {
                    ThingHomeSdk.getMemberInstance().processInvitation(homeId, true, object : IResultCallback {
                        override fun onSuccess() { handler.post { if (preparation == tokenGeneration) verify() else reply.error("PAIRING_CANCELLED", "Preparación cancelada.") } }
                        override fun onError(code: String?, error: String?) = reply.error(code, error)
                    })
                } else verify()
            } }
            override fun onError(code: String?, error: String?) = reply.error(code, error)
        })
    }

    private fun homeMap(bean: HomeBean) = mapOf("id" to bean.homeId, "name" to (if (bean.role == 0 && bean.name?.matches(Regex("NV [A-F0-9]{20}")) == true) "Mi hogar Novanet" else bean.name ?: "Hogar"), "role" to bean.role, "status" to bean.homeStatus)
    private fun isRecipient(bean: DeviceBean) = bean.isShare == true || bean.devId in recipientDevices
    private fun deviceMap(bean: DeviceBean, detail: Boolean = false): Map<String, Any?> {
        val data = mutableMapOf<String, Any?>("id" to bean.devId, "name" to (bean.name ?: "Dispositivo"), "icon" to bean.iconUrl, "online" to (bean.isOnline == true), "category" to bean.category, "values" to bean.dps)
        data["shared"] = isRecipient(bean)
        data["camera"] = ThingIPCSdk.getCameraInstance()?.isIPCDevice(bean.devId) == true
        if (detail) data["points"] = tuyaDeviceSchema(bean).values.map { mapOf("id" to it.id, "code" to it.code, "name" to it.name, "mode" to it.mode, "property" to JSON.parseObject(it.property ?: "{}")) }
        return data
    }
    private fun watch(id: String) {
        val device = ThingHomeSdk.newDeviceInstance(id)
        watchers[id] = device
        device.registerDevListener(object : IDevListener {
            override fun onDpUpdate(devId: String?, dps: String?) { handler.post {
                if (dps != null) devices[id]?.let { bean -> val values = HashMap(bean.dps ?: emptyMap()); values.putAll(JSON.parseObject(dps)); bean.dps = values }
                emit(mapOf("type" to "device", "deviceId" to id))
            } }
            override fun onRemoved(devId: String?) { handler.post { devices.remove(id); emit(mapOf("type" to "removed", "deviceId" to id)) } }
            override fun onStatusChanged(devId: String?, online: Boolean) { handler.post { devices[id]?.isOnline = online; emit(mapOf("type" to "device", "deviceId" to id)) } }
            override fun onNetworkStatusChanged(devId: String?, online: Boolean) { emit(mapOf("type" to "device", "deviceId" to id)) }
            override fun onDevInfoUpdate(devId: String?) { handler.post { ThingHomeSdk.getDataInstance().getDeviceBean(id)?.let { devices[id] = it }; emit(mapOf("type" to "device", "deviceId" to id)) } }
        })
    }
    private fun clearWatchers() { stopCameraMovement(); watchers.values.forEach { it.unRegisterDevListener(); it.onDestroy() }; watchers.clear() }
    private fun finishPair(bean: DeviceBean?, code: String?, error: String?) {
        val reply = pendingPair ?: return
        pendingPair = null
        cleanupPairing()
        if (bean != null) reply.success(deviceMap(bean)) else reply.error(code ?: "PAIRING_FAILED", error)
    }
    private fun cleanupPairing() {
        pairGeneration++
        tokenGeneration++
        pairTimeout?.let { handler.removeCallbacks(it) }; pairTimeout = null
        activator?.stop(); activator?.onDestroy(); activator = null
        cameraActivator?.stop(); cameraActivator?.onDestroy(); cameraActivator = null
        multiModeUuid?.let { uuid ->
            try { ThingHomeSdk.getActivator().newMultiModeActivator().stopActivator(uuid) } catch (_: Exception) { }
        }
        multiModeUuid = null
        token = null; tokenHome = null; tokenUid = null; tokenMode = null; tokenUntil = 0L
    }
    fun cancelPairing() { finishPair(null, "PAIRING_CANCELLED", "Búsqueda cancelada."); cleanupPairing() }
    fun dispose() { wifiScanner.dispose(); bleDiscovery.clear(); features.dispose(); cancelPairing(); clearWatchers(); devices.clear(); recipientDevices.clear(); homes.clear(); events = null }
}
