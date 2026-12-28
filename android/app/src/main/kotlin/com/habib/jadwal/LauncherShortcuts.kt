package com.habib.jadwal

import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import es.antonborri.home_widget.HomeWidgetLaunchIntent

// Dynamic intents preserve the existing task and the screen under the editor.
internal fun publishShortcuts(context: Context) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
    runCatching {
        val manager = context.getSystemService(ShortcutManager::class.java) ?: return
        val existing = manager.dynamicShortcuts.associateBy { it.id }
        fun entry(id: String, path: String, label: String, icon: Int, rank: Int) =
            ShortcutInfo.Builder(context, id)
                .setShortLabel(label)
                .setRank(rank)
                .setIcon(Icon.createWithResource(context, icon))
                .setIntent(Intent(context, MainActivity::class.java).apply {
                    action = HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION
                    data = Uri.parse("ohmyesok://$path")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                }).build()
        val entries = listOf(
            entry("task-new", "day/new?add=1", "Tugas baru", R.drawable.shortcut_task, 0),
            entry("money-new", "money/new", "Catat transaksi", R.drawable.shortcut_money, 1),
        )
        val changes = entries.filter {
            val old = existing[it.id]
            old?.shortLabel != it.shortLabel || old?.intent?.data != it.intent?.data
        }
        if (changes.isNotEmpty() && !manager.isRateLimitingActive) manager.addDynamicShortcuts(changes)
    }
}
