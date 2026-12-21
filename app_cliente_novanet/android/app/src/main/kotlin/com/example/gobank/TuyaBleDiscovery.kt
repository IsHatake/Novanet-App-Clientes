package com.prestaditonovanet.novanet

import android.Manifest
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import com.thingclips.smart.android.ble.api.LeScanSetting
import com.thingclips.smart.android.ble.api.ScanDeviceBean
import com.thingclips.smart.android.ble.api.ScanType
import com.thingclips.smart.home.sdk.ThingHomeSdk
import com.thingclips.smart.home.sdk.bean.ConfigProductInfoBean
import com.thingclips.smart.sdk.api.IThingDataCallback
import java.util.concurrent.ConcurrentHashMap

/** Foreground BLE/dual-mode local device discovery for Tuya pairing. */
class TuyaBleDiscovery(
    context: Context,
    private val emit: (Map<String, Any?>) -> Unit
) {
    private val context = context.applicationContext
    private val handler = Handler(Looper.getMainLooper())
    private val discovered = ConcurrentHashMap<String, ScanDeviceBean>()
    private val metadataRequested = ConcurrentHashMap.newKeySet<String>()
    private var scanning = false
    private var scanGeneration = 0

    fun getDevice(uuid: String): ScanDeviceBean? = discovered[uuid]

    fun start(timeoutMs: Long = 60_000L): Map<String, Any?> {
        if (!hasPermissions()) {
            return mapOf("started" to false, "reason" to "BLE_PERMISSION")
        }
        val bluetooth = (context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter
        if (bluetooth == null) {
            return mapOf("started" to false, "reason" to "BLE_UNAVAILABLE")
        }
        if (!bluetooth.isEnabled) {
            return mapOf("started" to false, "reason" to "BLE_DISABLED")
        }
        stop()
        val generation = ++scanGeneration
        scanning = true
        val setting = LeScanSetting.Builder()
            .setTimeout(timeoutMs)
            .addScanType(ScanType.SINGLE)
            .build()
        try {
            ThingHomeSdk.getBleOperator().startLeScan(setting) { bean ->
                if (!scanning || generation != scanGeneration || bean == null) return@startLeScan
                val uuid = bean.uuid?.takeIf { it.isNotBlank() } ?: return@startLeScan
                val isNew = discovered.putIfAbsent(uuid, bean) == null
                discovered[uuid] = bean
                if (isNew) {
                    emit(devicePayload(bean, name = bean.name, icon = null))
                    fetchProductInfo(bean, generation)
                }
            }
            return mapOf("started" to true)
        } catch (_: SecurityException) {
            scanning = false
            return mapOf("started" to false, "reason" to "BLE_PERMISSION")
        } catch (_: Exception) {
            scanning = false
            return mapOf("started" to false, "reason" to "BLE_SCAN_FAILED")
        }
    }

    fun stop() {
        scanGeneration++
        if (scanning) {
            scanning = false
            try {
                ThingHomeSdk.getBleOperator().stopLeScan()
            } catch (_: Exception) {
            }
        }
    }

    fun clear() {
        stop()
        discovered.clear()
        metadataRequested.clear()
    }

    private fun hasPermissions(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val scan = ContextCompat.checkSelfPermission(context, Manifest.permission.BLUETOOTH_SCAN) == PackageManager.PERMISSION_GRANTED
            val connect = ContextCompat.checkSelfPermission(context, Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED
            return scan && connect
        }
        return ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
    }

    private fun fetchProductInfo(bean: ScanDeviceBean, generation: Int) {
        val uuid = bean.uuid ?: return
        val productId = bean.productId?.takeIf { it.isNotBlank() } ?: return
        if (!metadataRequested.add(uuid)) return
        try {
            ThingHomeSdk.getActivatorInstance().getActivatorDeviceInfo(
                productId,
                uuid,
                bean.mac ?: "",
                object : IThingDataCallback<ConfigProductInfoBean> {
                    override fun onSuccess(result: ConfigProductInfoBean?) {
                        if (generation != scanGeneration || result == null) return
                        handler.post {
                            emit(devicePayload(bean, name = result.name, icon = result.icon))
                        }
                    }

                    override fun onError(errorCode: String?, errorMessage: String?) {
                    }
                }
            )
        } catch (_: Exception) {
        }
    }

    private fun devicePayload(bean: ScanDeviceBean, name: String?, icon: String?): Map<String, Any?> {
        val configType = bean.configType.orEmpty()
        val requiresWifi = configType.isEmpty() || configType == "config_type_wifi"
        return mapOf(
            "type" to "discoveredDevice",
            "source" to "ble",
            "uuid" to bean.uuid,
            "productId" to bean.productId,
            "name" to name?.takeIf { it.isNotBlank() },
            "icon" to icon?.takeIf { it.isNotBlank() },
            "configType" to configType,
            "requiresWifi" to requiresWifi
        )
    }
}
