package com.prestaditonovanet.novanet

import android.content.ContentValues
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.provider.MediaStore
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.alibaba.fastjson.JSON
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

/** Synthetic bitmap only; never opens or captures a real camera. */
@RunWith(AndroidJUnit4::class)
class TuyaMediaLibraryTest {
    @Test fun savedAlbumImageCanBeListedAndOpenedWithoutBroadPhotoPermission() {
        assumeTrue(Build.VERSION.SDK_INT >= 29)
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            lateinit var library: TuyaMediaLibrary
            lateinit var resolver: android.content.ContentResolver
            scenario.onActivity { library = TuyaMediaLibrary(it); resolver = it.contentResolver }
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, "Novanet_test_${System.currentTimeMillis()}.jpg")
                put(MediaStore.MediaColumns.MIME_TYPE, "image/jpeg")
                put(MediaStore.MediaColumns.RELATIVE_PATH, "Pictures/Novanet/")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)!!
            fun call(method: String, arguments: Map<String, Any> = emptyMap()): Any? {
                val done = CountDownLatch(1)
                val response = AtomicReference<Any?>()
                val failure = AtomicReference<String?>()
                scenario.onActivity { library.handle(MethodCall(method, arguments), object : MethodChannel.Result {
                    override fun success(value: Any?) { response.set(value); done.countDown() }
                    override fun error(code: String, message: String?, details: Any?) { failure.set(code); done.countDown() }
                    override fun notImplemented() { failure.set("Not implemented"); done.countDown() }
                }) }
                assertTrue(done.await(20, TimeUnit.SECONDS))
                assertNull(failure.get())
                return response.get()
            }
            try {
                val bitmap = Bitmap.createBitmap(8, 8, Bitmap.Config.ARGB_8888).apply { eraseColor(android.graphics.Color.YELLOW) }
                resolver.openOutputStream(uri)!!.use { bitmap.compress(Bitmap.CompressFormat.JPEG, 90, it) }; bitmap.recycle()
                values.clear(); values.put(MediaStore.MediaColumns.IS_PENDING, 0); resolver.update(uri, values, null, null)
                assertEquals(false, call("mediaLibraryPermission"))
                val rows = JSON.parseArray(call("mediaLibraryList") as String)
                assertTrue(rows.any { (it as com.alibaba.fastjson.JSONObject).getString("uri") == uri.toString() })
                for (thumbnail in listOf(true, false)) {
                    val bytes = call("mediaLibraryImage", mapOf("uri" to uri.toString(), "thumbnail" to thumbnail)) as ByteArray
                    val image = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                    assertNotNull(image); image.recycle()
                }
            } finally { resolver.delete(uri, null, null) }
        }
    }
}
