package com.prestaditonovanet.novanet

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import androidx.activity.result.contract.ActivityResultContracts
import android.content.ContentValues
import android.content.Context
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

internal class ChatAndroid(private val activity: MainActivity) {
    private val context = activity.applicationContext
    private val saved = context.getSharedPreferences("chat_downloads", Context.MODE_PRIVATE)
    private val resolver = context.contentResolver
    private data class Pending(val key: String, val bytes: ByteArray, val result: MethodChannel.Result)
    private var pending: Pending? = null

    private val picker = activity.registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { response ->
        val request = pending ?: return@registerForActivityResult
        pending = null
        val uri = response.data?.data
        if (response.resultCode != android.app.Activity.RESULT_OK || uri == null) {
            request.result.success(null)
            return@registerForActivityResult
        }
        thread(name = "chat-save-as") {
            try {
                checkNotNull(resolver.openOutputStream(uri, "wt")).use { it.write(request.bytes) }
                runCatching { resolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION) }
                saved.edit().putString(request.key, uri.toString()).apply()
                request.result.success("la ubicación elegida")
            } catch (_: Exception) {
                request.result.error("SAVE_FAILED", "No se pudo guardar el archivo", null)
            }
        }
    }

    private fun saveAs(name: String, mime: String, request: Pending) {
        if (pending != null) {
            request.result.error("BUSY", "Hay otra descarga en curso", null)
            return
        }
        pending = request
        try {
            picker.launch(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = mime
                putExtra(Intent.EXTRA_TITLE, name)
            })
        } catch (_: ActivityNotFoundException) {
            pending = null
            request.result.error("SAVE_FAILED", "No se encontró un selector de archivos", null)
        }
    }

    private fun lookup(key: String, mime: String?, result: MethodChannel.Result) {
        val stored = saved.getString(key, null)
        if (stored == null) {
            result.success(false)
            return
        }
        thread(name = "chat-open") {
            val uri = Uri.parse(stored)
            val available = runCatching {
                resolver.openFileDescriptor(uri, "r")?.use { it.statSize != 0L } == true
            }.getOrDefault(false)
            if (!available) {
                saved.edit().remove(key).apply()
                result.success(false)
            } else if (mime == null) {
                result.success(true)
            } else activity.runOnUiThread {
                try {
                    activity.startActivity(Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(uri, mime)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    })
                    result.success(true)
                } catch (_: ActivityNotFoundException) {
                    result.error("NO_VIEWER", "No hay una aplicación para abrir este tipo de archivo.", null)
                } catch (_: SecurityException) {
                    result.error("OPEN_FAILED", "No se pudo abrir este archivo.", null)
                }
            }
        }
    }

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "novanet/chat").setMethodCallHandler { call, result ->
            when (call.method) {
                "local" -> {
                    val config = if (BuildConfig.DEBUG) {
                        try {
                            context.assets.open("chat-local.json").bufferedReader().use { it.readText() }
                        } catch (_: java.io.FileNotFoundException) { null }
                    } else null
                    result.success(config)
                }
                "disponible", "abrir" -> {
                    val key = call.argument<String>("id") ?: return@setMethodCallHandler result.success(false)
                    lookup(key, if (call.method == "abrir") call.argument<String>("tipo") else null, result)
                }
                "guardar" -> {
                    val key = call.argument<String>("id") ?: return@setMethodCallHandler result.success(null)
                    val name = call.argument<String>("nombre")?.substringAfterLast('/')?.substringAfterLast('\\')
                    val mime = call.argument<String>("tipo")
                    val bytes = call.argument<ByteArray>("bytes")
                    if (name.isNullOrBlank() || mime.isNullOrBlank() || bytes == null || bytes.isEmpty()) {
                        result.error("INVALID", "Adjunto incompleto", null)
                        return@setMethodCallHandler
                    }
                    val request = Pending(key, bytes, result)
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                        saveAs(name, mime, request)
                        return@setMethodCallHandler
                    }
                    thread(name = "chat-download") {
                        val values = ContentValues().apply {
                            put(MediaStore.Downloads.DISPLAY_NAME, name)
                            put(MediaStore.Downloads.MIME_TYPE, mime)
                            put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/Novanet")
                            put(MediaStore.Downloads.IS_PENDING, 1)
                        }
                        try {
                            val uri = checkNotNull(resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values))
                            try {
                                checkNotNull(resolver.openOutputStream(uri)).use { it.write(bytes) }
                                val done = ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }
                                check(resolver.update(uri, done, null, null) == 1)
                            } catch (error: Exception) {
                                runCatching { resolver.delete(uri, null, null) }
                                throw error
                            }
                            saved.edit().putString(key, uri.toString()).apply()
                            result.success("Descargas/Novanet")
                        } catch (_: Exception) {
                            activity.runOnUiThread { saveAs(name, mime, request) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
