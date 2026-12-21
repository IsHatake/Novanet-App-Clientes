package com.prestaditonovanet.novanet

import com.thingclips.smart.android.device.bean.SchemaBean
import com.thingclips.smart.home.sdk.ThingHomeSdk
import com.thingclips.smart.sdk.bean.DeviceBean

// Home-list beans may omit schemaMap even when the product schema is loaded.
// Use the same SDK schema for the Flutter controls and native command checks.
internal fun tuyaDeviceSchema(device: DeviceBean): Map<String, SchemaBean> {
    val cached = ThingHomeSdk.getDataInstance().getSchema(device.devId)
    return cached?.takeIf { it.isNotEmpty() } ?: device.schemaMap.orEmpty()
}
