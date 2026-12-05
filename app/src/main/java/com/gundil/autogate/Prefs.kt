package com.gundil.autogate

import android.content.Context
import android.content.SharedPreferences

/** One gate button: a Tuya data point (DP) code, the value to send, and an optional pulse. */
data class GateButton(val key: String, val code: String, val value: String, val pulseMs: Long)

class Prefs(context: Context) {
    private val sp: SharedPreferences =
        context.getSharedPreferences("autogate", Context.MODE_PRIVATE)

    var rtspUrl: String
        get() = sp.getString("rtsp_url", "") ?: ""
        set(v) = sp.edit().putString("rtsp_url", v.trim()).apply()

    var forceTcp: Boolean
        get() = sp.getBoolean("force_tcp", true)
        set(v) = sp.edit().putBoolean("force_tcp", v).apply()

    var endpoint: String
        get() = sp.getString("tuya_endpoint", TuyaClient.REGIONS[0].second) ?: TuyaClient.REGIONS[0].second
        set(v) = sp.edit().putString("tuya_endpoint", v).apply()

    var accessId: String
        get() = sp.getString("tuya_access_id", "") ?: ""
        set(v) = sp.edit().putString("tuya_access_id", v.trim()).apply()

    var accessSecret: String
        get() = sp.getString("tuya_access_secret", "") ?: ""
        set(v) = sp.edit().putString("tuya_access_secret", v.trim()).apply()

    var deviceId: String
        get() = sp.getString("tuya_device_id", "") ?: ""
        set(v) = sp.edit().putString("tuya_device_id", v.trim()).apply()

    var confirmOpen: Boolean
        get() = sp.getBoolean("confirm_open", false)
        set(v) = sp.edit().putBoolean("confirm_open", v).apply()

    fun button(key: String): GateButton = GateButton(
        key = key,
        code = sp.getString("btn_${key}_code", DEFAULT_CODES[key]) ?: "",
        value = sp.getString("btn_${key}_value", "true") ?: "true",
        pulseMs = sp.getLong("btn_${key}_pulse", 1000L),
    )

    fun saveButton(b: GateButton) {
        sp.edit()
            .putString("btn_${b.key}_code", b.code.trim())
            .putString("btn_${b.key}_value", b.value.trim())
            .putLong("btn_${b.key}_pulse", b.pulseMs)
            .apply()
    }

    val tuyaReady: Boolean
        get() = accessId.isNotEmpty() && accessSecret.isNotEmpty() && deviceId.isNotEmpty()

    companion object {
        const val OPEN = "open"
        const val CLOSE = "close"
        const val STOP = "stop"
        const val LOCK = "lock"
        val KEYS = listOf(OPEN, CLOSE, STOP, LOCK)
        private val DEFAULT_CODES = mapOf(
            OPEN to "switch_1", CLOSE to "switch_2", STOP to "switch_3", LOCK to "switch_4",
        )
    }
}
