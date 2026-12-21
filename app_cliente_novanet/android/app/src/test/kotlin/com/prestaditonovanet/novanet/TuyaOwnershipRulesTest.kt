package com.prestaditonovanet.novanet

import org.junit.Assert.*
import org.junit.Test

class TuyaOwnershipRulesTest {
    @Test fun commonMembershipIsRecipientEvenWhenDeviceShareFlagIsFalse() {
        assertTrue(TuyaOwnershipRules.recipient(false, 0))
        assertTrue(TuyaOwnershipRules.corporateAccess(0, 2))
    }
    @Test fun elevatedOrUnknownRolesCannotPrepareCorporatePairing() {
        listOf(null, -999, -1, 1, 2).forEach { assertFalse(TuyaOwnershipRules.corporateAccess(it, 2)) }
        listOf(null, 1, 3).forEach { assertFalse(TuyaOwnershipRules.corporateAccess(0, it)) }
        assertTrue(TuyaOwnershipRules.recipient(false, null))
    }
    @Test fun deviceSharingCannotTurnIntoOwnershipFromCacheFlag() {
        assertTrue(TuyaOwnershipRules.recipient(true, 2))
        assertFalse(TuyaOwnershipRules.recipient(false, 2))
    }
}
