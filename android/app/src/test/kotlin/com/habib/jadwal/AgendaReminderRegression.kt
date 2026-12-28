package com.habib.jadwal

fun main() {
    val monday = "2026-11-23"
    val tuesday = "2026-11-24"
    val time = "08:00"
    val weekdays = ReminderRule(monday, null, "1,2,3,4,5", time)
    val notDone = ReminderTask(monday, time, false, false, null)
    val done = notDone.copy(done = true)
    val recurringDone = done.copy(series = "absen")

    fun delivers(
        id: String, day: String, stored: ReminderTask?, widgetDone: Boolean? = null,
        rules: List<ReminderRule> = listOf(weekdays),
    ) = shouldDeliverReminder(id, day, time, widgetDone, stored) { rules }

    check(delivers("one-off", monday, notDone))
    check(!delivers("one-off", monday, done))
    check(!delivers("one-off", monday, notDone, true))
    check(delivers("one-off", monday, done, false))
    check(!delivers("one-off", monday, null))
    check(!delivers("one-off", monday, notDone.copy(time = "10:00")))
    check(!delivers("one-off", monday, notDone.copy(skipped = true), false))

    val absenMonday = "occ:absen:$monday"
    val absenTuesday = "occ:absen:$tuesday"
    check(!delivers(absenMonday, monday, recurringDone))
    check(!delivers(absenMonday, monday, null, true))
    check(delivers(absenMonday, monday, recurringDone, false))
    check(delivers(absenTuesday, tuesday, null))
    check(!delivers(absenTuesday, tuesday, null, rules = emptyList()))
    check(!delivers(absenTuesday, tuesday, null, rules = listOf(weekdays.copy(ends = tuesday))))
    check(!delivers(absenTuesday, tuesday, null, rules = listOf(weekdays.copy(time = "09:00"))))
    check(!shouldDeliverReminder("one-off", monday, time, null, notDone, true) { emptyList() })
    check(shouldDeliverReminder("one-off", monday, time, null, notDone.copy(persistent = true), true) { emptyList() })
    check(!shouldDeliverReminder(absenMonday, monday, time, null, null, true) { listOf(weekdays) })
    check(shouldDeliverReminder(absenMonday, monday, time, null, null, true) { listOf(weekdays.copy(persistent = true)) })
    val now = java.time.ZonedDateTime.parse("2026-12-31T23:55:00+07:00[Asia/Jakarta]")
    val nowMs = now.toInstant().toEpochMilli()
    check(SnoozeOption.TEN.until(now) == nowMs + 600_000L)
    check(SnoozeOption.HALF_HOUR.until(now) == nowMs + 1_800_000L)
    check(SnoozeOption.HOUR.until(now) == nowMs + 3_600_000L)
    check(SnoozeOption.TOMORROW.until(now) == nowMs + 485 * 60_000L)
    println("Agenda reminder eligibility and snooze cases passed")
}
