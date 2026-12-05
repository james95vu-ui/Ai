package com.vozrozhdenie.voice

import android.app.Dialog
import android.Manifest
import android.content.Context
import android.graphics.Color
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.os.SystemClock
import android.content.pm.PackageManager
import android.view.ViewGroup
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import io.livekit.android.LiveKit
import io.livekit.android.room.Room
import kotlinx.coroutines.*
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

// Experimental adapter, not yet included in the standard APK.
class CityVoice(godot: Godot) : GodotPlugin(godot) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var room: Room? = null
    private var operation: Job? = null
    @Volatile private var state = "idle"
    @Volatile private var mic = false
    @Volatile private var participants = 0
    @Volatile private var speakingCount = 0
    @Volatile private var speakerMuted = false
    @Volatile private var micBusy = false
    @Volatile private var speakerBusy = false
    private var generation = 0
    private var miniGameDialog: Dialog? = null
    override fun getPluginName() = "CityVoice"

    @UsedByGodot fun openMiniGame(html: String): Boolean {
        val host = activity ?: return false
        if (html.isBlank()) return false
        if (miniGameDialog?.isShowing == true) return true
        host.runOnUiThread {
            if (miniGameDialog?.isShowing == true) return@runOnUiThread
            val webView = WebView(host)
            webView.setBackgroundColor(Color.rgb(16, 27, 22))
            webView.settings.javaScriptEnabled = true
            webView.settings.domStorageEnabled = true
            webView.settings.allowFileAccess = false
            webView.settings.allowContentAccess = false
            webView.settings.cacheMode = WebSettings.LOAD_DEFAULT
            webView.webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                    val url = request?.url?.toString() ?: return false
                    return !url.startsWith(MINI_GAME_BASE_URL)
                }
            }
            webView.loadDataWithBaseURL(MINI_GAME_BASE_URL, html, "text/html", "UTF-8", null)

            val dialog = Dialog(host, android.R.style.Theme_Black_NoTitleBar_Fullscreen)
            dialog.setContentView(webView)
            dialog.setOnDismissListener {
                webView.stopLoading()
                webView.destroy()
                miniGameDialog = null
            }
            miniGameDialog = dialog
            dialog.show()
            dialog.window?.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
        }
        return true
    }

    private var lastHapticAt = 0L
    @UsedByGodot fun tapHaptic() {
        val host = activity ?: return
        host.runOnUiThread {
            try {
                val now = SystemClock.elapsedRealtime()
                if (now - lastHapticAt < 55L) return@runOnUiThread
                if (host.checkSelfPermission(Manifest.permission.VIBRATE) != PackageManager.PERMISSION_GRANTED) return@runOnUiThread
                @Suppress("DEPRECATION")
                val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    host.getSystemService(VibratorManager::class.java)?.defaultVibrator
                } else {
                    host.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                } ?: return@runOnUiThread
                if (!vibrator.hasVibrator()) return@runOnUiThread
                lastHapticAt = now
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createOneShot(12L, VibrationEffect.DEFAULT_AMPLITUDE))
                } else {
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(12L)
                }
            } catch (_: Exception) {
                // Optional tactile feedback must never interrupt the game.
            }
        }
    }

    @UsedByGodot fun hasGoogleCallback(): Boolean =
        activity?.getSharedPreferences("oauth_callback", 0)?.contains("result") == true

    @UsedByGodot fun takeGoogleCallback(): String {
        val prefs = activity?.getSharedPreferences("oauth_callback", 0) ?: return ""
        val value = prefs.getString("result", "") ?: ""
        prefs.edit().remove("result").apply()
        return value
    }

    @UsedByGodot fun joinRoom(url: String, token: String) {
        scope.launch {
            if (state in listOf("connecting", "connected", "reconnecting", "disconnecting") || operation?.isActive == true) return@launch
            val context = activity?.applicationContext ?: return@launch
            if (!url.startsWith("wss://") || token.isBlank()) return@launch
            val serial = ++generation
            state = "connecting"
            operation = scope.launch {
                val created = try {
                    LiveKit.create(context)
                } catch (_: Exception) {
                    if (serial == generation) state = "error"
                    return@launch
                }
                room = created
                try {
                    created.connect(url, token)
                    if (serial != generation) return@launch
                    created.localParticipant.setMicrophoneEnabled(false)
                    created.setSpeakerMute(false)
                    speakerMuted = false
                    mic = false
                    state = "connected"
                    while (isActive && serial == generation) {
                        if (created.state == Room.State.DISCONNECTED) {
                            state = "error"
                            mic = false
                            participants = 0
                            break
                        }
                        if (created.state == Room.State.RECONNECTING || created.state == Room.State.CONNECTING) {
                            state = "reconnecting"
                            speakingCount = 0
                        } else if (created.state == Room.State.CONNECTED) {
                            state = "connected"
                            participants = 1 + created.remoteParticipants.size
                            speakingCount = created.activeSpeakers.size
                        }
                        delay(250)
                    }
                } catch (_: CancellationException) {
                    throw CancellationException()
                } catch (_: Exception) {
                    if (serial == generation) {
                        state = "error"
                        mic = false
                        participants = 0
                    }
                } finally {
                    if (room === created) room = null
                    try { created.disconnect() } catch (_: Exception) {}
                    try { created.release() } catch (_: Exception) {}
                    if (serial == generation) {
                        mic = false
                        micBusy = false
                        speakerMuted = false
                        speakerBusy = false
                        participants = 0
                        speakingCount = 0
                        if (state != "error") state = "idle"
                    }
                }
            }
        }
    }

    @UsedByGodot fun getVoiceState() = state
    @UsedByGodot fun isMicEnabled() = mic
    @UsedByGodot fun getParticipantCount() = participants
    @UsedByGodot fun getSpeakingCount() = speakingCount
    @UsedByGodot fun isSpeakerMuted() = speakerMuted
    @UsedByGodot fun isMicBusy() = micBusy
    @UsedByGodot fun isSpeakerBusy() = speakerBusy

    @UsedByGodot fun setVoiceSpeakerMuted(muted: Boolean) {
        scope.launch {
            if (state != "connected" || speakerBusy) return@launch
            val current = room ?: return@launch
            speakerBusy = true
            try {
                current.setSpeakerMute(muted)
                if (room === current && state == "connected") speakerMuted = muted
            } catch (_: Exception) {
                // Preserve last confirmed audio state if setting fails.
            } finally {
                speakerBusy = false
            }
        }
    }

    @UsedByGodot fun hasMicPermission(): Boolean =
        activity?.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    @UsedByGodot fun requestMicPermission() {
        val host = activity ?: return
        host.runOnUiThread {
            if (host.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                host.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 4107)
            }
        }
    }

    @UsedByGodot fun setMicEnabled(enabled: Boolean) {
        scope.launch {
            if (state != "connected" || micBusy) return@launch
            val current = room ?: return@launch
            val host = activity ?: return@launch
            if (enabled && host.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                // User must explicitly tap again after granting permission.
                host.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 4107)
                return@launch
            }
            micBusy = true
            val serial = generation
            try {
                val changed = current.localParticipant.setMicrophoneEnabled(enabled)
                if (serial == generation && room === current && state == "connected" && changed) mic = enabled
            } catch (_: Exception) {
                // Do not display a changed mic state unless LiveKit confirms it.
            } finally {
                if (serial == generation) micBusy = false
            }
        }
    }

    @UsedByGodot fun leaveRoom() {
        scope.launch {
            if (state == "disconnecting") return@launch
            val serial = ++generation
            state = "disconnecting"
            mic = false
            micBusy = false
            speakerMuted = false
            speakerBusy = false
            participants = 0
            speakingCount = 0
            val previous = operation
            previous?.cancelAndJoin()
            if (serial == generation) {
                operation = null
                state = "idle"
            }
        }
    }

    override fun onMainPause() { leaveRoom() }
    override fun onMainDestroy() {
        leaveRoom()
        activity?.runOnUiThread { miniGameDialog?.dismiss() }
        scope.cancel()
    }

    companion object {
        private const val MINI_GAME_BASE_URL = "https://vozrozhdenie.local/mini-games/"
    }
}
