package com.prestaditonovanet.novanet

import androidx.test.ext.junit.runners.AndroidJUnit4
import com.thingclips.smart.ipc.messagecenter.bean.CameraMessageBean
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class TuyaAlertImagesTest {
    @Test fun resolvedImageKeyTakesPrecedenceOverTheOriginalImageList() {
        val message = CameraMessageBean().apply {
            attachPics = "https://example.invalid/photo@test-key"
            attachPicList = arrayOf("https://example.invalid/photo", "https://example.invalid/second")
            isNeedPullEncKey = true
        }
        assertEquals(listOf("https://example.invalid/photo@test-key", "https://example.invalid/second@test-key"), tuyaAlertImages(message))
    }
    @Test fun plainPhotosAndArrayAttachmentsRemainSupported() {
        val message = CameraMessageBean().apply {
            attachPics = "[\"https://example.invalid/one\",\"https://example.invalid/two\"]"
        }
        assertEquals(listOf("https://example.invalid/one", "https://example.invalid/two"), tuyaAlertImages(message))
    }
}
