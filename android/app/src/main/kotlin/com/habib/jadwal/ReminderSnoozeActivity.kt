package com.habib.jadwal

import android.app.Activity
import android.app.AlertDialog
import android.os.Bundle
import android.util.Log
import java.time.ZonedDateTime

/** A direct notification activity keeps snoozing available without starting Flutter. */
class ReminderSnoozeActivity : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        window.setBackgroundDrawableResource(android.R.color.transparent)
        window.setDimAmount(0f)
        val choices = SnoozeOption.entries
        AlertDialog.Builder(this)
            .setTitle("Tunda pengingat")
            .setItems(choices.map { it.label }.toTypedArray()) { _, position ->
                try {
                    AgendaReminders.snooze(this, intent, choices[position].until(ZonedDateTime.now()))
                } catch (error: Exception) {
                    Log.w("EsokReminders", "Unable to defer task", error)
                }
            }
            .setOnDismissListener { finish() }
            .show()
    }
}
