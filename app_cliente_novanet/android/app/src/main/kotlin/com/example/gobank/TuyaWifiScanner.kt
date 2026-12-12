package com.prestaditonovanet.novanet

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.wifi.WifiManager
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat

/** Foreground, user-requested discovery only. Never returns BSSIDs or coordinates. */
class TuyaWifiScanner(context: Context) {
    private val context = context.applicationContext
    private val handler = Handler(Looper.getMainLooper())
    private var receiver: BroadcastReceiver? = null
    private var timeout: Runnable? = null
    private var pending: ((Map<String, Any?>?, String?, String?) -> Unit)? = null

    @Suppress("DEPRECATION")
    fun scan(callback: (Map<String, Any?>?, String?, String?) -> Unit) {
        if (pending != null) { callback(null, "WIFI_SCAN_BUSY", "Ya estamos buscando redes Wi-Fi."); return }
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
            callback(null, "WIFI_PERMISSION", "Permite la ubicación precisa para encontrar redes Wi-Fi cercanas."); return
        }
        val location = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
        if (!LocationManagerCompat.isLocationEnabled(location)) {
            callback(null, "WIFI_LOCATION_DISABLED", "Activa la ubicación del teléfono para buscar redes Wi-Fi."); return
        }
        val wifi = context.getSystemService(Context.WIFI_SERVICE) as WifiManager
        if (!wifi.isWifiEnabled) { callback(null, "WIFI_DISABLED", "Activa el Wi-Fi del teléfono y vuelve a buscar."); return }
        pending = callback
        fun finish(cached: Boolean) {
            try {
                val info = wifi.connectionInfo
                val connected = info?.ssid?.removeSurrounding("\"")
                val networks = wifi.scanResults
                    .filter { it.frequency in 2400..2500 && it.SSID.isNotBlank() && it.SSID != "<unknown ssid>" }
                    .groupBy { it.SSID }
                    .map { (_, values) -> values.maxByOrNull { it.level }!! }
                    .sortedByDescending { it.level }
                    .map { item -> mapOf(
                        "ssid" to item.SSID,
                        "signal" to WifiManager.calculateSignalLevel(item.level, 4),
                        "connected" to (connected == item.SSID && info.frequency in 2400..2500),
                        "secured" to Regex("WEP|PSK|EAP|SAE|OWE").containsMatchIn(item.capabilities.orEmpty())
                    ) }
                complete(mapOf("networks" to networks, "cached" to cached), null, null)
            } catch (_: SecurityException) {
                complete(null, "WIFI_PERMISSION", "Permite la ubicación precisa para encontrar redes Wi-Fi cercanas.")
            } catch (_: Exception) {
                complete(null, "WIFI_SCAN_FAILED", "No se pudieron consultar las redes. Inténtalo de nuevo.")
            }
        }
        val listener = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action == WifiManager.SCAN_RESULTS_AVAILABLE_ACTION && pending != null) {
                    finish(!intent.getBooleanExtra(WifiManager.EXTRA_RESULTS_UPDATED, false))
                }
            }
        }
        try {
            // Treat the broadcast only as a notification; read results from WifiManager.
            ContextCompat.registerReceiver(context, listener, IntentFilter(WifiManager.SCAN_RESULTS_AVAILABLE_ACTION), ContextCompat.RECEIVER_EXPORTED)
            receiver = listener
            timeout = Runnable { if (pending != null) finish(true) }.also { handler.postDelayed(it, 8000) }
            if (!wifi.startScan()) finish(true) // Android limits scan frequency; show recent results honestly.
        } catch (_: SecurityException) {
            complete(null, "WIFI_PERMISSION", "Permite la ubicación precisa para encontrar redes Wi-Fi cercanas.")
        } catch (_: Exception) {
            complete(null, "WIFI_SCAN_FAILED", "No se pudo iniciar la búsqueda. Revisa el Wi-Fi del teléfono.")
        }
    }

    private fun complete(value: Map<String, Any?>?, code: String?, message: String?) {
        val callback = pending ?: return
        pending = null
        timeout?.let { handler.removeCallbacks(it) }; timeout = null
        receiver?.let { try { context.unregisterReceiver(it) } catch (_: IllegalArgumentException) { } }; receiver = null
        callback(value, code, message)
    }

    fun dispose() { complete(null, "WIFI_SCAN_CANCELLED", "Búsqueda de redes cancelada.") }
}
