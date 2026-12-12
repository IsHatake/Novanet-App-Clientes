package com.prestaditonovanet.novanet

internal data class TuyaPolicy(val blocked: Set<String>, val version: Long) {
    fun denies(action: String) = "all" in blocked || action in blocked
}

internal object TuyaPolicyRules {
    fun deviceAction(method: String): String? = when (method) {
        "deviceDetail", "firmwareInfo", "listTimers", "listScenes", "sceneOptions" -> "read"
        "setDeviceValue", "moveCamera" -> "control"
        "renameDevice", "removeDevice" -> "management"
        "createScene", "sceneAction", "saveTimer", "timerAction" -> "automation"
        "updateFirmware" -> "firmware"
        "securityAlerts", "securityAlertImage" -> "alerts"
        else -> null
    }
    fun cameraAction(method: String, enabled: Boolean?, muted: Boolean?): String? = when (method) {
        "play" -> "video"
        "capture", "record" -> "capture"
        "videoCall", "callCamera", "talk" -> if (enabled == true) "audio" else null
        "switchCamera" -> "audio"
        "mute" -> if (muted != true) "audio" else null
        else -> null
    }
}
