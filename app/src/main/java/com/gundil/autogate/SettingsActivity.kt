package com.gundil.autogate

import android.os.Bundle
import android.widget.ArrayAdapter
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import com.gundil.autogate.databinding.ActivitySettingsBinding
import com.gundil.autogate.databinding.ItemButtonConfigBinding
import kotlinx.coroutines.launch

class SettingsActivity : AppCompatActivity() {

    private lateinit var b: ActivitySettingsBinding
    private lateinit var prefs: Prefs
    private val rows = mutableMapOf<String, ItemButtonConfigBinding>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        b = ActivitySettingsBinding.inflate(layoutInflater)
        setContentView(b.root)
        supportActionBar?.setDisplayHomeAsUpEnabled(true)
        prefs = Prefs(this)

        b.rtspUrl.setText(prefs.rtspUrl)
        b.forceTcp.isChecked = prefs.forceTcp
        b.accessId.setText(prefs.accessId)
        b.accessSecret.setText(prefs.accessSecret)
        b.deviceId.setText(prefs.deviceId)
        b.confirmOpen.isChecked = prefs.confirmOpen

        val names = TuyaClient.REGIONS.map { it.first }
        b.region.adapter = ArrayAdapter(this, android.R.layout.simple_spinner_dropdown_item, names)
        val idx = TuyaClient.REGIONS.indexOfFirst { it.second == prefs.endpoint }
        b.region.setSelection(if (idx >= 0) idx else 0)

        rows[Prefs.OPEN] = b.cfgOpen
        rows[Prefs.CLOSE] = b.cfgClose
        rows[Prefs.STOP] = b.cfgStop
        rows[Prefs.LOCK] = b.cfgLock
        val titles = mapOf(
            Prefs.OPEN to R.string.open, Prefs.CLOSE to R.string.close,
            Prefs.STOP to R.string.stop, Prefs.LOCK to R.string.lock,
        )
        rows.forEach { (key, row) ->
            val btn = prefs.button(key)
            row.title.setText(titles.getValue(key))
            row.code.setText(btn.code)
            row.value.setText(btn.value)
            row.pulse.setText(btn.pulseMs.toString())
        }

        b.btnSave.setOnClickListener {
            save()
            finish()
        }
        b.btnTest.setOnClickListener { test() }
    }

    override fun onSupportNavigateUp(): Boolean {
        finish()
        return true
    }

    private fun save() {
        prefs.rtspUrl = b.rtspUrl.text.toString()
        prefs.forceTcp = b.forceTcp.isChecked
        prefs.endpoint = TuyaClient.REGIONS[b.region.selectedItemPosition].second
        prefs.accessId = b.accessId.text.toString()
        prefs.accessSecret = b.accessSecret.text.toString()
        prefs.deviceId = b.deviceId.text.toString()
        prefs.confirmOpen = b.confirmOpen.isChecked
        rows.forEach { (key, row) ->
            prefs.saveButton(
                GateButton(
                    key = key,
                    code = row.code.text.toString(),
                    value = row.value.text.toString().ifBlank { "true" },
                    pulseMs = row.pulse.text.toString().toLongOrNull() ?: 0L,
                )
            )
        }
    }

    /** Saves, then reads device info and status so the user can see valid DP codes. */
    private fun test() {
        save()
        if (!prefs.tuyaReady) {
            b.testResult.setText(R.string.no_tuya)
            return
        }
        b.testResult.setText(R.string.checking)
        val client = TuyaClient(prefs.endpoint, prefs.accessId, prefs.accessSecret)
        lifecycleScope.launch {
            b.testResult.text = try {
                val info = client.info(prefs.deviceId)
                val status = client.status(prefs.deviceId)
                val sb = StringBuilder()
                sb.append(getString(R.string.test_ok, info.optString("name"), info.optBoolean("online")))
                sb.append("\n\n").append(getString(R.string.dp_list)).append('\n')
                for (i in 0 until status.length()) {
                    val dp = status.getJSONObject(i)
                    sb.append("• ").append(dp.optString("code")).append(" = ").append(dp.opt("value")).append('\n')
                }
                sb.toString()
            } catch (e: Exception) {
                getString(R.string.sent_fail, e.message ?: e.javaClass.simpleName)
            }
        }
    }
}
