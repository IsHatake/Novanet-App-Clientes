package com.prestaditonovanet.novanet

import android.os.Handler
import android.os.Looper
import android.graphics.Bitmap
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import com.alibaba.fastjson.JSON
import com.thingclips.smart.home.sdk.ThingHomeSdk
import com.thingclips.smart.android.camera.sdk.ThingIPCSdk
import com.thingclips.smart.android.device.bean.UpgradeInfoBean
import com.thingclips.smart.android.device.builder.ThingTimerBuilder
import com.thingclips.smart.android.device.enums.TimerDeviceTypeEnum
import com.thingclips.smart.home.sdk.constant.TimerUpdateEnum
import com.thingclips.smart.home.sdk.bean.scene.*
import com.thingclips.smart.home.sdk.bean.scene.condition.rule.*
import com.thingclips.smart.home.sdk.bean.scene.dev.TaskListBean
import com.thingclips.smart.home.sdk.callback.IThingResultCallback
import com.thingclips.smart.sdk.api.*
import com.thingclips.smart.sdk.bean.*
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/** All IDs originate from the signed-in account's home/device lists. */
internal class TuyaFeaturesBridge(
    private val app: NovanetApplication,
    private val device: (String) -> DeviceBean,
    private val home: (Long) -> Unit,
    private val emit: (Map<String, Any?>) -> Unit
) {
    companion object {
        private val imageWorker = Executors.newFixedThreadPool(2)
        private val imageDownloads = Executors.newFixedThreadPool(2)
    }
    private val main = Handler(Looper.getMainLooper())
    private val scenes = mutableMapOf<Long, Map<String, SceneBean>>()
    private val options = mutableMapOf<String, Set<String>>()
    private val timers = mutableMapOf<String, Set<String>>()
    private val ota = mutableMapOf<String, IThingOTAService>()
    private val updating = mutableSetOf<String>()
    private val firmware = mutableMapOf<String, List<UpgradeInfoBean>>()
    @Volatile private var generation = 0
    private val alertImages = linkedMapOf<String, List<String>>()
    fun handles(method: String) = method in setOf("securityAlerts", "securityAlertImage", "sceneOptions", "listScenes", "createScene", "sceneAction", "listTimers", "saveTimer", "timerAction", "firmwareInfo", "updateFirmware")
    fun dispose() {
        generation++; scenes.clear(); options.clear(); timers.clear(); firmware.clear(); alertImages.clear()
        ota.values.forEach { it.onDestroy() }; ota.clear(); updating.clear()
    }
    fun handle(call: MethodCall, result: MethodChannel.Result) {
        val epoch = generation
        val done = AtomicBoolean(false)
        fun error(code: String?, message: String?) { main.post { if (done.compareAndSet(false, true)) result.error(code ?: "TUYA_FEATURE", message ?: "No se pudo completar la operación.", null) } }
        fun success(value: Any? = null) { main.post {
            if (epoch != generation) error("SESSION_CHANGED", "La sesión cambió. Vuelve a abrir esta pantalla.")
            else if (done.compareAndSet(false, true)) result.success(JSON.toJSONString(value))
        } }
        main.postDelayed({ if (!done.get()) error("TUYA_TIMEOUT", "Tuya no respondió a tiempo. Actualiza para comprobar el estado.") }, 30_000)
        val callback = object : IResultCallback {
            override fun onSuccess() = success()
            override fun onError(code: String?, message: String?) = error(code, message)
        }
        try {
            check(app.tuyaInitialized && ThingHomeSdk.getUserInstance().isLogin) { "Inicia sesión en Hogar inteligente." }
            fun text(key: String) = call.argument<String>(key)?.takeIf { it.isNotBlank() } ?: throw IllegalArgumentException("Falta $key")
            fun bean() = device(text("deviceId"))
            fun homeId() = (call.argument<Number>("homeId")?.toLong() ?: 0L).also(home)
            when (call.method) {
                "securityAlerts" -> {
                    val b = bean()
                    require(ThingIPCSdk.getCameraInstance().isIPCDevice(b.devId)) { "El historial de alertas está disponible para cámaras compatibles." }
                    val start = call.argument<Number>("start")!!.toLong()
                    val end = call.argument<Number>("end")!!.toLong()
                    val offset = call.argument<Number>("offset")?.toInt() ?: 0
                    require(start in 1..Int.MAX_VALUE.toLong() && end >= start && end - start <= 86400 * 32 && offset >= 0)
                    val messages = ThingIPCSdk.getMessage()?.createCameraMessage() ?: throw IllegalStateException("El servicio de alertas no está disponible.")
                    messages.getAlarmDetectionMessageList(b.devId, start.toInt(), end.toInt(), null, offset, 30, object : IThingResultCallback<List<com.thingclips.smart.ipc.messagecenter.bean.CameraMessageBean>> {
                        override fun onSuccess(value: List<com.thingclips.smart.ipc.messagecenter.bean.CameraMessageBean>?) { main.post {
                            messages.destroy()
                            if (epoch != generation) { success(); return@post }
                            success(value.orEmpty().map {
                                alertImages["${b.devId}:${it.id}"] = tuyaAlertImages(it)
                                mapOf("id" to it.id, "time" to it.time, "code" to it.msgCode, "imageCount" to alertImages.getValue("${b.devId}:${it.id}").size)
                            })
                            while (alertImages.size > 600) alertImages.remove(alertImages.keys.first())
                        } }
                        override fun onError(code: String?, message: String?) { messages.destroy(); error(code, message) }
                    })
                }
                "securityAlertImage" -> {
                    val b = bean(); val id = text("alertId")
                    val index = call.argument<Number>("index")?.toInt() ?: 0
                    val picture = alertImages["${b.devId}:$id"]?.getOrNull(index)
                        ?: throw IllegalArgumentException("Actualiza las alertas para cargar esta foto.")
                    val split = picture.lastIndexOf('@')
                    val url = if (split >= 0) picture.substring(0, split) else picture
                    val key = if (split >= 0) picture.substring(split + 1) else ""
                    require(android.net.Uri.parse(url).scheme in setOf("https", "http"))
                    val tool = ThingIPCSdk.getTool() ?: throw IllegalStateException("No está disponible el servicio de imágenes.")
                    imageDownloads.execute {
                    if (done.get() || epoch != generation) return@execute
                    val finished = CountDownLatch(1)
                    try {
                    tool.downloadEncryptedImg(url, key, object : IThingResultCallback<Bitmap> {
                        override fun onSuccess(value: Bitmap?) {
                            if (done.get() || epoch != generation) { value?.recycle(); finished.countDown(); return }
                            if (value == null) { finished.countDown(); error("ALERT_IMAGE", "Esta alerta no tiene una imagen disponible."); return }
                            imageWorker.execute {
                                try {
                                    val limit = if (call.argument<Boolean>("thumbnail") != false) 480 else 2048
                                    val scale = minOf(1.0, limit.toDouble() / maxOf(value.width, value.height))
                                    val scaled = if (scale < 1) Bitmap.createScaledBitmap(value, (value.width * scale).toInt().coerceAtLeast(1), (value.height * scale).toInt().coerceAtLeast(1), true) else value
                                    val bytes = ByteArrayOutputStream().use { stream -> scaled.compress(Bitmap.CompressFormat.JPEG, 90, stream); stream.toByteArray() }
                                    if (scaled !== value) scaled.recycle()
                                    main.post {
                                        if (epoch != generation || !ThingHomeSdk.getUserInstance().isLogin) error("SESSION_CHANGED", "Inicia sesión para ver esta foto.")
                                        else if (done.compareAndSet(false, true)) result.success(bytes)
                                    }
                                } catch (_: Exception) { error("ALERT_IMAGE", "No se pudo mostrar la foto de esta alerta.") }
                                finally { value.recycle(); finished.countDown() }
                            }
                        }
                        override fun onError(code: String?, message: String?) {
                            finished.countDown()
                            error("ALERT_IMAGE", "La foto ya no está disponible o no se pudo descargar. Actualiza e inténtalo de nuevo.")
                        }
                    })
                    finished.await(35, TimeUnit.SECONDS)
                    } catch (_: Exception) { error("ALERT_IMAGE", "No se pudo cargar la foto de la alerta.") }
                    }
                }
                "sceneOptions" -> {
                    val b = bean(); val condition = call.argument<Boolean>("condition") == true
                    val key = "${b.devId}:$condition"
                    val cb = object : IThingResultCallback<List<TaskListBean>> {
                        override fun onSuccess(value: List<TaskListBean>?) { main.post {
                            if (epoch != generation) { success(); return@post }
                            val ids = value.orEmpty().map { it.dpId.toString() }.toSet()
                            options[key] = ids
                            success(ids.toList())
                        } }
                        override fun onError(code: String?, message: String?) = error(code, message)
                    }
                    if (condition) ThingHomeSdk.getSceneManagerInstance().getDeviceConditionOperationList(b.devId, cb)
                    else ThingHomeSdk.getSceneManagerInstance().getDeviceTaskOperationList(b.devId, cb)
                }
                "listScenes" -> {
                    val id = homeId()
                    ThingHomeSdk.getSceneManagerInstance().getSceneList(id, object : IThingResultCallback<List<SceneBean>> {
                        override fun onSuccess(value: List<SceneBean>?) { main.post {
                            if (epoch == generation) scenes[id] = value.orEmpty().associateBy { it.id }
                            success(value.orEmpty().map { mapOf("id" to it.id, "name" to it.name, "enabled" to it.isEnabled, "automatic" to !it.conditions.isNullOrEmpty()) })
                        } }
                        override fun onError(code: String?, message: String?) = error(code, message)
                    })
                }
                "createScene" -> {
                    val id = homeId(); val name = text("name").trim(); require(name.length <= 50)
                    val actions = call.argument<List<Map<String, Any?>>>("actions").orEmpty()
                    require(actions.size in 1..20) { "Agrega al menos una acción." }
                    val conditions = mutableListOf<SceneCondition>()
                    val condition = call.argument<Map<String, Any?>>("condition")
                    if (condition != null) {
                        val d = device(condition["deviceId"] as String); val p = condition["pointId"] as String
                        require(options["${d.devId}:true"]?.contains(p) == true) { "Vuelve a elegir la condición." }
                        val value = validate(d, p, condition["value"], false)
                        val rule = if (value is Boolean) BoolRule.newInstance("dp$p", value) else EnumRule.newInstance("dp$p", value as String)
                        conditions.add(SceneCondition.createDevCondition(d, p, rule))
                    }
                    val tasks = actions.map { a ->
                        val d = device(a["deviceId"] as String); val p = a["pointId"] as String
                        require(condition?.get("deviceId") != d.devId) { "Elige un dispositivo diferente para la acción y la condición." }
                        require(options["${d.devId}:false"]?.contains(p) == true) { "Vuelve a elegir la acción." }
                        SceneTask.createDpTask(d.devId, hashMapOf(p to validate(d, p, a["value"], true)))
                    }
                    ThingHomeSdk.getSceneManagerInstance().createScene(id, name, false, "", conditions, tasks, SceneBean.MATCH_TYPE_AND, object : IThingResultCallback<SceneBean> {
                        override fun onSuccess(value: SceneBean?) = success()
                        override fun onError(code: String?, message: String?) = error(code, message)
                    })
                }
                "sceneAction" -> {
                    val home = homeId(); val id = text("sceneId")
                    val scene = scenes[home]?.get(id) ?: throw IllegalArgumentException("Actualiza tus escenas.")
                    val instance = ThingHomeSdk.newSceneInstance(id)
                    val cb = object : IResultCallback {
                        override fun onSuccess() { instance.onDestroy(); success() }
                        override fun onError(code: String?, message: String?) { instance.onDestroy(); error(code, message) }
                    }
                    when (text("action")) {
                        "run" -> { require(scene.conditions.isNullOrEmpty()); instance.executeScene(cb) }
                        "enable" -> instance.enableScene(id, cb)
                        "disable" -> instance.disableScene(id, cb)
                        "delete" -> instance.deleteSceneWithHomeId(home, cb)
                        else -> throw IllegalArgumentException("Acción desconocida.")
                    }
                }
                "listTimers" -> {
                    val b = bean()
                    ThingHomeSdk.getTimerInstance().getTimerList("novanet", b.devId, TimerDeviceTypeEnum.DEVICE, object : IThingDataCallback<TimerTask> {
                        override fun onSuccess(value: TimerTask?) { main.post {
                            val list = value?.timerList.orEmpty()
                            if (epoch == generation) timers[b.devId] = list.map { it.timerId }.toSet()
                            success(list.map { mapOf("id" to it.timerId, "time" to it.time, "loops" to it.loops, "enabled" to it.isOpen, "name" to it.remark) })
                        } }
                        override fun onError(code: String?, message: String?) = error(code, message)
                    })
                }
                "saveTimer" -> {
                    val b = bean(); val p = text("pointId"); val value = validate(b, p, call.argument<Any>("value"), true)
                    val time = text("time"); val loops = text("loops"); val name = text("name").trim()
                    require(time.matches(Regex("([01][0-9]|2[0-3]):[0-5][0-9]")) && loops.matches(Regex("[01]{7}")) && name.length <= 50)
                    val builder = ThingTimerBuilder.Builder().taskName("novanet").devId(b.devId).deviceType(TimerDeviceTypeEnum.DEVICE)
                        .actions(JSON.toJSONString(mapOf("time" to time, "dps" to mapOf(p to value)))).loops(loops).status(1).appPush(false).aliasName(name)
                    val id = call.argument<String>("timerId")
                    if (id != null) { require(timers[b.devId]?.contains(id) == true); builder.timerId(id.toLong()); ThingHomeSdk.getTimerInstance().updateTimer(builder.build(), callback) }
                    else ThingHomeSdk.getTimerInstance().addTimer(builder.build(), callback)
                }
                "timerAction" -> {
                    val b = bean(); val id = text("timerId"); require(timers[b.devId]?.contains(id) == true) { "Actualiza tus horarios." }
                    val action = when(text("action")) { "enable" -> TimerUpdateEnum.OPEN; "disable" -> TimerUpdateEnum.CLOSE; "delete" -> TimerUpdateEnum.DELETE; else -> throw IllegalArgumentException("Acción desconocida.") }
                    ThingHomeSdk.getTimerInstance().updateTimerStatus(b.devId, TimerDeviceTypeEnum.DEVICE, listOf(id), action, callback)
                }
                "firmwareInfo", "updateFirmware" -> {
                    val b = bean()
                    val service = ota.getOrPut(b.devId) { ThingHomeSdk.newOTAServiceInstance(b.devId) }
                    if (call.method == "firmwareInfo") service.getFirmwareUpgradeInfo(object : IGetOtaInfoCallback {
                        override fun onSuccess(value: List<UpgradeInfoBean>?) { main.post {
                            if (epoch == generation) firmware[b.devId] = value.orEmpty()
                            success(value.orEmpty().map { mapOf("current" to it.currentVersion, "version" to it.version, "description" to it.desc, "available" to (it.upgradeStatus == 1 && it.canUpgrade != false), "status" to it.upgradeStatus, "remind" to it.remind) })
                        } }
                        override fun onFailure(code: String?, message: String?) = error(code, message)
                    }) else {
                        require(b.isOnline) { "El dispositivo debe estar en línea." }
                        require(call.argument<Boolean>("confirmed") == true) { "Confirma la actualización." }
                        require(b.devId !in updating) { "La actualización ya está en curso." }
                        require(firmware[b.devId]?.any { it.upgradeStatus == 1 && it.canUpgrade != false } == true) { "Busca actualizaciones primero." }
                        val updates = firmware.getValue(b.devId).filter { it.upgradeStatus == 1 && it.canUpgrade != false }
                        val check = service.preCheckDeviceCanBeUpgrade(updates)
                        require(check == null || check.isResult) { "El dispositivo no permite actualizar en este momento. Revisa su conexión y batería." }
                        val completed = mutableSetOf<Int>()
                        service.registerDevOTAListener(object : IDevOTAListener {
                            override fun firmwareUpgradeStatus(value: com.thingclips.smart.device.bean.ThingDevUpgradeStatusBean?) { main.post {
                                if (epoch != generation || value == null) return@post
                                val state = when (value.status) {
                                    com.thingclips.sdk.device.enums.DevUpgradeStatusEnum.SUCCESS -> {
                                        completed.add(value.firmwareType)
                                        if (completed.containsAll(updates.map { it.type })) "complete" else "updating"
                                    }
                                    com.thingclips.sdk.device.enums.DevUpgradeStatusEnum.FAILURE,
                                    com.thingclips.sdk.device.enums.DevUpgradeStatusEnum.TIMEOUT -> "error"
                                    else -> "updating"
                                }
                                if (state in setOf("complete", "error")) updating.remove(b.devId)
                                emit(mapOf("event" to "firmware", "deviceId" to b.devId, "state" to state, "progress" to value.progress))
                            } }
                        })
                        updating.add(b.devId)
                        try { service.startFirmwareUpgrade(updates); firmware.remove(b.devId); success() } catch (e: Exception) { updating.remove(b.devId); throw e }
                    }
                }
            }
        } catch (e: Exception) { error("TUYA_FEATURE", e.message) }
        catch (e: LinkageError) { error("TUYA_COMPONENT", "Esta función no está disponible en este dispositivo.") }
    }

    private fun validate(b: DeviceBean, id: String, value: Any?, writable: Boolean): Any {
        val p = tuyaDeviceSchema(b).values.firstOrNull { it.id == id } ?: throw IllegalArgumentException("Función no disponible.")
        require(!writable || p.mode in setOf("rw", "wo"))
        require(!Regex("ptz|restart|format|reset|unlock|initiative|vcall").containsMatchIn(p.code)) { "Esta función requiere control manual." }
        val schema = JSON.parseObject(p.property)
        when (schema.getString("type").lowercase()) {
            "bool", "boolean" -> require(value is Boolean)
            "enum" -> require(value is String && schema.getJSONArray("range").contains(value))
            else -> throw IllegalArgumentException("Elige un interruptor o una opción compatible.")
        }
        return value!!
    }
}
