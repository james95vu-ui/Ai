package com.vozrozhdenie.voice

import android.app.Dialog
import android.content.Intent
import android.provider.Settings
import android.net.Uri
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
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

// Android bridge for sign-in, mini-game display and haptic feedback.
class CityVoice(godot: Godot) : GodotPlugin(godot) {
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
            webView.settings.blockNetworkLoads = true
            webView.settings.cacheMode = WebSettings.LOAD_DEFAULT
            webView.webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                    return true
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

    @Suppress("DEPRECATION")
    @UsedByGodot fun installedVersionName(): String {
        val host = activity ?: return ""
        return runCatching { host.packageManager.getPackageInfo(host.packageName, 0).versionName }.getOrNull().orEmpty()
    }

    @UsedByGodot fun setGiftNoticesMuted(muted: Boolean): Boolean =
        activity?.let { TransferPush.setMuted(it, muted) } ?: false

    @UsedByGodot fun giftNotificationsEnabled(): Boolean = activity?.let { TransferPush.allowed(it) } ?: false

    @UsedByGodot fun releasePushEnabled(): Boolean = activity?.let { ReleaseUpdates.enabled(it) } ?: false

    @UsedByGodot fun setReleasePushEnabled(enabled: Boolean): Boolean =
        activity?.let { ReleaseUpdates.setEnabled(it, enabled) } ?: false

    @UsedByGodot fun syncReleasePush() { activity?.let { ReleaseUpdates.sync(it) } }

    @UsedByGodot fun giftPushConfigured(): Boolean = activity?.let { TransferPush.configured(it) } ?: false

    @UsedByGodot fun giftPushBinding(actor: String): String = activity?.let { TransferPush.binding(it, actor) }.orEmpty()

    @UsedByGodot fun enableGiftPush(actor: String): Boolean = activity?.let { TransferPush.enable(it, actor) } ?: false

    @UsedByGodot fun giftPushToken(binding: String): String = activity?.let { TransferPush.readToken(it, binding) }.orEmpty()

    @UsedByGodot fun clearGiftPushBinding(): Boolean = activity?.let { TransferPush.clear(it) } ?: false

    @UsedByGodot fun requestGiftNotificationPermission() {
        val host = activity ?: return
        host.runOnUiThread {
            if (Build.VERSION.SDK_INT >= 33 &&
                host.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                val prompts = host.getSharedPreferences("gift_notification_settings", Context.MODE_PRIVATE)
                if (!prompts.getBoolean("asked", false) ||
                    host.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)) {
                    prompts.edit().putBoolean("asked", true).apply()
                    host.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1652)
                    return@runOnUiThread
                }
            }
            if (!giftNotificationsEnabled()) {
                val settings = if (Build.VERSION.SDK_INT >= 26) {
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, host.packageName)
                } else {
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", host.packageName, null))
                }
                host.startActivity(settings)
            }
        }
    }

    @UsedByGodot fun postGiftNotification(receipt: String, amount: Int): Boolean =
        activity?.let { TransferPush.post(it, receipt, amount) } ?: false

    @UsedByGodot fun hasGoogleCallback(): Boolean =
        activity?.getSharedPreferences("oauth_callback", 0)?.contains("result") == true

    @UsedByGodot fun takeGoogleCallback(): String {
        val prefs = activity?.getSharedPreferences("oauth_callback", 0) ?: return ""
        val value = prefs.getString("result", "") ?: ""
        prefs.edit().remove("result").apply()
        return value
    }

    override fun onMainDestroy() {
        activity?.runOnUiThread { miniGameDialog?.dismiss() }
    }

    companion object {
        private const val MINI_GAME_BASE_URL = "https://vozrozhdenie.local/mini-games/"
    }
}
