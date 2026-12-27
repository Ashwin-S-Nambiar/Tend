package co.ashwin.tend.ui.screens

import co.ashwin.tend.ui.Ruled
import co.ashwin.tend.ui.edge
import co.ashwin.tend.ui.SwipeRow
import co.ashwin.tend.ui.SwipeAct
import co.ashwin.tend.ui.GlassMenu
import co.ashwin.tend.ui.TitleRow
import co.ashwin.tend.ui.LocalBottom
import android.content.Context
import android.content.Intent
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import co.ashwin.tend.core.DoseStatus
import co.ashwin.tend.core.Entry
import co.ashwin.tend.core.EntryStatus
import co.ashwin.tend.core.Medicine
import co.ashwin.tend.core.Outcome
import co.ashwin.tend.core.Period
import co.ashwin.tend.core.ROUTINE_SCENE
import co.ashwin.tend.core.SCENE_NAME
import co.ashwin.tend.core.Schedule
import co.ashwin.tend.core.Tally
import co.ashwin.tend.core.WeekDay
import co.ashwin.tend.core.addDays
import co.ashwin.tend.core.dayDiff
import co.ashwin.tend.core.dayKey
import co.ashwin.tend.core.dueDate
import co.ashwin.tend.core.entries
import co.ashwin.tend.core.erase
import co.ashwin.tend.core.fmtDay
import co.ashwin.tend.core.fmtDrift
import co.ashwin.tend.core.fmtTime
import co.ashwin.tend.core.historyCsv
import co.ashwin.tend.core.lastPeriod
import co.ashwin.tend.core.medById
import co.ashwin.tend.core.medicineDose
import co.ashwin.tend.core.monthPeriod
import co.ashwin.tend.core.plural
import co.ashwin.tend.core.progress
import co.ashwin.tend.core.record
import co.ashwin.tend.core.relDay
import co.ashwin.tend.core.sceneAt
import co.ashwin.tend.core.slotsOn
import co.ashwin.tend.core.tally
import co.ashwin.tend.core.toMin
import co.ashwin.tend.core.weekday
import co.ashwin.tend.data.Repo
import co.ashwin.tend.feel.Feels
import co.ashwin.tend.feel.Haptic
import co.ashwin.tend.ui.Btn
import co.ashwin.tend.ui.CardBox
import co.ashwin.tend.ui.H2
import co.ashwin.tend.ui.Ic
import co.ashwin.tend.ui.Icon
import co.ashwin.tend.ui.IconBtn
import co.ashwin.tend.ui.Kind
import co.ashwin.tend.ui.Line
import co.ashwin.tend.ui.LocalLayout
import co.ashwin.tend.ui.LocalPalette
import co.ashwin.tend.ui.LocalReducedMotion
import co.ashwin.tend.ui.MonthGrid
import co.ashwin.tend.ui.MonthNav
import co.ashwin.tend.ui.Mood
import co.ashwin.tend.ui.Name
import co.ashwin.tend.ui.NameLine
import co.ashwin.tend.ui.Nav
import co.ashwin.tend.ui.Note
import co.ashwin.tend.ui.Opt
import co.ashwin.tend.ui.PillChip
import co.ashwin.tend.ui.Pip
import co.ashwin.tend.ui.Route
import co.ashwin.tend.ui.SceneIcon
import co.ashwin.tend.ui.Segmented
import co.ashwin.tend.ui.Sheet
import co.ashwin.tend.ui.SheetAction
import co.ashwin.tend.ui.SheetRow
import co.ashwin.tend.ui.TimeSheet
import co.ashwin.tend.ui.Txt
import co.ashwin.tend.ui.body
import co.ashwin.tend.ui.display
import co.ashwin.tend.ui.rememberNow
import co.ashwin.tend.ui.rememberStored
import co.ashwin.tend.ui.softShadow
import co.ashwin.tend.ui.tap
import java.io.File

