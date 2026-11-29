package com.vozrozhdenie.voice

import android.Manifest
import android.content.pm.PackageManager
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
    private var generation = 0
    override fun getPluginName() = "CityVoice"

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
            if (state == "connecting" || state == "connected") return@launch
            val context = activity?.applicationContext ?: return@launch
            if (!url.startsWith("wss://") || token.isBlank()) return@launch
            val serial = ++generation
            state = "connecting"
            operation = scope.launch {
                val created = LiveKit.create(context)
                room = created
                try {
                    created.connect(url, token)
                    if (serial != generation) return@launch
                    created.localParticipant.setMicrophoneEnabled(false)
                    state = "connected"
                    while (isActive && serial == generation) {
                        participants = 1 + created.remoteParticipants.size
                        delay(1000)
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
                    created.disconnect()
                    created.release()
                    if (room === created) room = null
                }
            }
        }
    }

    @UsedByGodot fun getVoiceState() = state
    @UsedByGodot fun isMicEnabled() = mic
    @UsedByGodot fun getParticipantCount() = participants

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
            if (state != "connected") return@launch
            val current = room ?: return@launch
            val host = activity ?: return@launch
            if (enabled && host.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                // User must explicitly tap again after granting permission.
                host.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 4107)
                return@launch
            }
            try {
                current.localParticipant.setMicrophoneEnabled(enabled)
                if (room === current && state == "connected") mic = enabled
            } catch (_: Exception) {
                mic = false
            }
        }
    }

    @UsedByGodot fun leaveRoom() {
        scope.launch {
            generation++
            state = "idle"
            mic = false
            participants = 0
            operation?.cancel()
            operation = null
        }
    }

    override fun onMainPause() { leaveRoom() }
    override fun onMainDestroy() {
        leaveRoom()
        scope.cancel()
    }
}
