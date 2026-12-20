package com.vozrozhdenie.voice

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import com.google.firebase.messaging.FirebaseMessaging

internal object ReleaseUpdates {
    private const val CHANNEL = "game_releases"
    private const val TOPIC = "voz_chr_android_releases_v1"
    private const val TAG = "game-release"
    private val versionPattern = Regex("""(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})""")

    private fun prefs(context: Context) = context.getSharedPreferences("release_updates_v1", Context.MODE_PRIVATE)

    fun enabled(context: Context): Boolean = prefs(context).getBoolean("enabled", false)

    @Synchronized
    fun setEnabled(context: Context, enabled: Boolean): Boolean {
        if (!TransferPush.configured(context) || !prefs(context).edit().putBoolean("enabled", enabled).commit())
            return false
        if (!enabled) context.getSystemService(NotificationManager::class.java)?.cancel(TAG, 0)
        sync(context)
        return true
    }

    @Synchronized
    fun sync(context: Context) {
        if (!TransferPush.configured(context) || !prefs(context).contains("enabled")) return
        if (enabled(context)) FirebaseMessaging.getInstance().subscribeToTopic(TOPIC)
        else FirebaseMessaging.getInstance().unsubscribeFromTopic(TOPIC)
    }

    private fun rank(value: String): Long? = versionPattern.matchEntire(value)?.groupValues?.drop(1)
        ?.fold(0L) { total, part -> total * 10_000 + part.toLong() }

    @Synchronized
    fun receive(context: Context, version: String) {
        val code = rank(version) ?: return
        @Suppress("DEPRECATION")
        val installed = runCatching { context.packageManager.getPackageInfo(context.packageName, 0).versionName }
            .getOrNull()?.let { rank(it) } ?: return
        val prefs = prefs(context)
        if (!enabled(context) || code <= installed || code <= prefs.getLong("last_release", 0L)) return
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (!manager.areNotificationsEnabled()) return
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL, "Обновления игры", NotificationManager.IMPORTANCE_DEFAULT))
            if (manager.getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return
        }
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return
        val pending = PendingIntent.getActivity(context, 1, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
            else Notification.Builder(context).setDefaults(Notification.DEFAULT_SOUND)
        try {
            manager.notify(TAG, 0, builder.withWinterGameIcon(context)
                .setContentTitle("Вышла новая версия")
                .setContentText("Доступна версия $version игры «Возрождение ЧР».")
                .setContentIntent(pending)
                .setAutoCancel(true)
                .build())
            prefs.edit().putLong("last_release", code).commit()
        } catch (_: SecurityException) {
            // Notification permission can be revoked while posting.
        }
    }
}
