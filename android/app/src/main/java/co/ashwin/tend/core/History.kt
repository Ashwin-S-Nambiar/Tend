package co.ashwin.tend.core

import java.time.Instant
import kotlin.math.roundToInt

enum class EntryStatus(val label: String) { Taken("Taken"), Skipped("Skipped"), Missed("Not logged"), Ahead("Not yet") }

data class Entry(
    val medId: String,
    val name: String,
    val due: String,
    val routine: RoutineId?,
    val amount: Double,
    val at: String?,
    val status: EntryStatus,
    val prn: Boolean,
) {
    val day get() = due.take(10)
    val dose get() = Dose(medId, due, routine, amount)
}

data class Period(val from: String, val to: String) {
    val days get() = dayDiff(from, to) + 1
}

fun lastPeriod(n: Int, back: Int = 0, today: String = dayKey()): Period {
    val to = addDays(today, -n * back)
    return Period(addDays(to, -(n - 1)), to)
}

fun monthPeriod(back: Int = 0, today: String = dayKey()): Period {
    val first = parseDay(today).withDayOfMonth(1).minusMonths(back.toLong())
    return Period(addDays(first.toString(), 0), first.plusMonths(1).minusDays(1).toString())
}

fun entries(meds: List<Medicine>, routines: List<Routine>, logs: List<DoseLog>, period: Period, now: Instant): List<Entry> {
    val nk = nowKey(now)
    val last = LinkedHashMap<Pair<String, String>, DoseLog>()
    for (l in logs) if (l.due.take(10) in period.from..period.to) last[l.medId to l.due] = l
    val out = mutableListOf<Entry>()
    for (i in 0 until period.days) {
        val day = addDays(period.from, i)
        for (d in dosesOn(meds, routines, day)) {
            val med = medById(meds, d.medId) ?: continue
            val log = last.remove(d.medId to d.due)
            val status = when {
                log?.status == DoseStatus.Taken -> EntryStatus.Taken
                log?.status == DoseStatus.Skipped -> EntryStatus.Skipped
                d.due > nk || (day == nk.take(10) && minutesLate(d.due, now) < 120) -> EntryStatus.Ahead
                else -> EntryStatus.Missed
            }
            out += Entry(d.medId, med.name, d.due, d.routine, log?.amount ?: d.amount ?: med.amount, log?.at, status, false)
        }
    }
    for (l in last.values) {
        if (l.status == DoseStatus.Snoozed) continue
        val med = medById(meds, l.medId) ?: continue
        out += Entry(
            l.medId, med.name, l.due, null, l.amount ?: med.amount, l.at,
            if (l.status == DoseStatus.Taken) EntryStatus.Taken else EntryStatus.Skipped,
            med.schedule is Schedule.Prn,
        )
    }
    return out.sortedWith(compareByDescending<Entry> { it.due }.thenBy { it.name })
}

data class Tally(val taken: Int, val skipped: Int, val missed: Int) {
    val total get() = taken + skipped + missed
    val percent get() = if (total == 0) null else (taken * 100f / total).roundToInt()
}

fun tally(list: List<Entry>): Tally {
    val due = list.filter { !it.prn }
    return Tally(
        due.count { it.status == EntryStatus.Taken },
        due.count { it.status == EntryStatus.Skipped },
        due.count { it.status == EntryStatus.Missed },
    )
}

fun record(data: Data, entry: Entry, status: DoseStatus, at: String? = null): Outcome {
    val prev = data.logs.lastOrNull { it.medId == entry.medId && it.due == entry.due }
    val was = if (prev?.status == DoseStatus.Taken) prev.amount ?: entry.amount else 0.0
    val takes = if (status == DoseStatus.Taken) entry.amount else 0.0
    val stamp = at ?: entry.due.take(16)
    val (a, u1) = putLogs(data, listOf(DoseLog(entry.medId, entry.due, status, if (status == DoseStatus.Taken) entry.amount else null, stamp)))
    val (b, u2) = adjustStock(a, listOf(StockChange(entry.medId, was - takes)))
    val text = if (status == DoseStatus.Taken) "${entry.name} taken at ${fmtTime(stamp)}" else "${entry.name} skipped"
    return Outcome(b, { d -> u1(u2(d)) }, text, if (status == DoseStatus.Taken) Feel.Taken else Feel.Skip)
}

fun erase(data: Data, entry: Entry): Outcome {
    val prev = data.logs.filter { it.medId == entry.medId && it.due == entry.due }
    val was = prev.lastOrNull()?.takeIf { it.status == DoseStatus.Taken }?.let { it.amount ?: entry.amount } ?: 0.0
    val (b, u) = adjustStock(data.copy(logs = data.logs - prev.toSet()), listOf(StockChange(entry.medId, was)))
    val undo: Edit = { d -> u(d).let { it.copy(logs = it.logs + prev) } }
    return Outcome(b, undo, "${entry.name} cleared", Feel.Quiet)
}

private fun cell(s: String): String {
    val safe = if (s.firstOrNull() in listOf('=', '+', '-', '@')) "'$s" else s
    return if (safe.any { it == ',' || it == '"' || it == '\n' }) "\"${safe.replace("\"", "\"\"")}\"" else safe
}

fun historyCsv(meds: List<Medicine>, list: List<Entry>): String =
    (listOf("Date,Due,Medicine,Dose,Status,Logged at") + list.filter { it.status != EntryStatus.Ahead }.sortedBy { it.due }.map { e ->
        val med = medById(meds, e.medId)
        listOf(
            e.day,
            if (e.prn) "" else e.due.drop(11).take(5),
            e.name,
            med?.let { medicineDose(it, e.amount) } ?: "",
            e.status.label,
            if (e.status == EntryStatus.Taken) (e.at ?: "").replace('T', ' ').take(16) else "",
        ).joinToString(",", transform = ::cell)
    }).joinToString("\n")
