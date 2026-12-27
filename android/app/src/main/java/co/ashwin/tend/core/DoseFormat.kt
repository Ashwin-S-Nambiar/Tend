package co.ashwin.tend.core

import java.time.Instant
import java.math.BigDecimal
import java.math.RoundingMode
import java.text.DecimalFormat
import java.text.DecimalFormatSymbols
import java.util.Locale
import kotlin.math.abs
import kotlin.math.floor
import kotlin.math.roundToInt


private val numFmt = DecimalFormat("#,##0.###", DecimalFormatSymbols(Locale.ENGLISH))

fun fmtNum(n: Double): String = numFmt.format(BigDecimal(n).setScale(3, RoundingMode.HALF_EVEN))

private val FRACTIONS = mapOf(25 to "¼", 50 to "½", 75 to "¾")

fun fmtAmount(n: Double): String {
    val whole = floor(n)
    val frac = FRACTIONS[((n - whole) * 100).roundToInt()]
    if (frac != null) return if (whole != 0.0) "${whole.toInt()}$frac" else frac
    return fmtNum(n)
}

fun fmtStrength(s: Strength) = "${fmtNum(s.value)} ${s.unit.label}"

private val NOUN = mapOf(
    Form.Tablet to ("tablet" to "tablets"),
    Form.Capsule to ("capsule" to "capsules"),
    Form.Liquid to ("ml" to "ml"),
    Form.Drops to ("drop" to "drops"),
    Form.Puff to ("puff" to "puffs"),
    Form.Injection to ("injection" to "injections"),
    Form.Patch to ("patch" to "patches"),
    Form.Cream to ("application" to "applications"),
)

val FORM_NAME = mapOf(
    Form.Tablet to "Tablet",
    Form.Capsule to "Capsule",
    Form.Liquid to "Liquid",
    Form.Drops to "Drops",
    Form.Puff to "Inhaler",
    Form.Injection to "Injection",
    Form.Patch to "Patch",
    Form.Cream to "Cream",
)

fun fmtDose(form: Form, amount: Double): String {
    val (one, many) = NOUN.getValue(form)
    return "${fmtAmount(amount)} ${if (amount > 0 && amount <= 1) one else many}"
}

val FOOD_TEXT = mapOf(
    Food.Before to "before food",
    Food.With to "with food",
    Food.After to "after food",
    Food.Empty to "on an empty stomach",
)

fun medicineDose(med: Medicine, amount: Double = med.amount): String {
    if (med.form == Form.Cream && med.instructions != null) return med.instructions
    return med.doseUnit?.let { "${fmtAmount(amount)} ${it.label}" } ?: fmtDose(med.form, amount)
}

private fun variedDose(med: Medicine, amounts: List<Double>): String {
    if (med.form == Form.Cream && med.instructions != null) return med.instructions
    val unit = med.doseUnit?.label ?: NOUN.getValue(med.form).second
    return "${amounts.joinToString(" / ") { fmtAmount(it) }} $unit"
}

fun doseText(med: Medicine, amount: Double? = null): String {
    val at = med.schedule.anchors
    val varies = at != null && at.any { it.amount != null && it.amount != med.amount }
    return if (amount == null && varies) variedDose(med, at.map { it.amount ?: med.amount })
    else medicineDose(med, amount ?: med.amount)
}

private fun strengthText(med: Medicine) = med.strengthLabel ?: med.strength?.let(::fmtStrength)

fun doseLine(med: Medicine, withFood: Boolean = true, amount: Double? = null): String =
    listOfNotNull(strengthText(med), doseText(med, amount), med.site, if (withFood) med.food?.let(FOOD_TEXT::getValue) else null).joinToString(" · ")

fun doseNote(med: Medicine, withFood: Boolean = true, extra: String? = null): String =
    listOfNotNull(strengthText(med), med.site, if (withFood) med.food?.let(FOOD_TEXT::getValue) else null, extra).joinToString(" · ")

fun keepTogether(text: String): String =
    text.split(" · ").joinToString("\u00A0· ") { if (it.length <= 24) it.replace(' ', '\u00A0') else it }

fun minutesLate(due: String, now: Instant): Int = Math.floorDiv(java.time.Duration.between(dueDate(due), now).seconds, 60L).toInt()

fun fmtGap(due: String, now: Instant): String? {
    val m = minutesLate(due, now)
    if (abs(m) < 5 || abs(m) >= 720) return null
    return if (m > 0) "${fmtOffset(m)} ago" else "in ${fmtOffset(m)}"
}

fun fmtDrift(due: String, at: String): String? {
    val m = minutesLate(due, dueDate(at))
    return if (abs(m) < 15) null else "${fmtOffset(m)} ${if (m > 0) "after" else "before"}"
}

