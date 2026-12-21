package com.prestaditonovanet.novanet

import android.Manifest
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.core.content.ContextCompat
import com.thingclips.smart.camera.middleware.p2p.IThingSmartCameraP2P
import com.thingclips.smart.camera.camerasdk.thingplayer.callback.OperationDelegateCallBack
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/** Records the remote preview only. Phone camera/microphone are never started here. */
internal class TuyaCameraMedia(context: Context, private val changed: () -> Unit) {
    private val context = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    companion object { private val io = Executors.newSingleThreadExecutor() }
    private var file: File? = null
    private var pending = false
    var recording = false
        private set
    val needsStoragePermission: Boolean get() = Build.VERSION.SDK_INT < 29 &&
        ContextCompat.checkSelfPermission(context, Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED

    private fun output(extension: String) = File(context.getExternalFilesDir(Environment.DIRECTORY_MOVIES) ?: context.filesDir,
        "Novanet_${System.currentTimeMillis()}_${UUID.randomUUID().toString().take(6)}.$extension")

    fun capture(camera: IThingSmartCameraP2P<Any>, result: MethodChannel.Result) {
        check(!pending) { "Espera a que termine de guardar." }
        check(!needsStoragePermission) { "Permite guardar en el teléfono." }
        val target = output("jpg")
        pending = true
        val completion = callback({
            pending = false; export(target, result)
        }, { pending = false; target.delete(); result.error("CAPTURE_FAILED", "No se pudo obtener la captura.", null) })
        try { camera.snapshot(target.parent, target.name, context, completion) }
        catch (_: Exception) { completion.onFailure(0, 0, -1) }
    }

    fun toggle(camera: IThingSmartCameraP2P<Any>, result: MethodChannel.Result) {
        check(!pending) { "Espera a que termine de guardar." }
        check(!needsStoragePermission) { "Permite guardar en el teléfono." }
        if (recording) stop(camera) { saved ->
            if (saved == null) result.error("RECORD_FAILED", "No se pudo finalizar la grabación.", null)
            else export(saved, result)
        } else {
            val target = output("mp4")
            pending = true; file = target
            val completion = callback({
                pending = false; recording = true; changed(); result.success(null)
            }, {
                // A missing acknowledgement must not leave an orphan recorder.
                try { camera.stopRecordLocalMp4(object : OperationDelegateCallBack {
                    override fun onSuccess(sessionId: Int, requestId: Int, data: String?) { }
                    override fun onFailure(sessionId: Int, requestId: Int, error: Int) { }
                }) } catch (_: Exception) { }
                pending = false; file = null; target.delete(); changed(); result.error("RECORD_FAILED", "No se pudo iniciar la grabación.", null)
            })
            try { camera.startRecordLocalMp4(target.parent, target.name, context, completion) }
            catch (_: Exception) { completion.onFailure(0, 0, -1) }
        }
    }

    /** Called before destroying P2P on navigation, background and connection loss. */
    fun close(camera: IThingSmartCameraP2P<Any>, next: () -> Unit) {
        if (pending) { main.postDelayed({ close(camera, next) }, 100); return }
        if (recording || file != null) stop(camera) { saved ->
            if (saved != null) export(saved, null)
            next()
        } else next()
    }

    private fun stop(camera: IThingSmartCameraP2P<Any>, finished: (File?) -> Unit) {
        val target = file; file = null; recording = false; pending = true; changed()
        val completion = callback({ pending = false; finished(target) }, {
            pending = false; finished(null)
        })
        try { camera.stopRecordLocalMp4(completion) }
        catch (_: Exception) { completion.onFailure(0, 0, -1) }
    }

    private fun callback(ok: () -> Unit, fail: () -> Unit): OperationDelegateCallBack {
        val done = AtomicBoolean(false)
        val deadline = Runnable { if (done.compareAndSet(false, true)) fail() }
        main.postDelayed(deadline, 15_000)
        return object : OperationDelegateCallBack {
            override fun onSuccess(sessionId: Int, requestId: Int, data: String?) { main.post {
                if (done.compareAndSet(false, true)) { main.removeCallbacks(deadline); ok() }
            } }
            override fun onFailure(sessionId: Int, requestId: Int, error: Int) { main.post {
                if (done.compareAndSet(false, true)) { main.removeCallbacks(deadline); fail() }
            } }
        }
    }

    private fun export(source: File, result: MethodChannel.Result?) {
        io.execute {
            try {
                check(source.isFile && source.length() > 0) { "La cámara no entregó un archivo válido." }
                val video = source.extension == "mp4"
                val mime = if (video) "video/mp4" else "image/jpeg"
                val folder = if (video) Environment.DIRECTORY_MOVIES else Environment.DIRECTORY_PICTURES
                if (Build.VERSION.SDK_INT >= 29) {
                    val collection = if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                    val values = ContentValues().apply {
                        put(MediaStore.MediaColumns.DISPLAY_NAME, source.name)
                        put(MediaStore.MediaColumns.MIME_TYPE, mime)
                        put(MediaStore.MediaColumns.RELATIVE_PATH, "$folder/Novanet")
                        put(MediaStore.MediaColumns.IS_PENDING, 1)
                    }
                    val resolver = context.contentResolver
                    val uri = checkNotNull(resolver.insert(collection, values))
                    try {
                        checkNotNull(resolver.openOutputStream(uri)).use { out -> source.inputStream().use { it.copyTo(out) } }
                        values.clear(); values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                        resolver.update(uri, values, null, null)
                    } catch (e: Exception) { resolver.delete(uri, null, null); throw e }
                } else {
                    @Suppress("DEPRECATION") val directory = File(Environment.getExternalStoragePublicDirectory(folder), "Novanet")
                    check(directory.exists() || directory.mkdirs())
                    val target = File(directory, source.name)
                    source.copyTo(target)
                    MediaScannerConnection.scanFile(context, arrayOf(target.path), arrayOf(mime), null)
                }
                source.delete()
                main.post { result?.success("Guardado en la galería · Novanet") }
            } catch (e: Exception) {
                // Retain the private original when gallery export fails.
                main.post { result?.error("MEDIA_SAVE_FAILED", "No se pudo guardar en la galería. Revisa el espacio disponible.", null) }
            }
        }
    }
}
