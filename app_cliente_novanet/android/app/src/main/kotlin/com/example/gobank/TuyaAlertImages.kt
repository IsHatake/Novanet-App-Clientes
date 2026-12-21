package com.prestaditonovanet.novanet

import com.alibaba.fastjson.JSON
import com.thingclips.smart.ipc.messagecenter.bean.CameraMessageBean

/** The SDK appends the fetched key to attachPics, but attachPicList can still
 * contain the original keyless URL. Prefer the resolved field. */
internal fun tuyaAlertImages(message: CameraMessageBean): List<String> {
    val raw = message.attachPics.orEmpty().trim()
    val resolved = if (raw.startsWith("[")) {
        try { JSON.parseArray(raw, String::class.java).orEmpty().filter { !it.isNullOrBlank() } }
        catch (_: Exception) { emptyList() }
    } else listOf(raw).filter { it.startsWith("https://") || it.startsWith("http://") }
    val keys = resolved.filter { it.contains('@') }.associate { it.substringBeforeLast('@') to it.substringAfterLast('@') }
    val sharedKey = if (message.isNeedPullEncKey) keys.values.firstOrNull() else null
    val original = message.attachPicList.orEmpty().filter { !it.isNullOrBlank() }.map { path ->
        if ('@' in path) path else (keys[path] ?: sharedKey)?.let { "$path@$it" } ?: path
    }
    return (resolved + original).distinctBy { it.substringBeforeLast('@', it) }.take(10)
}
