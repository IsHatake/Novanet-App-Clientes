package com.prestaditonovanet.novanet

import android.app.Application
import com.thingclips.smart.home.sdk.ThingHomeSdk
import com.thingclips.smart.api.start.LauncherApplicationAgent

class NovanetApplication : Application() {
    var tuyaInitialized: Boolean = false
        private set

    val tuyaConfigured: Boolean
        get() = BuildConfig.TUYA_APP_KEY.isNotBlank() &&
            BuildConfig.TUYA_APP_SECRET.isNotBlank()

    override fun onCreate() {
        super.onCreate()
        // Optimus registers Activity lifecycle callbacks before Flutter starts.
        // Its user storage needs the SDK context before the first Activity is
        // created. Deferring init until a Flutter button poisons its singleton.
        if (tuyaConfigured) initializeTuya()
    }

    // Safe to call again through Flutter. User authentication and verification
    // emails remain explicit actions in the Hogar inteligente module.
    fun initializeTuya() {
        check(tuyaConfigured) { "Configura android/tuya.properties con las claves de Get Key." }
        if (!tuyaInitialized) {
            // The call module reads MicroContext's Application when registering
            // its provider/messages. Home SDK init does not set that context.
            LauncherApplicationAgent.getInstance().onCreate(this)
            ThingHomeSdk.setDebugMode(false)
            ThingHomeSdk.init(this, BuildConfig.TUYA_APP_KEY, BuildConfig.TUYA_APP_SECRET)
            tuyaInitialized = true
        }
    }
}
