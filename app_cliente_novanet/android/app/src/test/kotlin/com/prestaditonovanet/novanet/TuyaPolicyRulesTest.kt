package com.prestaditonovanet.novanet

import org.junit.Assert.*
import org.junit.Test

class TuyaPolicyRulesTest {
    @Test fun totalSuspensionDeniesEveryCapability() {
        val policy = TuyaPolicy(setOf("all"), 1)
        listOf("control", "video", "audio", "capture", "automation", "management", "firmware", "alerts", "read")
            .forEach { assertTrue(policy.denies(it)) }
    }
    @Test fun partialSuspensionDoesNotBlockOtherCapabilities() {
        val policy = TuyaPolicy(setOf("video"), 2)
        assertTrue(policy.denies("video"))
        assertFalse(policy.denies("control"))
        assertFalse(TuyaPolicy(emptySet(), 3).denies("video"))
    }
    @Test fun sideEffectingMethodsCannotBypassTheirPolicy() {
        assertEquals("control", TuyaPolicyRules.deviceAction("setDeviceValue"))
        assertEquals("control", TuyaPolicyRules.deviceAction("moveCamera"))
        assertEquals("management", TuyaPolicyRules.deviceAction("removeDevice"))
        assertEquals("automation", TuyaPolicyRules.deviceAction("sceneAction"))
        assertEquals("automation", TuyaPolicyRules.deviceAction("saveTimer"))
        assertEquals("firmware", TuyaPolicyRules.deviceAction("updateFirmware"))
        assertEquals("alerts", TuyaPolicyRules.deviceAction("securityAlertImage"))
        assertEquals("video", TuyaPolicyRules.cameraAction("play", null, null))
        assertEquals("capture", TuyaPolicyRules.cameraAction("record", null, null))
        assertEquals("audio", TuyaPolicyRules.cameraAction("talk", true, null))
    }
    @Test fun stoppingMutingAndHangingUpRemainPossibleDuringSuspension() {
        assertNull(TuyaPolicyRules.cameraAction("stop", null, null))
        assertNull(TuyaPolicyRules.cameraAction("videoCall", false, null))
        assertNull(TuyaPolicyRules.cameraAction("talk", false, null))
        assertNull(TuyaPolicyRules.cameraAction("mute", null, true))
        assertNull(TuyaPolicyRules.deviceAction("stopCameraMovement"))
    }
}
