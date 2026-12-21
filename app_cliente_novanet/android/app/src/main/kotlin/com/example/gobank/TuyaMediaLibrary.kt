package com.prestaditonovanet.novanet

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Size
import androidx.core.content.ContextCompat
import com.alibaba.fastjson.JSON
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/** Browses only the Novanet album, never the user's entire photo library. */
internal class TuyaMediaLibrary(private val activity: Activity) {
    companion object { private val io = Executors.newFixedThreadPool(2) }
    private val resolver = activity.applicationContext.contentResolver
    private val main = Handler(Looper.getMainLooper())
    private val allowed = ConcurrentHashMap<String, Boolean>()
    fun handles(method: String) = method in setOf("mediaLibraryList", "mediaLibraryImage", "mediaLibraryOpenVideo", "mediaLibraryPermission")
    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "mediaLibraryPermission") {
            result.success(Build.VERSION.SDK_INT < 29 && ContextCompat.checkSelfPermission(activity, Manifest.permission.READ_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED)
            return
        }
        if (call.method == "mediaLibraryOpenVideo") {
            try {
                val uri = call.argument<String>("uri")!!
                require(allowed[uri] == true) { "Actualiza la galería antes de abrir el video." }
                activity.startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(Uri.parse(uri), "video/mp4")
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                result.success(null)
            } catch (_: android.content.ActivityNotFoundException) { result.error("NO_VIDEO_PLAYER", "Instala un reproductor de video para abrir esta grabación.", null) }
            catch (_: Exception) { result.error("MEDIA_OPEN", "No se pudo abrir el video. Actualiza la galería.", null) }
            return
        }
        io.execute {
            try {
                val output: Any = when (call.method) {
                    "mediaLibraryList" -> {
                        val offset = call.argument<Number>("offset")?.toInt() ?: 0
                        require(offset >= 0)
                        val rows = mutableListOf<Map<String, Any>>()
                        for (video in listOf(false, true)) {
                            val collection = if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                            val projection = arrayOf(MediaStore.MediaColumns._ID, MediaStore.MediaColumns.DISPLAY_NAME, MediaStore.MediaColumns.DATE_ADDED)
                            val folder = if (video) Environment.DIRECTORY_MOVIES else Environment.DIRECTORY_PICTURES
                            val selection: String
                            val arguments: Array<String>
                            if (Build.VERSION.SDK_INT >= 29) {
                                selection = "${MediaStore.MediaColumns.RELATIVE_PATH} = ? AND ${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ? AND ${MediaStore.MediaColumns.IS_PENDING} = 0"
                                arguments = arrayOf("$folder/Novanet/", "Novanet_%")
                            } else {
                                @Suppress("DEPRECATION") val directory = Environment.getExternalStoragePublicDirectory(folder)
                                selection = "${MediaStore.MediaColumns.DATA} LIKE ? AND ${MediaStore.MediaColumns.DISPLAY_NAME} LIKE ?"
                                arguments = arrayOf("${directory.absolutePath}/Novanet/%", "Novanet_%")
                            }
                            resolver.query(collection, projection, selection, arguments, "${MediaStore.MediaColumns.DATE_ADDED} DESC, ${MediaStore.MediaColumns._ID} DESC")?.use { cursor ->
                                var count = 0
                                while (cursor.moveToNext() && count++ < offset + 60) {
                                    val uri = ContentUris.withAppendedId(collection, cursor.getLong(0)).toString()
                                    allowed[uri] = video
                                    rows.add(mapOf("id" to cursor.getLong(0), "uri" to uri, "name" to cursor.getString(1), "time" to cursor.getLong(2), "video" to video))
                                }
                            }
                        }
                        JSON.toJSONString(rows.sortedWith(compareByDescending<Map<String, Any>> { (it["time"] as Long) }.thenByDescending { it["video"] as Boolean }.thenByDescending { it["id"] as Long }).drop(offset).take(60))
                    }
                    "mediaLibraryImage" -> {
                        val uri = call.argument<String>("uri")!!
                        val video = allowed[uri] ?: throw IllegalArgumentException("Actualiza la galería.")
                        val thumbnail = call.argument<Boolean>("thumbnail") != false
                        require(thumbnail || !video)
                        val parsed = Uri.parse(uri)
                        val bitmap = if (thumbnail && Build.VERSION.SDK_INT >= 29) resolver.loadThumbnail(parsed, Size(320, 320), null)
                        else if (video) {
                            @Suppress("DEPRECATION")
                            MediaStore.Video.Thumbnails.getThumbnail(resolver, ContentUris.parseId(parsed), MediaStore.Video.Thumbnails.MINI_KIND, null)
                        } else {
                            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                            resolver.openInputStream(parsed)?.use { BitmapFactory.decodeStream(it, null, bounds) }
                            val limit = if (thumbnail) 320 else 2048
                            val options = BitmapFactory.Options().apply {
                                inSampleSize = 1
                                while (bounds.outWidth / inSampleSize > limit || bounds.outHeight / inSampleSize > limit) inSampleSize *= 2
                            }
                            resolver.openInputStream(parsed)?.use { BitmapFactory.decodeStream(it, null, options) }
                        }
                        checkNotNull(bitmap) { "Archivo no disponible." }
                        ByteArrayOutputStream().use { stream ->
                            bitmap.compress(Bitmap.CompressFormat.JPEG, if (thumbnail) 80 else 95, stream)
                            bitmap.recycle(); stream.toByteArray()
                        }
                    }
                    else -> throw IllegalArgumentException("Acción desconocida.")
                }
                main.post { result.success(output) }
            } catch (_: SecurityException) { main.post { result.error("MEDIA_PERMISSION", "Permite acceder a las capturas guardadas en este teléfono.", null) } }
            catch (_: Exception) { main.post { result.error("MEDIA_LIBRARY", "No se pudo cargar el archivo. Actualiza la galería.", null) } }
        }
    }
}
