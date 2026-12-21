package com.prestaditonovanet.novanet

import android.media.MediaDataSource
import android.media.MediaPlayer
import android.view.Surface
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry

// El MP4 ya fue autorizado por el chat. MediaPlayer lee en memoria sin crear un
// archivo, exponer la URL con el ticket ni cambiar la validación HTTPS de Android.
private class VideoBytes(private val bytes: ByteArray) : MediaDataSource() {
    override fun getSize() = bytes.size.toLong()
    override fun close() = Unit
    override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
        if (size == 0) return 0
        if (position < 0 || position >= bytes.size) return -1
        val start = position.toInt()
        val count = minOf(size, bytes.size - start)
        bytes.copyInto(buffer, offset, start, start + count)
        return count
    }
}

internal class ChatVideo(private val engine: FlutterEngine) {
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "novanet/chat_video")
    private var player: MediaPlayer? = null
    private var texture: TextureRegistry.SurfaceTextureEntry? = null
    private var surface: Surface? = null
    private var session: Int? = null
    private var pending: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler { call, result ->
            val id = call.argument<Int>("id")
            if (id == null) return@setMethodCallHandler result.error("ID", "Falta el reproductor", null)
            if (call.method == "prepare") {
                val data = call.argument<ByteArray>("bytes")
                if (data == null || data.isEmpty() || data.size > 10 * 1024 * 1024) {
                    result.error("SIZE", "Video no válido", null)
                } else prepare(id, data, result)
                return@setMethodCallHandler
            }
            val current = player
            if (session != id || current == null) {
                result.success(null)
                return@setMethodCallHandler
            }
            try {
                when (call.method) {
                    "release" -> release()
                    "play" -> current.start()
                    "pause" -> current.pause()
                    "seek" -> current.seekTo(call.argument<Int>("position") ?: 0)
                    "position" -> {
                        result.success(mapOf("ms" to current.currentPosition, "playing" to current.isPlaying))
                        return@setMethodCallHandler
                    }
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            } catch (_: IllegalStateException) {
                release()
                result.error("PLAYBACK", "No se pudo reproducir el video", null)
            }
        }
    }

    private fun prepare(id: Int, data: ByteArray, result: MethodChannel.Result) {
        release()
        session = id
        pending = result
        try {
            val entry = engine.renderer.createSurfaceTexture()
            texture = entry
            surface = Surface(entry.surfaceTexture())
            val current = MediaPlayer()
            player = current
            current.setSurface(surface)
            current.setOnErrorListener { mp, _, _ ->
                if (player === mp) release()
                true
            }
            current.setOnPreparedListener { mp ->
                if (player !== mp) return@setOnPreparedListener
                if (mp.videoWidth <= 0 || mp.videoHeight <= 0) {
                    release()
                    return@setOnPreparedListener
                }
                entry.surfaceTexture().setDefaultBufferSize(mp.videoWidth, mp.videoHeight)
                pending = null
                result.success(mapOf("texture" to entry.id(), "width" to mp.videoWidth,
                    "height" to mp.videoHeight, "duration" to mp.duration))
            }
            current.setDataSource(VideoBytes(data))
            current.prepareAsync()
        } catch (_: Exception) {
            release()
        }
    }

    fun release() {
        val previous = player
        player = null
        session = null
        previous?.release()
        surface?.release()
        texture?.release()
        surface = null
        texture = null
        pending?.error("VIDEO", "No se pudo preparar el video", null)
        pending = null
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        release()
    }
}
