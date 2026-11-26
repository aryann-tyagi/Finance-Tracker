package dev.local.pocket_ledger

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

object Reminders {
    const val CHANNEL = "recipient_review_v1"
    fun createChannel(context: Context) {
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(CHANNEL, "Payment review", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Identify recipients and review possible duplicate payments"
                lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            })
    }
    fun enabled(context: Context): Boolean {
        val manager = context.getSystemService(NotificationManager::class.java)
        return manager.areNotificationsEnabled() &&
            manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE
    }
    fun show(context: Context, id: String) {
        createChannel(context)
        if (!enabled(context)) return
        val intent = Intent(context, MainActivity::class.java).apply {
            action = "dev.local.pocket_ledger.REVIEW"
            data = Uri.parse("pocketledger://review/$id")
            putExtra("entryId", id)
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pending = PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val public = Notification.Builder(context, CHANNEL).setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("Pocket Ledger").setContentText("A payment is ready to review").build()
        val notification = Notification.Builder(context, CHANNEL).setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("Payment ready to review")
            .setContentText("Tap to confirm the details and add a person.")
            .setContentIntent(pending).setAutoCancel(true).setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PRIVATE).setPublicVersion(public)
            .setCategory(Notification.CATEGORY_REMINDER).build()
        try { context.getSystemService(NotificationManager::class.java).notify(id, 1, notification) }
        catch (_: SecurityException) { /* Permission was revoked; the durable inbox remains. */ }
    }
    fun cancel(context: Context, id: String) = context.getSystemService(NotificationManager::class.java).cancel(id, 1)
}

class PaymentListener : NotificationListenerService() {
    override fun onListenerConnected() {
        super.onListenerConnected()
        // Reconcile only currently visible notifications; this is not payment history.
        activeNotifications?.forEach { onNotificationPosted(it) }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (sbn.packageName == packageName || sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        val store = LedgerStore(applicationContext)
        if (!store.accepts(sbn.packageName)) return
        val extras = sbn.notification.extras
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val body = (extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT))?.toString().orEmpty()
        // Notification text is used in memory only, never logged or persisted.
        val text = "$title $body"
        LedgerRuntime.executor.execute {
            try {
                val id = store.ingest(sbn.packageName, sbn.key, sbn.postTime, text)
                if (id != null) Reminders.show(applicationContext, id)
                LedgerRuntime.changed?.invoke()
            } catch (_: Exception) {
                store.settings.edit().putBoolean("captureError", true).apply()
                LedgerRuntime.changed?.invoke()
            }
        }
    }
}
