package com.gundil.autogate

import android.content.ContentValues
import android.content.Intent
import android.content.pm.ActivityInfo
import android.graphics.Bitmap
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.view.HapticFeedbackConstants
import android.view.TextureView
import android.view.View
import android.widget.Toast
import androidx.annotation.OptIn
import androidx.appcompat.app.AlertDialog
import androidx.appcompat.app.AppCompatActivity
import androidx.constraintlayout.widget.ConstraintLayout
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.core.view.isVisible
import androidx.lifecycle.lifecycleScope
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.rtsp.RtspMediaSource
import com.google.android.material.button.MaterialButton
import com.gundil.autogate.databinding.ActivityMainBinding
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@OptIn(UnstableApi::class)
class MainActivity : AppCompatActivity() {

    private lateinit var b: ActivityMainBinding
    private lateinit var prefs: Prefs
    private var player: ExoPlayer? = null
    private var tuya: TuyaClient? = null
    private var fullscreen = false
    private val handler = Handler(Looper.getMainLooper())
    private val retry = Runnable { startPlayer() }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        b = ActivityMainBinding.inflate(layoutInflater)
        setContentView(b.root)
        prefs = Prefs(this)

        b.btnSettings.setOnClickListener { startActivity(Intent(this, SettingsActivity::class.java)) }
        b.btnReconnect.setOnClickListener { startPlayer() }
        b.btnSnapshot.setOnClickListener { snapshot() }
        b.btnFullscreen.setOnClickListener { setFullscreen(!fullscreen) }
        b.btnRefresh.setOnClickListener { refreshDevice() }

        bindGateButton(b.btnOpen, Prefs.OPEN)
        bindGateButton(b.btnClose, Prefs.CLOSE)
        bindGateButton(b.btnStop, Prefs.STOP)
        bindGateButton(b.btnLock, Prefs.LOCK)

