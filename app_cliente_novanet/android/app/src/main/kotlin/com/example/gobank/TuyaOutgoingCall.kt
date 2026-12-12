package com.prestaditonovanet.novanet

import android.os.Handler
import android.os.Looper
import com.thingclips.smart.android.camera.sdk.ThingIPCSdk
import com.thingclips.smart.call.module.api.bean.ThingCall
import com.thingclips.smart.call.module.api.bean.ThingTargetState
import com.thingclips.smart.call.module.api.ui.ICallInterface
import com.thingclips.smart.call.module.api.ui.ICallInterfaceListener
import com.thingclips.smart.call.module.api.ui.ICallInterfaceProvider
import java.lang.ref.WeakReference

/** Outgoing calls only. Capture begins after the remote party answers. */
internal class TuyaOutgoingCall(
    private val deviceId: String,
    private val answered: () -> Unit,
    private val ended: () -> Unit,
    private val changed: (String, String?) -> Unit
) : ICallInterface {
    private val handler = Handler(Looper.getMainLooper())
    override var call: ThingCall? = null
    override var listener: ICallInterfaceListener? = null
    var active = false
        private set
    private var accepted = false
    private val deadline = Runnable { stop("La llamada no fue atendida.") }

    fun start() {
        val service = checkNotNull(ThingIPCSdk.getVideoCall())
        check(!active && service.canLaunchCall()) { "Ya hay una llamada en curso." }
        active = true
        val weak = WeakReference(this)
        // The SDK retains providers globally, so do not retain an Activity here.
        service.registerCallModuleProvider("screen_ipc", object : ICallInterfaceProvider {
            override fun launchUI(call: ThingCall) {
                weak.get()?.let { owner -> owner.handler.post { owner.bind(call) } }
            }
        })
        service.registerMessageHandler()
        changed("calling", null)
        handler.postDelayed(deadline, 35_000)
        try {
            service.launchCall(deviceId, 30L, mapOf(
                "bizType" to "screen_ipc", "channelType" to 2,
                "category" to "sp_dpsxj", "keepConnect" to false
            ), {}, { handler.post { if (active) stop("No se pudo iniciar la llamada. Puede estar ocupada o no haber sido atendida.") } })
        } catch (error: Exception) { stop("No se pudo iniciar la videollamada."); throw error }
    }

    private fun bind(value: ThingCall) {
        if (value.targetId != deviceId || !value.outgoing) return
        call = value
        ThingIPCSdk.getVideoCall()?.launchUISuccess(value, this)
        if (!active) { listener?.hangupClick(); listener?.onViewDestroy(); listener = null; call = null; return }
        listener?.onStartConnect()
        listener?.onConnect(true) // The existing live viewer already owns P2P.
        callUpdate(value)
    }

    override fun callStart(call: ThingCall) { handler.post { if (active) changed("calling", null) } }
    override fun callCancel(call: ThingCall) { handler.post { if (this.call?.sessionId == call.sessionId) stop() } }
    override fun callUpdate(call: ThingCall) { handler.post {
        if (!active || this.call?.sessionId != call.sessionId) return@post
        this.call = call
        when (call.targetState) {
            ThingTargetState.ANSWER, ThingTargetState.ALREADY_ANSWERED -> {
                if (!accepted) {
                    accepted = true
                    handler.removeCallbacks(deadline)
                    changed("connecting", null)
                    answered()
                }
            }
            ThingTargetState.REJECT, ThingTargetState.ALREADY_REJECTED, ThingTargetState.BUSY -> stop("La llamada fue rechazada o la cámara está ocupada.")
            ThingTargetState.CANCEL, ThingTargetState.HANG_UP, ThingTargetState.STOP -> stop()
            ThingTargetState.OTHER_ANSWERED -> stop("La llamada fue atendida en otro dispositivo.")
            ThingTargetState.ERROR -> stop("La videollamada se interrumpió.")
            ThingTargetState.TIMEOUT -> stop("La llamada no fue atendida.")
            else -> {}
        }
    } }
    override fun timeout() { handler.post { if (active) stop("La llamada no fue atendida.") } }
    override fun yieldsToNewIncomingCall() = false
    override fun dismissByPreempt() { handler.post { stop() } }

    fun stop(message: String? = null) {
        val wasActive = active
        active = false; accepted = false
        handler.removeCallbacks(deadline)
        if (wasActive) ended()
        val old = listener; listener = null
        try { old?.hangupClick(); old?.onViewDestroy() } catch (_: Exception) { }
        call = null
        if (wasActive) {
            ThingIPCSdk.getVideoCall()?.unRegisterMessageHandler()
            changed("idle", message)
        }
    }
}