fun fmtOffset(min: Int): String {
    val m = abs(min)
    if (m < 60) return "$m min"
    return if (m % 60 == 0) "${m / 60} h" else "${m / 60} h ${m % 60} min"
}

fun anchorText(a: Anchor): String = when (a) {
    is Anchor.AtTime -> "at ${fmtTime(a.time)}"
    is Anchor.AtRoutine -> {
        val name = ROUTINE_NAME.getValue(a.routine).lowercase()
        val where = if (a.routine == RoutineId.Wake) "waking up" else name
        if (a.offsetMin == 0) {
            if (a.routine == RoutineId.Wake) "on waking" else "at $name"
        } else "${fmtOffset(a.offsetMin)} ${if (a.offsetMin < 0) "before" else "after"} $where"
    }
}

private fun list(xs: List<String>) = joinNames(xs)

private val DAY = listOf("Sundays", "Mondays", "Tuesdays", "Wednesdays", "Thursdays", "Fridays", "Saturdays")

private val ROUTINE_BASE = mapOf(
    RoutineId.Wake to 420,
    RoutineId.Breakfast to 480,
    RoutineId.Lunch to 810,
    RoutineId.Dinner to 1230,
    RoutineId.Bed to 1350,
)

private fun sortKey(a: Anchor) = when (a) {
    is Anchor.AtTime -> toMin(a.time)
    is Anchor.AtRoutine -> ROUTINE_BASE.getValue(a.routine) + a.offsetMin
}

private fun anchorsText(at: List<Anchor>): String {
    val runs = mutableListOf<MutableList<Anchor>>()
    for (a in at.sortedBy(::sortKey)) {
        val last = runs.lastOrNull()?.last()
        val joins = a is Anchor.AtRoutine && last is Anchor.AtRoutine && a.offsetMin == last.offsetMin && RoutineId.Wake !in listOf(a.routine, last.routine)
        if (joins) runs.last() += a else runs += mutableListOf(a)
    }
    val parts = runs.map { run ->
        val rest = run.drop(1).map { ROUTINE_NAME.getValue((it as Anchor.AtRoutine).routine).lowercase() }
        list(listOf(anchorText(run[0])) + rest)
    }
    return if (runs.any { it.size > 1 } && parts.size > 1) parts.dropLast(1).joinToString(", ") + ", and " + parts.last() else list(parts)
}

fun scheduleParts(s: Schedule): Pair<String, String?> {
    val text = scheduleText(s)
    val at = s.anchors ?: return text to null
    val times = anchorsText(at)
    return text.removeSuffix(", $times") to times.replaceFirstChar { it.uppercase() }
}

fun scheduleText(s: Schedule): String = when (s) {
    is Schedule.Daily -> "Every day, ${anchorsText(s.at)}"
    is Schedule.Weekdays -> {
        val days = s.days.sortedBy { (it + 6) % 7 }
        val named = if (days.size == 5 && 0 !in days && 6 !in days) "Weekdays" else list(days.map { DAY.getOrElse(it) { "" } })
        "$named, ${anchorsText(s.at)}"
    }
    is Schedule.Interval -> "Every ${if (s.everyDays == 2) "other day" else "${s.everyDays} days"}, ${anchorsText(s.at)}"
    is Schedule.Cycle -> "${s.on} days on, ${s.off} off, ${anchorsText(s.at)}"
    is Schedule.Once -> "Once, ${fmtDay(s.`when`.take(10), "d MMM")} at ${fmtTime(s.`when`)}"
    is Schedule.Prn -> listOfNotNull(
        "When needed",
        s.minGapH?.takeIf { it > 0 }?.let { "${fmtNum(it)} h apart" },
        s.maxPerDay?.takeIf { it > 0 }?.let { "up to $it a day" },
    ).joinToString(", ")
}

fun shortSchedule(s: Schedule): String = when (s) {
    is Schedule.Daily -> when (s.at.size) { 1 -> "Once a day"; 2 -> "Twice a day"; else -> "${s.at.size} times a day" }
    is Schedule.Weekdays -> if (s.days.size == 1) DAY.getOrElse(s.days[0]) { "" } else "${s.days.size} days a week"
    is Schedule.Interval -> if (s.everyDays == 2) "Every other day" else "Every ${s.everyDays} days"
    is Schedule.Cycle -> "${s.on} on, ${s.off} off"
    is Schedule.Once -> "Once"
    is Schedule.Prn -> "When needed"
}

fun midLine(s: Schedule): String = if (s is Schedule.Weekdays) shortSchedule(s) else shortSchedule(s).lowercase()

fun plural(n: Int, one: String, many: String = "${one}s") = "$n ${if (n == 1) one else many}"
