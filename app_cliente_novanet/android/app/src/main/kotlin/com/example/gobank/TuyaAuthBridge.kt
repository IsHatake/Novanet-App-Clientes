package com.prestaditonovanet.novanet

import android.app.Activity
import com.thingclips.smart.home.sdk.ThingHomeSdk
import com.thingclips.smart.android.user.api.ILoginCallback
import com.thingclips.smart.android.user.api.IRegisterCallback
import com.thingclips.smart.android.user.api.ILogoutCallback
import com.thingclips.smart.android.user.api.IResetPasswordCallback
import com.thingclips.smart.android.user.bean.User
import com.thingclips.smart.sdk.api.IResultCallback
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class TuyaAuthBridge(private val app: NovanetApplication, private val activity: Activity, private val onLogout: () -> Unit = {}) {
    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method !in setOf("getCurrentUser", "sendEmailCode", "loginEmail", "registerEmail", "resetEmailPassword", "logout")) {
            result.notImplemented()
            return
        }
        if (!app.tuyaInitialized) {
            result.error("TUYA_NOT_INITIALIZED", "Primero conecta el hogar inteligente.", null)
            return
        }
        fun success(value: Any? = null) = activity.runOnUiThread { result.success(value) }
        fun failure(code: String?, message: String?) = activity.runOnUiThread {
            result.error(code ?: "TUYA_ERROR", message ?: "No se pudo completar la operación.", null)
        }
        fun argument(name: String): String = call.argument<String>(name)
            ?.takeIf { it.isNotBlank() } ?: throw IllegalArgumentException(name)

        val userApi = ThingHomeSdk.getUserInstance()
        try {
            when (call.method) {
                "getCurrentUser" -> success(if (userApi.isLogin) userMap(userApi.user) else null)
                "logout" -> userApi.logout(object : ILogoutCallback {
                    override fun onSuccess() { activity.runOnUiThread { onLogout(); success() } }
                    override fun onError(code: String?, error: String?) = failure(code, error)
                })
                else -> {
                    val countryCode = argument("countryCode").trim()
                    val email = argument("email").trim()
                    require(countryCode.matches(Regex("[0-9]{1,4}")))
                    require(android.util.Patterns.EMAIL_ADDRESS.matcher(email).matches())
                    when (call.method) {
                        "sendEmailCode" -> {
                            val purpose = call.argument<Int>("purpose") ?: 1
                            require(purpose == 1 || purpose == 3)
                            userApi.sendVerifyCodeWithUserName(email, "", countryCode, purpose, object : IResultCallback {
                                override fun onSuccess() = success()
                                override fun onError(code: String?, error: String?) = failure(code, error)
                            })
                        }
                        "loginEmail" -> userApi.loginWithEmail(countryCode, email, argument("password"), object : ILoginCallback {
                            override fun onSuccess(user: User?) = success(userMap(user))
                            override fun onError(code: String?, error: String?) = failure(code, error)
                        })
                        "registerEmail" -> userApi.registerAccountWithEmail(countryCode, email, argument("password"), argument("code"), object : IRegisterCallback {
                            override fun onSuccess(user: User?) = success(userMap(user))
                            override fun onError(code: String?, error: String?) = failure(code, error)
                        })
                        "resetEmailPassword" -> userApi.resetEmailPassword(countryCode, email, argument("code"), argument("password"), object : IResetPasswordCallback {
                            override fun onSuccess() = success()
                            override fun onError(code: String?, error: String?) = failure(code, error)
                        })
                    }
                }
            }
        } catch (error: IllegalArgumentException) {
            failure("INVALID_ARGUMENT", "Revisa el país, correo y los campos requeridos.")
        } catch (error: Exception) {
            failure("TUYA_AUTH_FAILED", "No se pudo completar la operación con Tuya.")
        }
    }

    private fun userMap(user: User?): Map<String, String>? = user?.let {
        // Never forward sid, tokens or passwords to Flutter.
        mapOf("uid" to (it.uid ?: ""), "email" to (it.email ?: ""), "name" to (it.username ?: ""))
    }
}
