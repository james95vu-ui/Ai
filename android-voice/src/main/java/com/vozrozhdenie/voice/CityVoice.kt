package com.vozrozhdenie.voice

import android.app.Dialog
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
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

    @UsedByGodot fun giftNotificationsEnabled(): Boolean {
        val host = activity ?: return false
        if (Build.VERSION.SDK_INT >= 33 &&
            host.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        val manager = host.getSystemService(NotificationManager::class.java) ?: return false
        if (!manager.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 26 &&
            manager.getNotificationChannel(GIFT_CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return false
        return true
    }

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

    @Synchronized
    @UsedByGodot fun postGiftNotification(receipt: String, amount: Int): Boolean {
        val host = activity ?: return false
        if (receipt.toLongOrNull()?.let { it > 0 } != true || amount !in 1..1000 || !giftNotificationsEnabled()) return false
        val prefs = host.getSharedPreferences("gift_notification_history", Context.MODE_PRIVATE)
        val posted = prefs.getStringSet("receipts", emptySet()).orEmpty()
        if (receipt in posted) return true
        val manager = host.getSystemService(NotificationManager::class.java) ?: return false
        return try {
            if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(
                    GIFT_CHANNEL, "Переводы супермонет", NotificationManager.IMPORTANCE_DEFAULT
                ))
            }
            @Suppress("DEPRECATION")
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(host, GIFT_CHANNEL)
                else Notification.Builder(host).setDefaults(Notification.DEFAULT_SOUND)
            val launch = host.packageManager.getLaunchIntentForPackage(host.packageName)
                ?: Intent(host, host.javaClass)
            val pending = PendingIntent.getActivity(host, 0, launch,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            manager.notify("super-gift-$receipt", 0, builder
                .setSmallIcon(android.R.drawable.stat_notify_more)
                .setContentTitle("Получен перевод")
                .setContentText("+$amount супермонет")
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setOnlyAlertOnce(true)
                .setAutoCancel(true)
                .setContentIntent(pending)
                .build())
            val latest = (posted + receipt).sortedByDescending { it.toLongOrNull() ?: 0L }.take(200).toSet()
            prefs.edit().putStringSet("receipts", latest).apply()
            true
        } catch (_: SecurityException) {
            false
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

    override fun onMainDestroy() {
        activity?.runOnUiThread { miniGameDialog?.dismiss() }
    }

    companion object {
        private const val GIFT_CHANNEL = "supercoin_transfers"
        private const val MINI_GAME_BASE_URL = "https://vozrozhdenie.local/mini-games/"
    }
}
