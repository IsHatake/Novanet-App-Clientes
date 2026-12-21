package com.prestaditonovanet.novanet

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.View
import android.view.Gravity
import android.widget.FrameLayout
import androidx.core.content.ContextCompat
import com.thingclips.smart.android.camera.sdk.ThingIPCSdk
import com.thingclips.smart.camera.camerasdk.bean.ThingVideoFrameInfo
import com.thingclips.smart.camera.camerasdk.thingplayer.callback.AbsP2pCameraListener
import com.thingclips.smart.camera.camerasdk.thingplayer.callback.OperationDelegateCallBack
import com.thingclips.smart.camera.middleware.p2p.IThingSmartCameraP2P
import com.thingclips.smart.camera.middleware.widget.AbsVideoViewCallback
import com.thingclips.smart.camera.middleware.widget.ThingCameraView
import com.thingclips.smart.sdk.bean.DeviceBean
import com.thingclips.smart.home.sdk.callback.IThingResultCallback
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.nio.ByteBuffer
import java.util.concurrent.atomic.AtomicBoolean

class TuyaCameraFactory(
    activity: Activity,
    private val messenger: BinaryMessenger,
    authorize: (String) -> DeviceBean
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    private var activity: Activity? = activity
    private var authorize: ((String) -> DeviceBean)? = authorize
    private val views = mutableSetOf<TuyaCameraView>()
    fun attach(owner: Activity, access: (String) -> DeviceBean) {
        if (activity !== owner) disposeAll()
        activity = owner; authorize = access
    }
    fun detach(owner: Activity) { if (activity === owner) { disposeAll(); activity = null; authorize = null } }
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val id = (args as? Map<*, *>)?.get("deviceId") as? String ?: ""
        return TuyaCameraView(checkNotNull(activity), messenger, viewId, id, checkNotNull(authorize)) { views.remove(it) }.also { views.add(it) }
    }
    fun pauseAll(owner: Activity) { if (activity === owner) views.toList().forEach { it.pause() } }
    fun disposeAll() { views.toList().forEach { it.dispose() }; views.clear() }
}

