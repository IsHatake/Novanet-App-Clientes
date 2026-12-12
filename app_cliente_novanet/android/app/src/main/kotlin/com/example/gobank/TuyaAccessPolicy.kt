package com.prestaditonovanet.novanet

import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/** Server is authoritative. No writable preferences or customer-side unlock.
 * An expired policy cannot authorize a command while offline. Enforcement applies
 * to this app, not factory reset, third-party SDK clients or existing cloud scenes.
 */
internal object TuyaAccessPolicy {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newFixedThreadPool(3)
    private val http = OkHttpClient.Builder().connectTimeout(4, TimeUnit.SECONDS)
        .readTimeout(4, TimeUnit.SECONDS).callTimeout(6, TimeUnit.SECONDS)
        .followRedirects(false).followSslRedirects(false).build()
    private val cache = mutableMapOf<String, Pair<Long, TuyaPolicy>>()
    private val known = setOf("all", "control", "video", "audio", "capture", "automation", "management", "firmware", "alerts")
    const val restricted = "Esta función está restringida por Novanet. Contacta con atención al cliente."
    const val unavailable = "No se pudo verificar el acceso al dispositivo. Revisa la conexión e inténtalo de nuevo."

    fun read(id: String, fresh: Boolean = false, done: (TuyaPolicy?, String?) -> Unit) {
        if (!Regex("[a-zA-Z0-9_-]{1,80}").matches(id)) { done(null, unavailable); return }
        val saved = cache[id]
        if (!fresh && saved != null && SystemClock.elapsedRealtime() < saved.first) { done(saved.second, null); return }
        worker.execute {
            var policy: TuyaPolicy? = null
            try {
                val request = Request.Builder().url("https://api.novanetgroup.com/api/Novanet/Dispositivos/Politica/$id")
                    .header("Cache-Control", "no-store").get().build()
                http.newCall(request).execute().use { response ->
                    check(response.code() == 200)
                    val data = JSONObject(response.body()?.string() ?: "")
                    val values = data.getJSONArray("blocked")
                    val blocked = (0 until values.length()).map { values.getString(it) }.toSet()
                    check(blocked.all { it in known })
                    val version = data.getLong("version"); check(version >= 0)
                    check(data.getInt("leaseSeconds") in 1..15)
                    policy = TuyaPolicy(blocked, version)
                }
            } catch (_: Exception) { }
            val resolved = policy
            main.post {
                // A slower read must never overwrite a newer restriction.
                val previous = cache[id]?.second
                val effective = if (resolved != null && previous != null && previous.version > resolved.version) previous else resolved
                if (effective != null) cache[id] = Pair(SystemClock.elapsedRealtime() + 15_000, effective)
                else cache.remove(id)
                done(effective, if (effective == null) unavailable else null)
            }
        }
    }

    fun authorize(ids: List<String>, action: String, result: MethodChannel.Result, allowed: () -> Unit) {
        val pending = ids.distinct()
        if (pending.isEmpty()) { result.error("ACCESS_NOT_VERIFIED", unavailable, null); return }
        fun next(index: Int) {
            if (index == pending.size) {
                // Large scene/home checks may outlive an earlier device lease.
                // Revalidate every lease at the point where the command is sent.
                val now = SystemClock.elapsedRealtime()
                val entries = pending.map { cache[it] }
                if (entries.any { it == null || now >= it.first }) {
                    result.error("ACCESS_NOT_VERIFIED", unavailable, null)
                } else if (entries.any { it!!.second.denies(action) }) {
                    result.error("DEVICE_RESTRICTED", restricted, null)
                } else allowed()
                return
            }
            read(pending[index]) { policy, error ->
                when {
                    policy == null -> result.error("ACCESS_NOT_VERIFIED", error, null)
                    policy.denies(action) -> result.error("DEVICE_RESTRICTED", restricted, null)
                    else -> next(index + 1)
                }
            }
        }
        next(0)
    }

    fun deviceAction(method: String): String? = TuyaPolicyRules.deviceAction(method)

    fun cameraAction(call: MethodCall): String? = TuyaPolicyRules.cameraAction(
        call.method, call.argument<Boolean>("enabled"), call.argument<Boolean>("muted"))
}