@Composable
fun Ring(done: Int, total: Int, today: Boolean, future: Boolean, size: Dp, stroke: Dp = 4.5.dp) {
    val p = LocalPalette.current
    val f = if (total == 0) 0f else done.toFloat() / total
    val anim by animateFloatAsState(f, if (LocalReducedMotion.current) tween(0) else tween(600, easing = co.ashwin.tend.ui.EaseOut), label = "ring")
    Canvas(Modifier.widthIn(max = size).fillMaxWidth().aspectRatio(1f)) {
        val sw = stroke.toPx() * this.size.width / size.toPx()
        val inset = sw / 2
        val box = Size(this.size.width - sw, this.size.height - sw)
        drawArc(
            if (today) p.ink.copy(alpha = if (f < 1) 0.35f else 1f) else p.line,
            0f, 360f, false, Offset(inset, inset), box,
            style = Stroke(sw, pathEffect = if (future) PathEffect.dashPathEffect(floatArrayOf(2.dp.toPx(), 4.dp.toPx())) else null),
        )
        if (anim > 0f) drawArc(p.pip, -90f, 360f * anim, false, Offset(inset, inset), box, style = Stroke(sw, cap = StrokeCap.Round))
    }
}

@Composable
private fun DayButton(d: WeekDay, selected: Boolean, size: Dp, short: Boolean, onClick: () -> Unit) {
    val p = LocalPalette.current
    val name = fmtDay(d.day, "EEEE, d MMMM")
    Column(
        Modifier
            .heightIn(min = 44.dp)
            .alpha(if (d.future) 0.6f else 1f)
            .tap(enabled = !d.future, onClick = onClick)
            .semantics(mergeDescendants = true) {
                contentDescription = when {
                    d.future -> "$name, ahead"
                    d.total == 0 -> "$name, nothing scheduled"
                    else -> "$name, ${d.done} of ${d.total} logged"
                }
                this.selected = selected
            }
            .background(if (selected) p.pipWash else androidx.compose.ui.graphics.Color.Transparent, RoundedCornerShape(16.dp))
            .padding(horizontal = 2.dp, vertical = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Line(fmtDay(d.day, if (short) "EEEEE" else "EEE"), body(13, if (d.today) 700 else 600, 1.2f, if (d.today) p.ink else p.soft))
        Ring(d.done, d.total, d.today, d.future, size)
        if (!short) Line(fmtDay(d.day, "d"), body(13, 400, 1.2f, p.soft))
    }
}

/** The calendar week's rings, for the tablet panel. */
@Composable
fun WeekRings(size: Dp) {
    val s = rememberStored()
    val now = rememberNow()
    val today = dayKey(now)
    val monday = addDays(today, -((weekday(today) + 6) % 7))
    val days = remember(s, now) {
        (0 until 7).map { i ->
            val day = addDays(monday, i)
            val future = day > today
            val slots = if (future) emptyList() else slotsOn(s.meds, s.settings.routines, s.logs, day, if (day == today) now else dueDate("${day}T23:59"))
            val pr = progress(slots, s.logs, now)
            WeekDay(day, future, day == today, pr.total, pr.done)
        }
    }
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        days.forEach { d -> Box(Modifier.weight(1f), contentAlignment = Alignment.Center) { DayButton(d, false, size, short = true) { Nav.push(Route.Day(d.day)) } } }
    }
}

enum class Span(val label: String) { Week("Week"), Month("Month"), Quarter("3 months"), Dates("Dates") }

object HistoryFilter {
    var span by mutableStateOf(Span.Week)
    var back by mutableIntStateOf(0)
    var med by mutableStateOf<String?>(null)
    var status by mutableStateOf<EntryStatus?>(null)
    var from by mutableStateOf<String?>(null)
    var to by mutableStateOf<String?>(null)

    fun period(today: String) = when (span) {
        Span.Week -> lastPeriod(7, back, today)
        Span.Month -> monthPeriod(back, today)
        Span.Quarter -> lastPeriod(91, back, today)
        Span.Dates -> Period(from ?: addDays(today, -13), to ?: today)
    }

    fun only(id: String) {
        med = id
        status = null
        span = Span.Month
        back = 0
    }
}

private data class View(val span: Span, val period: Period, val days: Map<String, List<Entry>>)

