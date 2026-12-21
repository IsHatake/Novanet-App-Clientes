package com.prestaditonovanet.novanet

/** Treat unknown membership as restricted. Only the provider can own the
 * corporate home; a customer must have the common-member role, never admin. */
internal object TuyaOwnershipRules {
    fun recipient(shared: Boolean?, role: Int?) = shared == true || role != 2
    fun corporateAccess(role: Int?, status: Int?) = role == 0 && status == 2
}
