package com.habib.jadwal

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.BroadcastReceiver
import android.view.View
import es.antonborri.home_widget.HomeWidgetPlugin
import android.content.Intent
import android.net.Uri
import android.graphics.BitmapFactory
import java.io.File
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import org.json.JSONObject
import java.text.NumberFormat
import java.time.LocalDate
import java.time.Instant
import java.time.ZoneId
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.util.Locale

internal fun walletLink(context: Context, uri: String): PendingIntent {
    val intent = Intent(context, MainActivity::class.java).apply {
        data = Uri.parse(uri)
        action = HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
    }
    return PendingIntent.getActivity(context, 462, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
}

internal fun refreshSmartWallet(context: Context) {
    val manager = AppWidgetManager.getInstance(context)
    val ids = manager.getAppWidgetIds(ComponentName(context, SmartWalletProvider::class.java))
    if (ids.isNotEmpty()) SmartWalletProvider().onUpdate(context, manager, ids)
}

internal fun JSONObject.bills(): List<JSONObject> {
    val raw = optJSONArray("bills") ?: return emptyList()
    return (0 until raw.length()).mapNotNull { raw.optJSONObject(it) }
}

private data class Next(val at: LocalDateTime, val title: String, val url: String)

private fun selectWallet(context: Context, data: JSONObject, widgetId: Int, advance: Boolean): JSONObject {
    val wallets = data.optJSONArray("wallets")
    val prefs = HomeWidgetPlugin.getData(context)
    val favorite = data.optString("walletId")
    val baseKey = "smart_default_$widgetId"
    val selectedKey = "smart_selected_$widgetId"
    val selected = if (prefs.getString(baseKey, null) == favorite)
        prefs.getString(selectedKey, null) else null
    val list = if (wallets == null) emptyList() else
        (0 until wallets.length()).mapNotNull { wallets.optJSONObject(it) }
    val current = list.indexOfFirst { it.optString("walletId") == selected }
        .takeIf { it >= 0 } ?: list.indexOfFirst { it.optString("walletId") == favorite }.coerceAtLeast(0)
    val wallet = if (list.isEmpty()) data else list[if (advance) (current + 1) % list.size else current]
    val id = wallet.optString("walletId")
    if (id != selected) {
        prefs.edit().putString(baseKey, favorite).putString(selectedKey, id).apply()
    }
    return wallet
}

/** The receiver has no launcher intent and never starts a Flutter engine. */
class WalletSwitchReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        val manager = AppWidgetManager.getInstance(context)
        if (manager.getAppWidgetInfo(id)?.provider != ComponentName(context, SmartWalletProvider::class.java)) return
        val prefs = HomeWidgetPlugin.getData(context)
        val snapshot = readObject(prefs.getString("money_summary_json", "{}"))
        selectWallet(context, snapshot, id, advance = true)
        SmartWalletProvider().onUpdate(context, manager, intArrayOf(id))
    }
}

internal fun smartWalletViews(context: Context, views: RemoteViews, snapshot: JSONObject, widgetId: Int): RemoteViews {
    val data = selectWallet(context, snapshot, widgetId, advance = false)
    val canSwitch = (snapshot.optJSONArray("wallets")?.length() ?: 0) > 1
    views.setViewVisibility(R.id.smart_switch, if (canSwitch) View.VISIBLE else View.GONE)
    if (canSwitch) {
        val intent = Intent(context, WalletSwitchReceiver::class.java)
            .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
        views.setOnClickPendingIntent(R.id.smart_switch, PendingIntent.getBroadcast(
            context, widgetId, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
    }
    val print = data.optString("print")
    val bitmap = if (Regex("wallet-print-1-[A-Za-z]+[.]png").matches(print)) {
        BitmapFactory.decodeFile(File(context.filesDir, print).path)
    } else null
    views.setImageViewBitmap(R.id.smart_print, bitmap)
    val ink = if (bitmap == null) context.getColor(R.color.agenda_widget_ink) else data.optLong("ink").toInt()
    views.setTextColor(R.id.smart_name, ink)
    views.setTextColor(R.id.smart_balance, ink)
    views.setInt(R.id.smart_switch, "setColorFilter", ink)
    val masked = snapshot.optBoolean("masked")
    val walletId = data.optString("walletId")
    val locale = Locale.forLanguageTag("id-ID")
    val amount = (data.opt("balance") as? Number)?.toLong()
    views.setTextViewText(R.id.smart_name, data.optString("wallet", "Dompet"))
    views.setTextViewText(R.id.smart_balance, when {
        masked -> "Rp ••••••"
        amount == null -> "—"
        else -> "Rp " + NumberFormat.getIntegerInstance(locale).format(amount)
    })
    val agenda = TaskWidgetProvider.agenda(context)
    val now = LocalDateTime.now().withSecond(0).withNano(0)
    fun task(date: LocalDate, item: JSONObject): Next? {
        if (item.optBoolean("done") || agenda.snoozed.containsKey(item.optString("id"))) return null
        val raw = item.optString("time").replace('.', ':')
        val time = runCatching { LocalTime.parse(raw) }.getOrNull()
        val at = date.atTime(time ?: LocalTime.MAX)
        if (at < now) return null
        return Next(at, item.optString("title"), "ohmyesok://day/$date")
    }
    val next = buildList {
        agenda.tasks.mapNotNullTo(this) { task(agenda.date, it) }
        for ((id, reminder) in agenda.snoozed) {
            val at = LocalDateTime.ofInstant(Instant.ofEpochMilli(reminder.until), ZoneId.systemDefault())
            add(Next(at, reminder.title, "ohmyesok://task/" + Uri.encode(id)))
        }
        agenda.next?.let { task(it.date, it.item)?.let(::add) }
        snapshot.bills().firstOrNull { it.optString("account") == walletId }?.let {
            val date = runCatching { LocalDate.parse(it.optString("date")) }.getOrNull() ?: return@let
            val title = if (masked) "Tagihan" else it.optString("name") +
                (if (it.optBoolean("short")) " · Saldo kurang" else "")
            add(Next(date.atTime(9, 0), title, "ohmyesok://money/bills"))
        }
    }.minByOrNull { it.at }
    val summary = next?.let {
        val day = it.at.toLocalDate()
        val label = when (day) {
            now.toLocalDate() -> if (it.at.toLocalTime() == LocalTime.MAX) "Hari ini" else it.at.format(DateTimeFormatter.ofPattern("HH.mm"))
            now.toLocalDate().plusDays(1) -> "Besok"
            else -> day.format(DateTimeFormatter.ofPattern("d MMM", locale))
        }
        "$label · ${it.title}"
    }
    views.setTextViewText(R.id.smart_next, summary ?: "Tidak ada pengingat")
    views.setOnClickPendingIntent(R.id.money_root, walletLink(context, "ohmyesok://money/account?wallet=" + Uri.encode(walletId)))
    views.setOnClickPendingIntent(R.id.smart_next, walletLink(context, next?.url ?: "ohmyesok://money"))
    views.setOnClickPendingIntent(R.id.money_plus, walletLink(context, "ohmyesok://money/new?wallet=" + Uri.encode(walletId)))
    return views
}