enum class HistoryPart { All, Summary, Days }

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun HistoryScreen(top: Dp, selected: String? = null, part: HistoryPart = HistoryPart.All) {
    val p = LocalPalette.current
    val s = rememberStored()
    val now = rememberNow()
    val l = LocalLayout.current
    val f = HistoryFilter
    val today = dayKey(now)
    val period = f.period(today)
    var picking by remember { mutableStateOf(false) }
    var sharing by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<Entry?>(null) }
    val context = LocalContext.current
    LaunchedEffect(s.meds) { if (f.med != null && s.meds.none { it.id == f.med }) f.med = null }

    val all = remember(s, now, period) { entries(s.meds, s.settings.routines, s.logs, period, now) }
    val mine = remember(all, f.med) { if (f.med == null) all else all.filter { it.medId == f.med } }
    val counts = remember(mine) { tally(mine) }
    val log = remember(mine, f.status) {
        mine.filter { if (f.status == null) it.status != EntryStatus.Ahead else it.status == f.status }.groupBy { it.day }.toList()
    }
    val byDay = remember(mine) { mine.filter { !it.prn }.groupBy { it.day } }
    val open: (String) -> Unit = { d -> if (selected != null) Nav.replace(Route.Day(d)) else Nav.push(Route.Day(d)) }
    val side = if (l.narrow) 12.dp else if (l.phone || part != HistoryPart.All) 16.dp else 32.dp
    val summary = part != HistoryPart.Days
    val days = part != HistoryPart.Summary

    @Composable
    fun Wide(modifier: Modifier = Modifier, content: @Composable () -> Unit) = Box(modifier.fillMaxWidth(), contentAlignment = Alignment.TopCenter) {
        Box(Modifier.widthIn(max = 800.dp).fillMaxWidth()) { content() }
    }

    LazyColumn(
        Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = if (summary) side else 0.dp, end = if (part == HistoryPart.Days) 24.dp else side, top = top + if (summary) 8.dp else 24.dp, bottom = LocalBottom.current),
    ) {
        if (summary) item("title") {
            Wide(Modifier.padding(bottom = 16.dp)) {
                TitleRow("History") {
                    Row(Modifier.softShadow(CircleShape).background(p.card, CircleShape).edge(CircleShape).padding(horizontal = 4.dp)) {
                        IconBtn(Ic.Filter, "Medicine: ${f.med?.let { medById(s.meds, it) }?.name ?: "all"}", tone = null, tint = p.pipInk) { picking = true }
                        IconBtn(Ic.Share, "Share this period", tone = null, tint = p.pipInk) { sharing = true }
                    }
                }
            }
        }
        if (summary) item("period") {
            Wide(Modifier.padding(bottom = 12.dp)) {
                CardBox {
                    Segmented("Time period", f.span, Span.entries.map { Opt(it, it.label) }, { f.span = it; f.back = 0 }, small = true)
                    val reduced = LocalReducedMotion.current
                    val size = SizeTransform(clip = false) { _, _ -> if (reduced) snap() else spring(1f, 380f) }
                    AnimatedContent(
                        View(f.span, period, byDay), contentKey = { it.span == Span.Dates }, label = "range",
                        transitionSpec = { fadeIn(tween(220, 80)) togetherWith fadeOut(tween(120)) using size },
                    ) { v ->
                        if (v.span == Span.Dates) Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Box(Modifier.weight(1f)) { DateField("From", v.period.from, max = v.period.to, pattern = "d MMM yyyy") { f.from = it } }
                            Box(Modifier.weight(1f)) { DateField("To", v.period.to, min = v.period.from, max = today, pattern = "d MMM yyyy") { f.to = it } }
                        } else MonthNav(
                            when {
                                v.span == Span.Month -> fmtDay(v.period.from, "MMMM yyyy")
                                v.period.to >= today -> if (v.span == Span.Week) "Last 7 days" else "Last 3 months"
                                else -> "${fmtDay(v.period.from, "d MMM")} to ${fmtDay(v.period.to, "d MMM")}"
                            },
                            canNext = f.back > 0,
                            onPrev = { f.back += 1 },
                            onNext = { f.back -= 1 },
                            unit = if (v.span == Span.Week) "week" else if (v.span == Span.Month) "month" else "three months",
                        )
                    }
                    AnimatedContent(
                        View(f.span, period, byDay), contentKey = { it.span to if (it.span == Span.Dates) null else it.period.from }, label = "period",
                        transitionSpec = { fadeIn(tween(220, 80)) togetherWith fadeOut(tween(120)) using size },
                    ) { v ->
                        fun day(d: String): WeekDay {
                            val list = v.days[d].orEmpty()
                            return WeekDay(d, d > today, d == today, list.size, list.count { it.status == EntryStatus.Taken || it.status == EntryStatus.Skipped })
                        }
                        when (v.span) {
                            Span.Week -> Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(if (l.narrow) 2.dp else 6.dp)) {
                                (0 until 7).forEach { i ->
                                    val d = day(addDays(v.period.from, i))
                                    Box(Modifier.weight(1f), contentAlignment = Alignment.Center) { DayButton(d, d.day == selected, if (l.narrow) 34.dp else 44.dp, short = false) { open(d.day) } }
                                }
                            }
                            Span.Month -> MonthGrid(v.period.from) { key -> MonthDay(day(key), key == selected) { open(key) } }
                            else -> Bars(v.period, v.days)
                        }
                    }
                }
            }
        }
        if (summary) item("tally") {
            Wide(Modifier.padding(bottom = 12.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Count(EntryStatus.Taken, counts.taken, Modifier.weight(1f))
                    Count(EntryStatus.Skipped, counts.skipped, Modifier.weight(1f))
                    Count(EntryStatus.Missed, counts.missed, Modifier.weight(1f))
                }
            }
        }
        if (days && (f.med != null || f.status != null)) item("filter") {
            Wide(Modifier.padding(bottom = 8.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    f.med?.let { medById(s.meds, it) }?.let { m -> Btn(m.name, Modifier.weight(1f, fill = false), Kind.Ghost, small = true, trailing = Ic.Close, label = "Show every medicine, not only ${m.name}") { f.med = null } }
                    f.status?.let { st -> Btn(st.label, kind = Kind.Ghost, small = true, trailing = Ic.Close, label = "Show every entry, not only ${st.label.lowercase()}") { f.status = null } }
                }
            }
        }
        if (days && log.isEmpty()) item("empty") {
            Column(Modifier.fillMaxWidth().padding(vertical = 32.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Pip(Mood.Idle, size = 80.dp, poke = true)
                Txt(
                    if (f.status == EntryStatus.Missed) "Nothing left unlogged here." else "Nothing logged in this period.",
                    body(16, 400, 1.4f, p.soft).copy(textAlign = TextAlign.Center),
                )
            }
        }
        if (days) log.forEach { (d, list) ->
            stickyHeader("h$d") {
                Wide(Modifier.animateItem(placementSpec = null).background(p.milk)) {
                    Row(Modifier.fillMaxWidth().tap(sink = 0.99f, label = "Open this day") { open(d) }.heightIn(min = 40.dp).padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                        val r = relDay(d, today).replaceFirstChar { it.uppercase() }
                        Line(if (dayDiff(d, today) in 0..1) r else fmtDay(d, "EEEE, d MMMM"), display(15, 700, 1.25f, p.soft), Modifier.weight(1f).semantics { heading() })
                        Icon(Ic.Next, p.soft, size = 16.dp)
                    }
                }
            }
            item("d$d") {
                Wide(Modifier.animateItem(placementSpec = null).padding(bottom = 12.dp)) {
                    CardBox(padding = 6.dp) {
                        Ruled(gap = 1.dp, inset = 64.dp) { list.forEach { e -> EntryRow(e, medById(s.meds, e.medId)) { editing = e } } }
                    }
                }
            }
        }
        if (summary && f.med == null && s.meds.any { !it.isArchived && it.schedule !is Schedule.Prn }) item("meds") {
            Wide(Modifier.padding(top = 8.dp)) { PerMedicine(all) }
        }
    }

    EntrySheet(editing) { editing = null }
    GlassMenu(
        open = picking,
        onClose = { picking = false },
        title = "Show history for",
        actions = listOf(SheetAction("All medicines", if (f.med == null) Ic.Check else Ic.Meds) { f.med = null }) +
            s.meds.map { m -> SheetAction(m.name, if (f.med == m.id) Ic.Check else Ic.Meds) { f.med = m.id } },
    )
    GlassMenu(
        open = sharing,
        onClose = { sharing = false },
        title = "Share ${fmtDay(period.from, "d MMM")} to ${fmtDay(minOf(period.to, today), "d MMM")}",
        actions = listOf(
            SheetAction("As a spreadsheet", Ic.List) { shareCsv(context, historyCsv(s.meds, mine), period) },
            SheetAction("As text", Ic.Text) { shareText(context, summaryText(mine, counts, period, today), "My medicine history") },
        ),
    )
}

