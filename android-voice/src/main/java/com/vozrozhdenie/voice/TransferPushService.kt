package com.vozrozhdenie.voice

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.os.Build
import android.os.SystemClock
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import java.util.UUID

internal fun Notification.Builder.withWinterGameIcon(context: Context): Notification.Builder =
    setSmallIcon(R.drawable.ic_transfer_notification)
        .setLargeIcon(Icon.createWithResource(context, R.drawable.ic_winter_notification_large))

internal object TransferPush {
    const val CHANNEL = "supercoin_transfers"
    private const val PREFS = "transfer_push_binding_v1"
    private const val KIND = "transfer_received"
    @Volatile private var token = ""
    private var nextTokenRead = 0L

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun notificationPrefs(context: Context) =
        context.getSharedPreferences("gift_notification_settings", Context.MODE_PRIVATE)

    @Synchronized
    fun setMuted(context: Context, muted: Boolean): Boolean {
        if (notificationPrefs(context).getBoolean("muted", false) == muted) return true
        if (!notificationPrefs(context).edit().putBoolean("muted", muted).commit()) return false
        if (muted) context.getSystemService(NotificationManager::class.java)?.let { manager ->
            manager.activeNotifications.filter { it.tag?.startsWith("super-gift-") == true }
                .forEach { manager.cancel(it.tag, it.id) }
        }
        return true
    }

    fun configured(context: Context): Boolean =
        FirebaseApp.getApps(context).any { it.name == FirebaseApp.DEFAULT_APP_NAME }

    fun allowed(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        val manager = context.getSystemService(NotificationManager::class.java) ?: return false
        return manager.areNotificationsEnabled() && (Build.VERSION.SDK_INT < 26 ||
            manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
    }

    @Synchronized
    fun binding(context: Context, actor: String): String {
        val p = prefs(context)
        return if (p.getString("actor", "") == actor) p.getString("binding", "").orEmpty() else ""
    }

    @Synchronized
    fun enable(context: Context, actor: String): Boolean {
        if (!configured(context) || runCatching { UUID.fromString(actor) }.isFailure) return false
        if (binding(context, actor).isNotEmpty()) return true
        return prefs(context).edit().putString("actor", actor).putString("binding", UUID.randomUUID().toString()).commit()
    }

    @Synchronized
    fun clear(context: Context): Boolean {
        if (!prefs(context).edit().clear().commit()) return false
        val manager = context.getSystemService(NotificationManager::class.java) ?: return true
        manager.activeNotifications.filter { it.tag?.startsWith("super-gift-") == true }
            .forEach { manager.cancel(it.tag, it.id) }
        return true
    }

    @Synchronized
    fun readToken(context: Context, expectedBinding: String): String {
        if (!configured(context) || !allowed(context) || expectedBinding.isEmpty() ||
            prefs(context).getString("binding", "") != expectedBinding) return ""
        val now = SystemClock.elapsedRealtime()
        if (now >= nextTokenRead) {
            nextTokenRead = now + 60_000
            FirebaseMessaging.getInstance().token.addOnSuccessListener { token = it }
        }
        return token
    }

    fun onToken(value: String) { token = value }

    @Synchronized
    fun receive(context: Context, data: Map<String, String>) {
        val binding = prefs(context).getString("binding", "").orEmpty()
        if (data["kind"] != KIND || binding.isEmpty() || data["binding"] != binding) return
        val receipt = data["receipt"] ?: return
        // Never put sender details or a balance into the FCM payload.
        post(context, receipt, 0)
    }

    @Synchronized
    fun post(context: Context, receipt: String, amount: Int): Boolean {
        if (notificationPrefs(context).getBoolean("muted", false) || receipt.toLongOrNull()?.let { it > 0 } != true || amount !in 0..100_000 || !allowed(context)) return false
        val history = context.getSharedPreferences("gift_notification_history", Context.MODE_PRIVATE)
        val posted = history.getStringSet("receipts", emptySet()).orEmpty()
        if (receipt in posted) return true
        val manager = context.getSystemService(NotificationManager::class.java) ?: return false
        return try {
            if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(CHANNEL, "Переводы супермонет", NotificationManager.IMPORTANCE_DEFAULT))
            }
            @Suppress("DEPRECATION")
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
                else Notification.Builder(context).setDefaults(Notification.DEFAULT_SOUND)
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return false
            val pending = PendingIntent.getActivity(context, 0, launch, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            manager.notify("super-gift-$receipt", 0, builder
                .withWinterGameIcon(context)
                .setContentTitle("Получен перевод")
                .setContentText(if (amount > 0) "+$amount супермонет" else "Открой игру, чтобы посмотреть перевод.")
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setOnlyAlertOnce(true)
                .setAutoCancel(true)
                .setContentIntent(pending)
                .build())
            val latest = (posted + receipt).sortedByDescending { it.toLongOrNull() ?: 0L }.take(200).toSet()
            history.edit().putStringSet("receipts", latest).commit()
            true
        } catch (_: SecurityException) {
            false
        }
    }
}

class TransferPushService : FirebaseMessagingService() {
    override fun onNewToken(token: String) {
        TransferPush.onToken(token)
        ReleaseUpdates.sync(applicationContext)
    }
    override fun onMessageReceived(message: RemoteMessage) {
        if (message.data["kind"] == "game_release") {
            ReleaseUpdates.receive(applicationContext, message.data["version"].orEmpty())
        } else {
            TransferPush.receive(applicationContext, message.data)
        }
    }
}