        onBackPressedDispatcher.addCallback(this, object : androidx.activity.OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (fullscreen) setFullscreen(false) else finish()
            }
        })
    }

    override fun onStart() {
        super.onStart()
        val p = prefs
        tuya = if (p.tuyaReady) TuyaClient(p.endpoint, p.accessId, p.accessSecret) else null
        Prefs.KEYS.forEach { key -> gateButton(key).isVisible = p.button(key).code.isNotEmpty() }
        startPlayer()
        refreshDevice()
    }

    override fun onStop() {
        super.onStop()
        stopPlayer()
    }

    // ---------- Camera ----------

    private fun startPlayer() {
        stopPlayer()
        val url = prefs.rtspUrl
        if (url.isEmpty()) {
            showVideoStatus(getString(R.string.no_rtsp), loading = false)
            return
        }
        showVideoStatus(getString(R.string.connecting), loading = true)
        val loadControl = DefaultLoadControl.Builder()
            .setBufferDurationsMs(500, 2000, 250, 250) // Low latency for live view.
            .build()
        val exo = ExoPlayer.Builder(this).setLoadControl(loadControl).build()
        val source = RtspMediaSource.Factory()
            .setForceUseRtpTcp(prefs.forceTcp)
            .setTimeoutMs(8000)
            .createMediaSource(MediaItem.fromUri(url))
        exo.setMediaSource(source)
        exo.volume = 0f
        exo.playWhenReady = true
        exo.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(state: Int) {
                if (state == Player.STATE_READY) b.videoStatus.isVisible = false.also {
                    b.videoProgress.isVisible = false
                }
                if (state == Player.STATE_ENDED) scheduleRetry(getString(R.string.stream_ended))
            }

            override fun onPlayerError(error: PlaybackException) {
                scheduleRetry(getString(R.string.stream_error, error.errorCodeName))
            }
        })
        b.playerView.player = exo
        exo.prepare()
        player = exo
    }

    private fun scheduleRetry(msg: String) {
        showVideoStatus(msg, loading = true)
        handler.removeCallbacks(retry)
        handler.postDelayed(retry, 3000)
    }

    private fun stopPlayer() {
        handler.removeCallbacks(retry)
        b.playerView.player = null
        player?.release()
        player = null
    }

    private fun showVideoStatus(msg: String, loading: Boolean) {
        b.videoStatus.text = msg
        b.videoStatus.isVisible = true
        b.videoProgress.isVisible = loading
    }

    private fun snapshot() {
        val tv = b.playerView.videoSurfaceView as? TextureView
        val bmp = tv?.bitmap
        if (bmp == null || player?.playbackState != Player.STATE_READY) {
            toast(getString(R.string.snapshot_fail))
            return
        }
        val name = "AutoGate_" + SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date()) + ".jpg"
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, name)
                    put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
                    put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/AutoGate")
                }
                val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                    ?: throw IllegalStateException("insert failed")
                contentResolver.openOutputStream(uri)?.use { bmp.compress(Bitmap.CompressFormat.JPEG, 92, it) }
            } else {
                val dir = getExternalFilesDir(Environment.DIRECTORY_PICTURES)
                FileOutputStream(File(dir, name)).use { bmp.compress(Bitmap.CompressFormat.JPEG, 92, it) }
            }
            toast(getString(R.string.snapshot_saved))
        } catch (e: Exception) {
            toast(getString(R.string.snapshot_fail))
        }
    }

    private fun setFullscreen(on: Boolean) {
        fullscreen = on
        requestedOrientation = if (on) ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
        else ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        b.controlPanel.isVisible = !on
        b.topBar.isVisible = !on
        b.videoToolbar.isVisible = !on
        val ctl = WindowCompat.getInsetsController(window, window.decorView)
        if (on) {
            ctl.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            ctl.hide(WindowInsetsCompat.Type.systemBars())
        } else {
            ctl.show(WindowInsetsCompat.Type.systemBars())
        }
        // Fullscreen: video fills the screen. Normal: video keeps 16:9 above the controls.
        val lp = b.videoFrame.layoutParams as ConstraintLayout.LayoutParams
        lp.dimensionRatio = if (on) null else "16:9"
        lp.bottomToBottom = if (on) ConstraintLayout.LayoutParams.PARENT_ID else ConstraintLayout.LayoutParams.UNSET
        b.videoFrame.layoutParams = lp
    }

    // ---------- Gate (Tuya / Smart Life) ----------

    private fun gateButton(key: String): MaterialButton = when (key) {
        Prefs.OPEN -> b.btnOpen
        Prefs.CLOSE -> b.btnClose
        Prefs.STOP -> b.btnStop
        else -> b.btnLock
    }

    private fun bindGateButton(view: MaterialButton, key: String) {
        view.setOnClickListener {
            it.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
            if (key == Prefs.OPEN && prefs.confirmOpen) {
                AlertDialog.Builder(this)
                    .setMessage(R.string.confirm_open)
                    .setPositiveButton(R.string.yes) { _, _ -> press(key) }
                    .setNegativeButton(R.string.no, null)
                    .show()
            } else {
                press(key)
            }
        }
    }

    private fun press(key: String) {
        val client = tuya
        if (client == null) {
            toast(getString(R.string.no_tuya))
            return
        }
        val btn = prefs.button(key)
        val deviceId = prefs.deviceId
        val label = gateButton(key).contentDescription
        setGateStatus(getString(R.string.sending, label))
        lifecycleScope.launch {
            try {
                val value = TuyaClient.parseValue(btn.value)
                client.sendCommand(deviceId, btn.code, value)
                // Pulse: release a boolean relay after the set time.
                if (value == true && btn.pulseMs > 0) {
                    delay(btn.pulseMs)
                    client.sendCommand(deviceId, btn.code, false)
                }
                setGateStatus(getString(R.string.sent_ok, label))
            } catch (e: Exception) {
                setGateStatus(getString(R.string.sent_fail, e.message ?: e.javaClass.simpleName))
            }
        }
    }

    private fun refreshDevice() {
        val client = tuya
        if (client == null) {
            setGateStatus(getString(R.string.no_tuya))
            return
        }
        setGateStatus(getString(R.string.checking))
        lifecycleScope.launch {
            try {
                val info = client.info(prefs.deviceId)
                val online = info.optBoolean("online", false)
                val name = info.optString("name", prefs.deviceId)
                setGateStatus(getString(if (online) R.string.device_online else R.string.device_offline, name))
            } catch (e: Exception) {
                setGateStatus(getString(R.string.sent_fail, e.message ?: e.javaClass.simpleName))
            }
        }
    }

    private fun setGateStatus(text: String) {
        b.gateStatus.text = text
    }

    private fun toast(msg: String) = Toast.makeText(this, msg, Toast.LENGTH_SHORT).show()
}