private fun summaryText(list: List<Entry>, t: Tally, period: Period, today: String): String {
    val head = "Medicine history, ${fmtDay(period.from, "d MMM yyyy")} to ${fmtDay(minOf(period.to, today), "d MMM yyyy")}"
    val body = list.filter { it.status != EntryStatus.Ahead }.groupBy { it.name }.toSortedMap().map { (name, es) ->
        if (es.all { it.prn }) "$name: taken ${plural(es.size, "time")} when needed"
        else tally(es).let { "$name: ${it.taken} of ${it.total} taken, ${it.skipped} skipped, ${it.missed} not logged" }
    }
    return (listOf(head, "${t.taken} taken, ${t.skipped} skipped, ${t.missed} not logged", "") + body).joinToString("\n")
}

private fun shareCsv(context: Context, text: String, period: Period) {
    val dir = File(context.cacheDir, "shared").apply { mkdirs() }
    val file = File(dir, "tend-${period.from}-to-${period.to}.csv")
    file.writeText(text)
    val uri = FileProvider.getUriForFile(context, "${context.packageName}.files", file)
    val send = Intent(Intent.ACTION_SEND).setType("text/csv").putExtra(Intent.EXTRA_STREAM, uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    context.startActivity(Intent.createChooser(send, "Share history").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
}

@Composable
private fun MonthDay(d: WeekDay, on: Boolean, onClick: () -> Unit) {
    val p = LocalPalette.current
    Box(
        Modifier.size(44.dp).alpha(if (d.future) 0.35f else 1f).tap(enabled = !d.future, onClick = onClick)
            .semantics(mergeDescendants = true) {
                contentDescription = "${fmtDay(d.day, "EEEE, d MMMM")}, " + if (d.total == 0) "nothing scheduled" else "${d.done} of ${d.total} logged"
                selected = on
            }
            .background(if (on) p.pipWash else androidx.compose.ui.graphics.Color.Transparent, RoundedCornerShape(14.dp)),
        contentAlignment = Alignment.Center,
    ) {
        if (d.total > 0 && !d.future) Ring(d.done, d.total, d.today, false, 36.dp, 3.dp)
        Line(fmtDay(d.day, "d"), body(13, if (d.today) 700 else 500, 1.2f, if (d.total == 0) p.soft else p.ink))
    }
}

@Composable
private fun Bars(period: Period, byDay: Map<String, List<Entry>>) {
    val p = LocalPalette.current
    val step = if (period.days <= 31) 1 else 7
    val bars = (0 until period.days step step).map { i ->
        val span = (i until minOf(period.days, i + step)).flatMap { byDay[addDays(period.from, it)].orEmpty() }
        addDays(period.from, i) to tally(span)
    }
    Column(
        Modifier.semantics(mergeDescendants = true) {
            contentDescription = bars.filter { it.second.total > 0 }.joinToString(". ") { (d, t) -> "${if (step == 7) "Week from " else ""}${fmtDay(d, "d MMMM")}, ${t.percent}% taken" }
        },
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Row(Modifier.fillMaxWidth().height(88.dp), horizontalArrangement = Arrangement.spacedBy(if (bars.size > 20) 2.dp else 5.dp), verticalAlignment = Alignment.Bottom) {
            bars.forEach { (_, t) ->
                val f by animateFloatAsState((t.percent ?: 0) / 100f, if (LocalReducedMotion.current) tween(0) else tween(500, easing = co.ashwin.tend.ui.EaseOut), label = "bar")
                Box(Modifier.weight(1f).fillMaxHeight().background(if (t.total > 0) p.pipWash else p.line, RoundedCornerShape(5.dp)), contentAlignment = Alignment.BottomCenter) {
                    Box(Modifier.fillMaxWidth().fillMaxHeight(f).background(p.pip, RoundedCornerShape(5.dp)))
                }
            }
        }
        Row {
            Line(fmtDay(period.from, "d MMM"), body(12, 600, 1.2f, p.soft), Modifier.weight(1f))
            Line(if (step == 7) "share taken, by week" else "share taken, by day", body(12, 400, 1.2f, p.soft))
            Line(fmtDay(period.to, "d MMM"), body(12, 600, 1.2f, p.soft).copy(textAlign = TextAlign.End), Modifier.weight(1f))
        }
    }
}

@Composable
private fun Count(status: EntryStatus, n: Int, modifier: Modifier) {
    val p = LocalPalette.current
    val on = HistoryFilter.status == status
    Column(
        modifier
            .tap(role = Role.Checkbox) {
                Feels.haptic(Haptic.Tick)
                HistoryFilter.status = if (on) null else status
            }
            .semantics(mergeDescendants = true) { selected = on }
            .softShadow(RoundedCornerShape(22.dp))
            .background(if (on) p.pipWash else p.card, RoundedCornerShape(22.dp))
            .then(if (on) Modifier.border(2.dp, p.pip, RoundedCornerShape(22.dp)) else Modifier)
            .padding(horizontal = if (LocalLayout.current.narrow) 10.dp else 14.dp, vertical = 12.dp),
    ) {
        Line("$n", display(26, 800, 1.1f, p.ink))
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
            StatusDot(status)
            Line(status.label, body(13, 600, 1.3f, p.soft))
        }
    }
}

@Composable
private fun StatusDot(status: EntryStatus) {
    val p = LocalPalette.current
    Box(
        Modifier.size(8.dp).then(
            when (status) {
                EntryStatus.Taken -> Modifier.background(p.pip, CircleShape)
                EntryStatus.Skipped -> Modifier.background(p.lineStrong, CircleShape)
                else -> Modifier.border(1.5.dp, p.noon, CircleShape)
            },
        ),
    )
}

@Composable
private fun EntryRow(e: Entry, med: Medicine?, onClick: () -> Unit) {
    val p = LocalPalette.current
    var hold by remember { mutableStateOf(false) }
    val drift = if (e.prn || e.status != EntryStatus.Taken) null else e.at?.let { fmtDrift(e.due, it) }
    val logged = e.status == EntryStatus.Taken || e.status == EntryStatus.Skipped
    val taken = { act(record(Repo.now.data, e, DoseStatus.Taken)) }
    val skipped = { act(record(Repo.now.data, e, DoseStatus.Skipped)) }
    val clear = { act(erase(Repo.now.data, e)) }
    GlassMenu(
        hold, { hold = false }, e.name,
        listOfNotNull(
            if (!e.prn && e.status != EntryStatus.Taken) SheetAction("Taken on time", Ic.Check) { taken() } else null,
            SheetAction("Change the time", Ic.Logtime) { onClick() },
            if (!e.prn && e.status != EntryStatus.Skipped) SheetAction("Skipped", Ic.Skip) { skipped() } else null,
            if (logged) SheetAction(if (e.prn) "Remove" else "Clear", Ic.Trash, danger = true) { clear() } else null,
        ),
    )
    SwipeRow(
        listOfNotNull(
            if (!e.prn && e.status != EntryStatus.Skipped) SwipeAct("Skipped", Ic.Skip, p.soft) { skipped() } else null,
            if (logged) SwipeAct(if (e.prn) "Remove" else "Clear", Ic.Trash, p.danger) { clear() } else SwipeAct("Taken on time", Ic.Check, p.pipDeep) { taken() },
        ),
        clip = true,
    ) { Row(
        Modifier.fillMaxWidth().heightIn(min = 56.dp).background(p.card).tap(sink = 0.98f, label = "Change this entry", onLongClick = { hold = true }, onClick = onClick).padding(horizontal = 10.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        med?.let { PillChip(it.look, it.form) }
        Column(Modifier.weight(1f)) {
            NameLine(e.name, med?.let { medicineDose(it, e.amount) } ?: "", body(16, 600, 1.25f, p.ink))
            Note(if (e.prn) "when needed" else listOfNotNull("due ${fmtTime(e.due)}", drift).joinToString(" · "), body(13, 400, 1.35f, p.soft))
        }
        Column(horizontalAlignment = Alignment.End) {
            Line(e.status.label, body(14, 600, 1.3f, if (e.status == EntryStatus.Taken) p.pipInk else p.soft))
            if (e.status == EntryStatus.Taken && e.at != null) Line(fmtTime(e.at), body(13, 400, 1.3f, p.soft))
        }
        StatusDot(e.status)
    } }
}

@Composable
private fun EntrySheet(entry: Entry?, onDone: () -> Unit) {
    val p = LocalPalette.current
    val s = rememberStored()
    var held by remember { mutableStateOf(entry) }
    if (entry != null) held = entry
    val e = held ?: return
    val med = medById(s.meds, e.medId)
    var late by remember { mutableStateOf(false) }
    val logged = e.status == EntryStatus.Taken || e.status == EntryStatus.Skipped
    fun done(o: Outcome) { act(o); onDone() }
    Sheet(
        open = entry != null,
        onClose = onDone,
        label = "${e.name}, ${fmtDay(e.day, "d MMMM")}",
        header = {
            Row(Modifier.padding(top = 4.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                med?.let { PillChip(it.look, it.form, size = 52.dp, pill = 32.dp) }
                Column(Modifier.weight(1f)) {
                    Note("${fmtDay(e.day, "EEEE, d MMMM")}${if (e.prn) "" else " · due ${fmtTime(e.due)}"}", display(14, 700, 1.25f, p.pipInk))
                    Name(e.name, display(24, 800, 1.1f, p.ink), Modifier.semantics { heading() })
                    Note(
                        listOfNotNull(med?.let { medicineDose(it, e.amount) }, if (e.status == EntryStatus.Taken && e.at != null) "taken at ${fmtTime(e.at)}" else e.status.label.lowercase()).joinToString(" · "),
                        body(15, 400, 1.35f, p.soft),
                    )
                }
            }
        },
        footer = { Btn("Done", Modifier.fillMaxWidth(), Kind.Soft) { onDone() } },
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            if (!e.prn && e.status != EntryStatus.Taken) SheetRow("Taken on time", Ic.Check) { done(record(Repo.now.data, e, DoseStatus.Taken)) }
            SheetRow(if (e.status == EntryStatus.Taken) "Change the time" else "Log another time", Ic.Logtime) { late = true }
            if (!e.prn && e.status != EntryStatus.Skipped) SheetRow("Skipped", Ic.Skip) { done(record(Repo.now.data, e, DoseStatus.Skipped)) }
            if (logged) SheetRow(if (e.prn) "Remove this entry" else "Clear this entry", Ic.Trash, danger = true) { done(erase(Repo.now.data, e)) }
        }
    }
    TimeSheet(
        open = late,
        onClose = { late = false },
        title = "When did you take it?",
        defaultTime = (e.at ?: e.due).drop(11).take(5),
        day = e.day,
        dueKey = if (e.prn) null else e.due,
    ) { t -> done(record(Repo.now.data, e, DoseStatus.Taken, "${e.day}T$t")) }
}

@Composable
private fun PerMedicine(all: List<Entry>) {
    val p = LocalPalette.current
    val s = rememberStored()
    val rows = remember(all, s.meds) { s.meds.filter { !it.isArchived && it.schedule !is Schedule.Prn }.map { m -> m to tally(all.filter { it.medId == m.id }) } }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        H2("By medicine")
        CardBox {
            rows.forEach { (m, t) ->
                Row(
                    Modifier.fillMaxWidth().tap(sink = 0.98f, label = "Show only ${m.name}") { HistoryFilter.med = m.id },
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    PillChip(m.look, m.form)
                    Column(Modifier.weight(1f)) {
                        Name(m.name, body(16, 600, 1.3f, p.ink))
                        Box(Modifier.padding(top = 4.dp).fillMaxWidth().height(6.dp).background(p.line, CircleShape)) {
                            Box(Modifier.fillMaxWidth((t.percent ?: 0) / 100f).height(6.dp).background(p.pip, CircleShape))
                        }
                    }
                    Line(if (t.percent == null) "Nothing due" else "${t.taken} of ${t.total}", body(14, 400, 1.3f, p.soft).copy(textAlign = TextAlign.End), Modifier.width(88.dp))
                }
            }
        }
    }
}

@Composable
fun DayView(date: String?, top: Dp, page: Boolean) {
    val p = LocalPalette.current
    val s = rememberStored()
    val now = rememberNow()
    val today = dayKey(now)
    val day = date ?: today
    val list = remember(s, now, day) { entries(s.meds, s.settings.routines, s.logs, Period(day, day), now) }
    val groups = remember(list) { list.filter { !it.prn }.groupBy { it.due }.toList().sortedBy { it.first } }
    val prn = list.filter { it.prn }.sortedBy { it.due }
    var editing by remember { mutableStateOf<Entry?>(null) }
    val title = fmtDay(day, "EEEE, d MMMM")
    val l = LocalLayout.current
    val content: @Composable () -> Unit = {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            if (list.isEmpty()) {
                Column(Modifier.fillMaxWidth().padding(vertical = 32.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Pip(Mood.Idle, size = 80.dp)
                    Txt("Nothing was scheduled.", body(16, 400, 1.4f, p.soft))
                }
            }
            groups.forEach { (due, es) ->
                val scene = es.first().routine?.let { ROUTINE_SCENE.getValue(it) } ?: sceneAt(toMin(due.drop(11).take(5)))
                CardBox(padding = 8.dp) {
                    Row(Modifier.padding(start = 8.dp, end = 8.dp, top = 6.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        SceneIcon(scene, 22.dp)
                        Line(SCENE_NAME.getValue(scene), body(16, 700, 1.3f, p.ink), Modifier.weight(1f))
                        Line(fmtTime(due), body(14, 400, 1.3f, p.soft))
                    }
                    Ruled(gap = 1.dp, inset = 64.dp) { es.forEach { e -> EntryRow(e, medById(s.meds, e.medId)) { editing = e } } }
                }
            }
            if (prn.isNotEmpty()) CardBox(padding = 8.dp) {
                Line("When needed", body(16, 700, 1.3f, p.ink), Modifier.padding(start = 8.dp, top = 6.dp))
                Ruled(gap = 1.dp, inset = 64.dp) { prn.forEach { e -> EntryRow(e, medById(s.meds, e.medId)) { editing = e } } }
            }
            if (list.any { it.status == EntryStatus.Missed }) Txt("Tap a dose to say what happened.", body(14, 400, 1.4f, p.soft).copy(textAlign = TextAlign.Center), Modifier.fillMaxWidth())
        }
        EntrySheet(editing) { editing = null }
    }
    if (!page) {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Line(title, display(20, 800, 1.2f, p.ink), Modifier.weight(1f).padding(horizontal = 4.dp).semantics { heading() })
                IconBtn(Ic.Back, "Previous day") { Nav.replace(Route.Day(addDays(day, -1))) }
                if (day < today) IconBtn(Ic.Next, "Next day") { Nav.replace(Route.Day(addDays(day, 1))) }
                IconBtn(Ic.Close, "Show every day") { Nav.pop() }
            }
            content()
        }
        return
    }
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = if (l.narrow) 12.dp else 16.dp).padding(top = top + 8.dp, bottom = LocalBottom.current),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Column(Modifier.widthIn(max = 640.dp).fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                IconBtn(Ic.Back, "Back to history") { Nav.pop() }
                Line(title, display(24, 800, 1.15f, p.ink), Modifier.weight(1f).semantics { heading() })
            }
            content()
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                val prev = addDays(day, -1)
                val next = addDays(day, 1)
                Btn(fmtDay(prev, "EEEE"), Modifier.weight(1f), Kind.Ghost, icon = Ic.Back) { Nav.replace(Route.Day(prev)) }
                if (next <= today) Btn(if (next == today) "Today" else fmtDay(next, "EEEE"), Modifier.weight(1f), Kind.Ghost, trailing = Ic.Next) { Nav.replace(Route.Day(next)) }
            }
        }
    }
}
