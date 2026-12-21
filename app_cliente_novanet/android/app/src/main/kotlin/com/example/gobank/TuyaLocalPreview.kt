package com.prestaditonovanet.novanet

import android.content.Context
import com.thingclips.smart.camera.camerasdk.bean.ThingAudioFrameInfo
import com.thingclips.smart.camera.camerasdk.bean.ThingVideoFrameInfo
import com.thingclips.smart.camera.camerasdk.thingplayer.callback.IRegistorIOTCListener
import com.thingclips.smart.ipc.yuv.monitor.YUVMonitorTextureView
import java.nio.ByteBuffer

/** Renders only the phone frames, never the remote IPC frames. */
internal class TuyaLocalPreview(context: Context) : YUVMonitorTextureView(context, null), IRegistorIOTCListener {
    override fun receiveLocalVideoFrame(sessionId: Int, y: ByteBuffer?, u: ByteBuffer?, v: ByteBuffer?, width: Int, height: Int) {
        if (y != null && u != null && v != null) updateFrameYUVData(y, u, v, width, height)
    }
    override fun receiveFrameYUVData(sessionId: Int, y: ByteBuffer?, u: ByteBuffer?, v: ByteBuffer?, info: ThingVideoFrameInfo?, camera: Any?) { }
    override fun receivePCMData(sessionId: Int, pcm: ByteBuffer?, info: ThingAudioFrameInfo?, camera: Any?) { }
    override fun onSessionStatusChanged(camera: Any?, sessionId: Int, status: Int) { }
}
