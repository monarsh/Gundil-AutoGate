package com.gundil.autogate

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.UUID
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

class TuyaException(message: String) : Exception(message)

/**
 * Minimal Tuya Cloud OpenAPI client (HMAC-SHA256 signature).
 * Docs: https://developer.tuya.com/en/docs/iot/new-singnature
 */
class TuyaClient(
    private val endpoint: String,
    private val clientId: String,
    private val secret: String,
) {
    private var token: String? = null
    private var tokenExpiresAt = 0L

    suspend fun sendCommand(deviceId: String, code: String, value: Any) {
        val body = JSONObject().put(
            "commands", JSONArray().put(JSONObject().put("code", code).put("value", value))
        ).toString()
        call("POST", "/v1.0/devices/$deviceId/commands", body)
    }

    /** Returns the device status list, for example [{"code":"switch_1","value":false}]. */
    suspend fun status(deviceId: String): JSONArray =
        call("GET", "/v1.0/devices/$deviceId/status", null).optJSONArray("result") ?: JSONArray()

    /** Returns the device info object (name, online, ...). */
    suspend fun info(deviceId: String): JSONObject =
        call("GET", "/v1.0/devices/$deviceId", null).optJSONObject("result") ?: JSONObject()

    private suspend fun call(method: String, path: String, body: String?): JSONObject {
        val first = request(method, path, body, ensureToken())
        if (first.optBoolean("success")) return first
        // 1010 = token invalid, 1011 = token expired: refresh once and retry.
        if (first.optInt("code") == 1010 || first.optInt("code") == 1011) {
            token = null
            val second = request(method, path, body, ensureToken())
            if (second.optBoolean("success")) return second
            throw error(second)
        }
        throw error(first)
    }

    private fun error(r: JSONObject) =
        TuyaException("Tuya ${r.optInt("code")}: ${r.optString("msg", "unknown error")}")

    private suspend fun ensureToken(): String {
        val now = System.currentTimeMillis()
        token?.let { if (now < tokenExpiresAt) return it }
        val r = request("GET", "/v1.0/token?grant_type=1", null, null)
        if (!r.optBoolean("success")) throw error(r)
        val result = r.getJSONObject("result")
        val t = result.getString("access_token")
        token = t
        // Refresh one minute early.
        tokenExpiresAt = now + (result.optLong("expire_time", 7200) - 60) * 1000
        return t
    }

    private suspend fun request(
        method: String, path: String, body: String?, accessToken: String?,
    ): JSONObject = withContext(Dispatchers.IO) {
        val t = System.currentTimeMillis().toString()
        val nonce = UUID.randomUUID().toString()
        val stringToSign = method + "\n" + sha256(body ?: "") + "\n\n" + path
        val sign = hmac(clientId + (accessToken ?: "") + t + nonce + stringToSign)

        val conn = URL(endpoint.trimEnd('/') + path).openConnection() as HttpURLConnection
        try {
            conn.requestMethod = method
            conn.connectTimeout = 10_000
            conn.readTimeout = 10_000
            conn.setRequestProperty("client_id", clientId)
            conn.setRequestProperty("sign", sign)
            conn.setRequestProperty("t", t)
            conn.setRequestProperty("nonce", nonce)
            conn.setRequestProperty("sign_method", "HMAC-SHA256")
            if (accessToken != null) conn.setRequestProperty("access_token", accessToken)
            if (body != null) {
                conn.doOutput = true
                conn.setRequestProperty("Content-Type", "application/json")
                conn.outputStream.use { it.write(body.toByteArray()) }
            }
            val stream = if (conn.responseCode in 200..299) conn.inputStream else conn.errorStream
            val text = stream?.bufferedReader()?.use { it.readText() }.orEmpty()
            if (text.isEmpty()) throw TuyaException("HTTP ${conn.responseCode}")
            JSONObject(text)
        } finally {
            conn.disconnect()
        }
    }

    private fun sha256(s: String): String =
        MessageDigest.getInstance("SHA-256").digest(s.toByteArray()).toHex()

    private fun hmac(s: String): String {
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(secret.toByteArray(), "HmacSHA256"))
        return mac.doFinal(s.toByteArray()).toHex().uppercase()
    }

    private fun ByteArray.toHex() = joinToString("") { "%02x".format(it) }

    companion object {
        val REGIONS = listOf(
            "Central Europe" to "https://openapi.tuyaeu.com",
            "Singapore" to "https://openapi-sg.iotbing.com",
            "Western America" to "https://openapi.tuyaus.com",
            "Eastern America" to "https://openapi-ueaz.tuyaus.com",
            "Western Europe" to "https://openapi-weaz.tuyaeu.com",
            "India" to "https://openapi.tuyain.com",
            "China" to "https://openapi.tuyacn.com",
        )

        /** Converts text from settings to a typed DP value. */
        fun parseValue(s: String): Any = when {
            s.equals("true", true) -> true
            s.equals("false", true) -> false
            s.toIntOrNull() != null -> s.toInt()
            else -> s
        }
    }
}
