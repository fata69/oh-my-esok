package com.habib.jadwal

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId

/** One inexact alarm for the next event. Always consult the latest unpaid
 * snapshot on delivery, including after payment, reboot or timezone change. */
class BillReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        sync(context)
        refreshSmartWallet(context)
    }

    companion object {
        private const val CHANNEL = "wallet_bills"
        private const val PREFIX = "bill:"
        private const val SENT = "bill_alerts_sent"

        fun sync(context: Context) {
            val prefs = HomeWidgetPlugin.getData(context)
            val json = runCatching { JSONObject(prefs.getString("money_summary_json", "{}")!!) }.getOrNull() ?: return
            val today = LocalDate.now()
            val now = LocalDateTime.now()
            val masked = json.optBoolean("masked")
            val alarm = context.getSystemService(AlarmManager::class.java)
            val intent = PendingIntent.getBroadcast(context, 3924, Intent(context, BillReminderReceiver::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val notifications = context.getSystemService(NotificationManager::class.java)
            val sent = prefs.getStringSet(SENT, emptySet()).orEmpty()
            val keep = mutableSetOf<String>()
            var next: LocalDateTime? = null
            val allowed = (Build.VERSION.SDK_INT < 33 || ContextCompat.checkSelfPermission(context,
                Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) &&
                NotificationManagerCompat.from(context).areNotificationsEnabled()
            for (bill in if (json.optBoolean("billAlerts", true)) json.bills() else emptyList()) {
                val due = runCatching { LocalDate.parse(bill.getString("date")) }.getOrNull() ?: continue
                val short = bill.optBoolean("short")
                val day = if (short && today < due) due.minusDays(1) else due
                val at = day.atTime(9, 0)
                if (at > now) {
                    if (next == null || at < next) next = at
                    continue
                }
                if (day < today) continue
                val key = PREFIX + bill.getString("id") + ":" + day + ":" + due + ":" + masked + ":" + short
                if (due > today && (next == null || due.atTime(9, 0) < next)) next = due.atTime(9, 0)
                if (!allowed) continue
                keep.add(key)
                if (key in sent) continue
                if (Build.VERSION.SDK_INT >= 26) {
                    notifications.createNotificationChannel(NotificationChannel(CHANNEL, "Pengingat tagihan", NotificationManager.IMPORTANCE_DEFAULT))
                }
                val name = if (masked) "Tagihan" else bill.getString("name")
                val timing = if (due == today) "hari ini" else "besok"
                val message = when {
                    masked -> "Buka dompet untuk memeriksa saldo"
                    short -> "Saldo dompet belum cukup"
                    else -> "Saldo dompet cukup"
                }
                val note = NotificationCompat.Builder(context, CHANNEL)
                    .setSmallIcon(R.drawable.ic_stat_esok)
                    .setContentTitle("$name jatuh tempo $timing")
                    .setContentText(message)
                    .setContentIntent(walletLink(context, "ohmyesok://money/bills"))
                    .setAutoCancel(true).setOnlyAlertOnce(true)
                    .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
                    .setCategory(NotificationCompat.CATEGORY_REMINDER).build()
                try { notifications.notify(key, 1, note) } catch (_: SecurityException) { keep.remove(key) }
            }
            for (key in sent - keep) notifications.cancel(key, 1)
            if (keep != sent) prefs.edit().putStringSet(SENT, keep).apply()
            if (next == null) alarm.cancel(intent)
            else alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,
                next.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli(), intent)
        }
    }
}
