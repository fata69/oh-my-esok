package com.habib.jadwal

import android.app.Activity
import android.app.Notification
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

// Activity and listener run on the same main looper. Persist before notifying Flutter.
private class Inbox(context: Context) {
    private val prefs = context.getSharedPreferences("money_notices", Context.MODE_PRIVATE)
    fun wallet(source: String) = prefs.getString(source, null)
    fun entries(): List<JSONObject> {
        val array = JSONArray(prefs.getString("entries", "[]"))
        val cutoff = System.currentTimeMillis() - 7L * 86400000
        val active = (0 until array.length()).map { array.getJSONObject(it) }
            .filter { it.getLong("at") >= cutoff }
        if (active.size != array.length()) save(active)
        return active
    }

    fun save(rows: List<JSONObject>) {
        prefs.edit().putString("entries", JSONArray(rows).toString()).apply()
    }

    fun configure(source: String, account: String?) {
        require(source in TransactionNotices.sources.values)
        if (account == null) {
            save(entries().filterNot { it.getString("source") == source })
            prefs.edit().remove(source).apply()
        } else {
            require(source != "Gmail" || account.isEmpty())
            prefs.edit().putString(source, account).apply()
        }
    }

    fun clear() = prefs.edit().clear().apply()
}

class MoneyNotificationListener : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val source = TransactionNotices.sources[sbn.packageName] ?: return
        val inbox = Inbox(this)
        val wallet = inbox.wallet(source) ?: return
        val n = sbn.notification
        if (n.flags and (Notification.FLAG_GROUP_SUMMARY or Notification.FLAG_ONGOING_EVENT) != 0) return
        // Extras are supplied by other apps. Malformed bundles must not crash the listener.
        runCatching {
            val title = n.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
            val brief = n.extras.getCharSequence(Notification.EXTRA_TEXT)?.toString().orEmpty()
            val full = n.extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString().orEmpty()
            val body = when {
                full.isBlank() || brief.contains(full) -> brief
                full.contains(brief) -> full
                else -> "$brief $full"
            }
            val notice = TransactionNotices.parse(source, title, body) ?: return
            val at = sbn.postTime
            val key = "${sbn.key}|$at|${notice.amount}|${notice.kind}"
            val id = "notice-" + UUID.nameUUIDFromBytes(key.toByteArray())
            val rows = inbox.entries()
            if (rows.any { it.getString("id") == id }) return
            val entry = JSONObject().put("id", id).put("at", at)
                .put("source", source).put("wallet", wallet)
                .put("amount", notice.amount).put("kind", notice.kind)
                .put("review", notice.review || wallet.isEmpty())
            notice.merchantKey?.let { entry.put("merchantKey", it) }
            inbox.save((rows + entry).takeLast(100))
            MoneyInboxBridge.changed?.invoke()
        }
    }
}

class MoneyInboxBridge(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "esok/money-inbox")
    private val inbox = Inbox(activity)
    private val notify = { channel.invokeMethod("changed", null) }

    companion object {
        internal var changed: (() -> Unit)? = null
    }

    private fun granted(): Boolean {
        val component = ComponentName(activity, MoneyNotificationListener::class.java)
        if (Build.VERSION.SDK_INT >= 27) {
            return activity.getSystemService(NotificationManager::class.java)
                .isNotificationListenerAccessGranted(component)
        }
        return Settings.Secure.getString(activity.contentResolver, "enabled_notification_listeners")
            ?.split(':')?.any { ComponentName.unflattenFromString(it) == component } == true
    }

    init {
        changed = notify
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "read" -> {
                        val sources = TransactionNotices.sources.values.associateWith { inbox.wallet(it) }
                        result.success(mapOf("granted" to granted(), "sources" to sources,
                            "entries" to JSONArray(inbox.entries().filterNot { it.optBoolean("done") }).toString()))
                    }
                    "settings" -> {
                        activity.startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(null)
                    }
                    "configure" -> {
                        inbox.configure(call.argument<String>("source")!!, call.argument("wallet"))
                        result.success(null)
                    }
                    "review" -> {
                        val rows = inbox.entries()
                        rows.firstOrNull { it.getString("id") == call.arguments }?.put("review", true)
                        inbox.save(rows)
                        result.success(null)
                    }
                    "finish" -> {
                        val id = call.arguments as String
                        val rows = inbox.entries().map {
                            if (it.getString("id") == id) JSONObject().put("id", id)
                                .put("at", it.getLong("at")).put("source", it.getString("source"))
                                .put("done", true) else it
                        }
                        inbox.save(rows)
                        result.success(null)
                    }
                    "clear" -> {
                        inbox.clear()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("unavailable", "Akses notifikasi tidak tersedia.", null)
            }
        }
    }

    fun dispose() {
        if (changed === notify) changed = null
        channel.setMethodCallHandler(null)
    }
}