class TuyaCameraView(
    private val activity: Activity,
    messenger: BinaryMessenger,
    viewId: Int,
    private val deviceId: String,
    private val authorize: (String) -> DeviceBean,
    private val onDisposed: (TuyaCameraView) -> Unit
) : PlatformView {
    private val handler = Handler(Looper.getMainLooper())
    private val root = FrameLayout(activity).apply { setBackgroundColor(Color.BLACK) }
    private val channel = MethodChannel(messenger, "novanet/tuya_camera_$viewId")
    private val media = TuyaCameraMedia(activity) { if (playing) status("playing") }
    private var camera: IThingSmartCameraP2P<Any>? = null
    private var render: ThingCameraView? = null
    private var listener: AbsP2pCameraListener? = null
    @Volatile private var generation = 0
    private var requestTag = 0
    private var disposed = false
    private var closing = false
    private var afterClose: (() -> Unit)? = null
    private var timeout: Runnable? = null
    private var playing = false
    private var muted = true
    private var talking = false
    private var audioBusy = false
    private var outgoing: TuyaOutgoingCall? = null
    private var callState = "idle"
    private var sharingVideo = false
    private var videoCallSupported = false
    private var callSetupTimeout: Runnable? = null
    private var localPreview: TuyaLocalPreview? = null
    private var previewHealth: TuyaPreviewHealth? = null
    private var healthCheck: Runnable? = null
    private var recoveryAttempts = 0
    private val waitingForFrames = AtomicBoolean(false)

    private val policyCheck = object : Runnable {
        override fun run() {
            if (disposed) return
            if (playing || outgoing?.active == true) {
                TuyaAccessPolicy.read(deviceId, fresh = true) { policy, error ->
                    if (!disposed && (playing || outgoing?.active == true)) {
                        if (policy == null) fail(error ?: TuyaAccessPolicy.unavailable)
                        else if (policy.denies("video") ||
                            (policy.denies("audio") && (!muted || talking || outgoing?.active == true)) ||
                            (policy.denies("capture") && media.recording)) fail(TuyaAccessPolicy.restricted)
                    }
                    if (!disposed) handler.postDelayed(this, 15_000)
                }
            } else handler.postDelayed(this, 15_000)
        }
    }

    init {
        handler.postDelayed(policyCheck, 15_000)
        channel.setMethodCallHandler { call, result ->
            val action = TuyaAccessPolicy.cameraAction(call)
            if (action == null) handleCall(call, result)
            else TuyaAccessPolicy.authorize(listOf(deviceId), action, result) { handleCall(call, result) }
        }
    }

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
            try {
                if (disposed) { result.error("CAMERA_CLOSED", "La vista de cámara se cerró.", null); return }
                when (call.method) {
                    "play" -> {
                        val quality = call.argument<Int>("quality") ?: 2
                        require(quality == 2 || quality == 4)
                        play(quality, call.argument<Int>("requestId") ?: 0)
                        result.success(null)
                    }
                    "stop" -> { pause(); result.success(null) }
                    "previewHealth" -> result.success(previewHealth?.stats(SystemClock.elapsedRealtime()))
                    "mediaStoragePermission" -> result.success(media.needsStoragePermission)
                    "capture", "record" -> {
                        authorize(deviceId)
                        require(playing && camera != null) { "Inicia primero el video." }
                        if (call.method == "capture") media.capture(camera!!, result) else media.toggle(camera!!, result)
                    }
                    "videoCallSupport" -> {
                        authorize(deviceId)
                        val service = ThingIPCSdk.getVideoCall()
                        if (service == null) { result.success(false); return }
                        val done = AtomicBoolean(false)
                        val deadline = Runnable { if (done.compareAndSet(false, true)) result.error("CALL_SUPPORT_TIMEOUT", "No se pudo consultar la videollamada.", null) }
                        handler.postDelayed(deadline, 10_000)
                        service.fetchSupportVideoCall(deviceId, object : IThingResultCallback<Boolean> {
                            override fun onSuccess(value: Boolean?) { handler.post { if (done.compareAndSet(false, true)) { handler.removeCallbacks(deadline); videoCallSupported = value == true; result.success(videoCallSupported) } } }
                            override fun onError(code: String?, message: String?) { handler.post { if (done.compareAndSet(false, true)) { handler.removeCallbacks(deadline); result.error("CALL_SUPPORT_FAILED", "No se pudo consultar la videollamada.", null) } } }
                        })
                    }
                    "videoCall" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        if (enabled) {
                            require(videoCallSupported) { "Esta cámara no ha confirmado compatibilidad con videollamadas." }
                            require(playing && camera != null && !audioBusy && !talking) { "Detén el micrófono antes de iniciar la videollamada." }
                            authorize(deviceId)
                            require(ContextCompat.checkSelfPermission(activity, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED && ContextCompat.checkSelfPermission(activity, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) { "Permite cámara y micrófono para videollamar." }
                            check(outgoing?.active != true) { "Ya hay una llamada en curso." }
                            outgoing = TuyaOutgoingCall(deviceId, { startSendingVideo() }, { stopSendingVideo() }) { state, message ->
                                callState = state
                                if (playing) status("playing", message)
                            }.also { it.start() }
                        } else outgoing?.stop()
                        result.success(null)
                    }
                    "switchCamera" -> {
                        require(sharingVideo && camera != null) { "Inicia primero la videollamada." }
                        check(camera!!.switchCamera()) { "No se pudo cambiar la cámara del teléfono." }
                        result.success(null)
                    }
                    "callCamera" -> {
                        require(outgoing?.active == true && callState == "active" && playing && camera != null) { "Espera a que conecte la videollamada." }
                        require(!audioBusy) { "Espera a que termine el cambio anterior." }
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val session = camera!!
                        if (enabled) {
                            require(ContextCompat.checkSelfPermission(activity, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) { "Permite usar la cámara del teléfono." }
                            check(session.startVideoCapture()) { "No se pudo encender la cámara del teléfono." }
                            try {
                            localPreview?.let { it.visibility = View.VISIBLE; it.onResume() }
                            audioBusy = true
                            session.resumeVideoTalk(audioCallback(result, {
                                sharingVideo = true
                            }, {
                                session.stopVideoCapture()
                                localPreview?.let { it.onPause(); it.visibility = View.GONE }
                            }))
                            } catch (error: Exception) {
                                session.stopVideoCapture()
                                localPreview?.let { it.onPause(); it.visibility = View.GONE }
                                throw error
                            }
                        } else {
                            // Stop capture immediately, even if the peer never acknowledges pause.
                            session.stopVideoCapture()
                            localPreview?.let { it.onPause(); it.visibility = View.GONE }
                            sharingVideo = false; status("playing")
                            audioBusy = true
                            session.pauseVideoTalk(audioCallback(result, { sharingVideo = false }))
                        }
                    }
                    "mute" -> {
                        require(playing && camera != null) { "Inicia primero el video." }
                        require(!audioBusy) { "Espera a que termine el cambio de audio." }
                        val mute = call.argument<Boolean>("muted") ?: true
                        audioBusy = true
                        camera!!.setMute(if (mute) 1 else 0, audioCallback(result, { muted = mute }))
                    }
                    "talk" -> {
                        require(outgoing?.active != true || callState == "active") { "Espera a que conecte la videollamada." }
                        require(playing && camera != null) { "Inicia primero el video." }
                        require(!audioBusy) { "Espera a que termine el cambio de audio." }
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        if (enabled) require(ContextCompat.checkSelfPermission(activity, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) { "Permite el acceso al micrófono para hablar." }
                        audioBusy = true
                        val callback = audioCallback(result, { talking = enabled })
                        if (enabled) camera!!.startAudioTalk(callback) else camera!!.stopAudioTalk(callback)
                    }
                    else -> result.notImplemented()
                }
            } catch (error: Exception) { audioBusy = false; result.error("CAMERA_OPERATION_FAILED", error.message ?: "No se pudo controlar la cámara.", null) }
            catch (error: LinkageError) { audioBusy = false; result.error("CAMERA_COMPONENT_FAILED", "No se pudo cargar el componente de video de la cámara.", null) }
    }

    override fun getView(): View = root

    private fun status(state: String, message: String? = null) {
        if (!disposed) channel.invokeMethod("status", mapOf("state" to state, "message" to message, "muted" to muted, "talking" to talking, "requestId" to requestTag, "callState" to callState, "sharingVideo" to sharingVideo, "recording" to media.recording))
    }

    private fun startSendingVideo() {
        val session = camera ?: return
        val owner = outgoing ?: return
        val epoch = generation
        if (!owner.active || !playing) return
        fun step(action: () -> Unit) = object : OperationDelegateCallBack {
            override fun onSuccess(sessionId: Int, requestId: Int, data: String?) { handler.post {
                if (!disposed && epoch == generation && outgoing === owner && owner.active) try { action() } catch (_: Exception) { owner.stop("No se pudo encender la cámara del teléfono.") }
            } }
            override fun onFailure(sessionId: Int, requestId: Int, error: Int) { handler.post { if (outgoing === owner && owner.active) owner.stop("No se pudo establecer la videollamada ($error).") } }
        }
        callSetupTimeout = Runnable { if (owner.active && !sharingVideo) owner.stop("No se pudo establecer la videollamada a tiempo.") }.also { handler.postDelayed(it, 15_000) }
        try {
            val local = localPreview ?: TuyaLocalPreview(activity).also {
                localPreview = it
                val density = activity.resources.displayMetrics.density
                root.addView(it, FrameLayout.LayoutParams((76 * density).toInt(), (88 * density).toInt(), Gravity.BOTTOM or Gravity.END).apply {
                    bottomMargin = (12 * density).toInt(); marginEnd = (12 * density).toInt()
                })
                session.generateCameraView(it)
            }
            local.visibility = View.VISIBLE
            local.onResume()
            check(session.startVideoCapture())
            session.startVideoTalk(step {
                session.startAudioTalk(step {
                    talking = true
                    session.setMute(0, step {
                        muted = false; sharingVideo = true; callState = "active"
                        callSetupTimeout?.let { handler.removeCallbacks(it) }; callSetupTimeout = null
                        status("playing")
                    })
                })
            })
        } catch (_: Exception) { owner.stop("No se pudo encender la cámara del teléfono.") }
    }

    private fun stopSendingVideo() {
        callSetupTimeout?.let { handler.removeCallbacks(it) }; callSetupTimeout = null
        sharingVideo = false; talking = false; muted = true
        localPreview?.let { it.onPause(); it.visibility = View.GONE }
        camera?.let { session ->
            try { session.stopVideoCapture() } catch (_: Exception) { }
            val ignored = object : OperationDelegateCallBack {
                override fun onSuccess(sessionId: Int, requestId: Int, data: String?) { }
                override fun onFailure(sessionId: Int, requestId: Int, error: Int) { }
            }
            try { session.stopVideoTalk(ignored); session.stopAudioTalk(ignored); session.setMute(1, ignored) } catch (_: Exception) { }
        }
    }

    private fun play(quality: Int, request: Int, recovering: Boolean = false) {
        if (!recovering) recoveryAttempts = 0
        requestTag = request
        val epoch = ++generation
        status("connecting")
        closeSession {
            if (disposed || epoch != generation) return@closeSession
            try {
                val bean = authorize(deviceId)
                check(bean.isOnline == true) { "La cámara está sin conexión." }
                val core = ThingIPCSdk.getCameraInstance() ?: throw IllegalStateException("No está disponible el servicio de cámaras.")
                check(core.isIPCDevice(deviceId)) { "Este dispositivo no admite el visor de cámaras." }
                check(core.getP2PType(deviceId) != 1) { "El firmware de esta cámara utiliza una conexión de video antigua que requiere actualización del fabricante." }
                core.setLogEnabled(false)
                @Suppress("UNCHECKED_CAST")
                val session = core.createCameraP2P(deviceId) as? IThingSmartCameraP2P<Any>
                    ?: throw IllegalStateException("No se pudo crear la conexión de video.")
                camera = session
                val health = TuyaPreviewHealth(SystemClock.elapsedRealtime())
                previewHealth = health
                waitingForFrames.set(false)
                val frameReported = AtomicBoolean(false)
                fun firstFrame() {
                    if (epoch != generation || disposed) return
                    health.frame(SystemClock.elapsedRealtime())
                    if (frameReported.compareAndSet(false, true)) handler.post {
                        if (camera === session && epoch == generation && !disposed) {
                            timeout?.let { handler.removeCallbacks(it) }; timeout = null
                            playing = true
                            status("playing")
                            monitorPreview(epoch, quality, request, session, health)
                        }
                    }
                    else if (waitingForFrames.compareAndSet(true, false)) handler.post {
                        if (epoch == generation && camera === session && !disposed) status("playing")
                    }
                }
                listener = object : AbsP2pCameraListener() {
                    override fun onSessionStatusChanged(camera: Any?, sessionId: Int, sessionStatus: Int) {
                        if (sessionStatus < 0) handler.post {
                            if (epoch == generation) fail("La conexión con la cámara se interrumpió ($sessionStatus).")
                        }
                    }
                    override fun onReceiveVideoFrameData(sessionId: Int, y: ByteBuffer?, u: ByteBuffer?, v: ByteBuffer?, info: ThingVideoFrameInfo?, camera: Any?) {
                        // onReceiveFrameYUVData is sampled by SDK timestamp
                        // (roughly once per second); this callback sees each
                        // decoded frame without copying its pixel buffers.
                        firstFrame()
                    }
                }
                session.registerP2PCameraListener(listener)
                val video = ThingCameraView(activity)
                render = video
                video.setViewCallback(object : AbsVideoViewCallback() {
                    override fun onCreated(view: Any?) { handler.post {
                        if (disposed || epoch != generation || view == null || camera !== session) return@post
                        try {
                            session.generateCameraView(view)
                            session.connect(deviceId, callback(epoch, {
                                session.startPreview(quality, callback(epoch, { if (!playing) status("buffering") }, "No se pudo iniciar el video"))
                            }, "No se pudo conectar con la cámara"))
                        } catch (error: Exception) { fail("No se pudo abrir la conexión de video.") }
                    } }
                })
                root.addView(video, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
                timeout = Runnable { if (epoch == generation) fail("La cámara no respondió a tiempo. Revisa su conexión e inténtalo de nuevo.") }.also { handler.postDelayed(it, 35_000) }
                video.createVideoView(deviceId)
            } catch (error: Exception) { fail(error.message ?: "No se pudo abrir la cámara.") }
            catch (error: LinkageError) { fail("No se pudo cargar el componente de video de la cámara.") }
        }
    }

    private fun monitorPreview(epoch: Int, quality: Int, request: Int, session: IThingSmartCameraP2P<Any>, health: TuyaPreviewHealth) {
        healthCheck = object : Runnable {
            override fun run() {
                if (disposed || epoch != generation || camera !== session) return
                val now = SystemClock.elapsedRealtime()
                val protectedSession = outgoing?.active == true || talking || media.recording || audioBusy
                if (health.shouldReconnect(now) && !protectedSession) {
                    if (recoveryAttempts < 2) {
                        recoveryAttempts++
                        play(quality, request, recovering = true)
                    } else fail("El video dejó de recibir imágenes. Revisa la conexión de la cámara y vuelve a intentarlo.")
                    return
                }
                if (!protectedSession && health.stalled(now) && waitingForFrames.compareAndSet(false, true)) status("buffering")
                handler.postDelayed(this, 3_000)
            }
        }.also { handler.postDelayed(it, 3_000) }
    }

    // SDK callbacks may run on its worker threads. Queue subsequent API calls on
    // the main thread instead of re-entering the SDK from within a callback.
    private fun callback(epoch: Int, success: () -> Unit, failure: String) = object : OperationDelegateCallBack {
        override fun onSuccess(sessionId: Int, requestId: Int, data: String?) { handler.post {
            if (!disposed && epoch == generation) try { success() } catch (error: Exception) { fail(failure) }
        } }
        override fun onFailure(sessionId: Int, requestId: Int, error: Int) { handler.post { if (!disposed && epoch == generation) fail("$failure ($error).") } }
    }

    private fun audioCallback(result: MethodChannel.Result, update: () -> Unit, failed: () -> Unit = {}): OperationDelegateCallBack {
        val epoch = generation
        val activeCall = outgoing?.takeIf { it.active }
        fun current() = epoch == generation && (activeCall == null || outgoing === activeCall && activeCall.active)
        val done = AtomicBoolean(false)
        val deadline = Runnable {
            if (done.compareAndSet(false, true)) {
                if (current()) audioBusy = false
                if (current()) failed()
                result.error("CAMERA_AUDIO_TIMEOUT", "La cámara no respondió al cambio de audio.", null)
                // Stop capture even if an SDK callback never arrives.
                if (current()) pause()
            }
        }
        handler.postDelayed(deadline, 12_000)
        return object : OperationDelegateCallBack {
            override fun onSuccess(sessionId: Int, requestId: Int, data: String?) { handler.post {
                if (!done.compareAndSet(false, true)) return@post
                handler.removeCallbacks(deadline); if (current()) audioBusy = false
                if (!disposed && current() && playing) { update(); status("playing"); result.success(null) }
                else result.error("CAMERA_CLOSED", "La reproducción se detuvo.", null)
            } }
            override fun onFailure(sessionId: Int, requestId: Int, error: Int) { handler.post {
                if (!done.compareAndSet(false, true)) return@post
                handler.removeCallbacks(deadline); if (current()) audioBusy = false
                if (current()) failed()
                result.error("CAMERA_AUDIO_FAILED", "No se pudo cambiar el audio ($error).", null)
            } }
        }
    }

    private fun fail(message: String) {
        generation++
        closeSession()
        status("error", message)
    }
    fun pause() {
        generation++
        closeSession()
        status("stopped")
    }

    private fun closeSession(next: (() -> Unit)? = null) {
        healthCheck?.let { handler.removeCallbacks(it) }; healthCheck = null
        waitingForFrames.set(false)
        outgoing?.stop(); outgoing = null; callState = "idle"
        afterClose = next
        if (closing) return
        timeout?.let { handler.removeCallbacks(it) }; timeout = null
        val old = camera
        camera = null
        playing = false; muted = true; talking = false; audioBusy = false
        render?.onPause(); render = null; localPreview?.onPause(); localPreview = null; root.removeAllViews()
        if (old == null) { val action = afterClose; afterClose = null; action?.invoke(); return }
        closing = true
        val oldListener = listener; listener = null
        val done = AtomicBoolean(false)
        lateinit var fallback: Runnable
        fun finish() {
            if (!done.compareAndSet(false, true)) return
            handler.removeCallbacks(fallback)
            try { if (oldListener != null) old.removeOnP2PCameraListener(oldListener); old.destroyP2P() } catch (_: Exception) { }
            closing = false
            val action = afterClose; afterClose = null
            if (!disposed) action?.invoke()
        }
        fun cleanupCallback(action: () -> Unit) = object : OperationDelegateCallBack {
            override fun onSuccess(sessionId: Int, requestId: Int, data: String?) { handler.post { if (!done.get()) try { action() } catch (_: Exception) { finish() } } }
            override fun onFailure(sessionId: Int, requestId: Int, error: Int) { handler.post { if (!done.get()) try { action() } catch (_: Exception) { finish() } } }
        }
        fallback = Runnable { finish() }
        media.close(old) {
        handler.postDelayed(fallback, 4_000)
        try {
            if (oldListener != null) old.removeOnP2PCameraListener(oldListener)
            old.stopAudioTalk(cleanupCallback {
                old.stopPreview(cleanupCallback { old.disconnect(cleanupCallback { finish() }) })
            })
        } catch (_: Exception) { finish() }
        }
    }

    override fun dispose() {
        if (disposed) return
        disposed = true; generation++
        handler.removeCallbacks(policyCheck)
        closeSession()
        channel.setMethodCallHandler(null)
        onDisposed(this)
    }
}
