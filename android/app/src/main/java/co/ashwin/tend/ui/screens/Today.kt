package co.ashwin.tend.ui.screens

import co.ashwin.tend.ui.Name
import co.ashwin.tend.ui.NameLine
import co.ashwin.tend.ui.Note
import co.ashwin.tend.core.greeting
import co.ashwin.tend.ui.arrive
import co.ashwin.tend.ui.hero
import co.ashwin.tend.ui.landing
import co.ashwin.tend.ui.SwipeAct
import co.ashwin.tend.ui.GlassMenu
import co.ashwin.tend.ui.TitleRow
import co.ashwin.tend.ui.LocalBottom
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.layout
import androidx.compose.ui.unit.offset
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import co.ashwin.tend.core.GroupState
import co.ashwin.tend.core.Medicine
import co.ashwin.tend.core.Outcome
import co.ashwin.tend.core.Scene
import co.ashwin.tend.core.Slot
import co.ashwin.tend.core.TodayModel
import co.ashwin.tend.core.activeZone
import co.ashwin.tend.core.clock
import co.ashwin.tend.core.courseDay
import co.ashwin.tend.core.deviceZone
import co.ashwin.tend.core.doseState
import co.ashwin.tend.core.doseText
import co.ashwin.tend.core.dueDate
import co.ashwin.tend.core.dueParts
import co.ashwin.tend.core.fmtDay
import co.ashwin.tend.core.fmtHere
import co.ashwin.tend.core.fmtNum
import co.ashwin.tend.core.fmtTime
import co.ashwin.tend.core.medById
import co.ashwin.tend.core.nowKey
import co.ashwin.tend.core.pending
import co.ashwin.tend.core.plural
import co.ashwin.tend.core.relDay
import co.ashwin.tend.core.relDayAfterTime
import co.ashwin.tend.core.shortSchedule
import co.ashwin.tend.core.skip
import co.ashwin.tend.core.snooze
import co.ashwin.tend.core.take
import co.ashwin.tend.core.takeOnTime
import co.ashwin.tend.core.fmtGap
import co.ashwin.tend.core.minutesLate
import co.ashwin.tend.core.PrnRow
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.snap
import androidx.compose.animation.expandVertically
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import co.ashwin.tend.core.takePrn
import co.ashwin.tend.core.today
import co.ashwin.tend.core.zoneName
import co.ashwin.tend.data.Repo
import co.ashwin.tend.feel.Feels
import co.ashwin.tend.ui.Btn
import co.ashwin.tend.ui.CardBox
import co.ashwin.tend.ui.Dark
import co.ashwin.tend.ui.H2
import co.ashwin.tend.ui.Ic
import co.ashwin.tend.ui.Icon
import co.ashwin.tend.ui.IconBtn
import co.ashwin.tend.ui.Kind
import co.ashwin.tend.ui.Line
import co.ashwin.tend.ui.LocalLayout
import co.ashwin.tend.ui.LocalPalette
import co.ashwin.tend.ui.LocalReducedMotion
import co.ashwin.tend.ui.MedRow
import co.ashwin.tend.ui.Mode
import co.ashwin.tend.ui.Mood
import co.ashwin.tend.ui.Nav
import co.ashwin.tend.ui.Over
import co.ashwin.tend.ui.Pip
import co.ashwin.tend.ui.Tick
import co.ashwin.tend.ui.PillChip
import co.ashwin.tend.ui.RefillButton
import co.ashwin.tend.ui.Route
import co.ashwin.tend.ui.SceneArt
import co.ashwin.tend.ui.SceneTile
import co.ashwin.tend.ui.SheetAction
import co.ashwin.tend.ui.SwipeRow
import co.ashwin.tend.ui.TimeSheet
import co.ashwin.tend.ui.Txt
import co.ashwin.tend.ui.body
import co.ashwin.tend.ui.display
import co.ashwin.tend.ui.rememberNow
import co.ashwin.tend.ui.rememberStored
import co.ashwin.tend.ui.softShadow
import co.ashwin.tend.ui.tap
import co.ashwin.tend.ui.toast
import co.ashwin.tend.widget.takeLabel
import java.time.ZoneId

/** Applies an action with its sound and haptic, and offers Undo. */
fun act(outcome: Outcome?) {
    outcome ?: return
    val undo = Repo.apply(outcome)
    Feels.feel(outcome.feel)
    toast(outcome.message, undo)
}

@Composable
fun rememberToday(): TodayModel {
    val s = rememberStored()
    val now = rememberNow()
    return remember(s, now) { today(s.meds, s.settings.routines, s.logs, now) }
}

@Composable
fun TodayScreen(top: androidx.compose.ui.unit.Dp) {
    val t = rememberToday()
    val l = LocalLayout.current
    // Briefly holds the card that was just taken, so its checks can land before it moves on.
    var hold by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(hold) { if (hold != null) { kotlinx.coroutines.delay(450); hold = null } }
    val focus = hold?.let { k -> t.slots.find { it.key == k } } ?: t.focus
    if (t.empty) return Empty(top)
    if (t.night && hold == null) return Night(t, top)

    val scroll = rememberScrollState()
    androidx.compose.runtime.DisposableEffect(Unit) { onDispose { co.ashwin.tend.ui.Chrome.takeVisible = true } }
    val onTake: (Slot, String?) -> Unit = { slot, at ->
        hold = slot.key
        val open = slot.doses.filter { doseState(Repo.now.logs, it, nowKey()).pending }
        act(if (at == slot.key) takeOnTime(Repo.now.data, open, slot.label) else take(Repo.now.data, open, slot.label, at ?: nowKey()))
    }

    if (l.mode == Mode.Land) {
        Row(Modifier.fillMaxSize().padding(start = 12.dp, end = 12.dp, top = top + 8.dp, bottom = 12.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Box(Modifier.weight(0.46f).fillMaxHeight().arrive()) {
                if (focus != null) DueCard(focus, t.meds, onTake, compact = true, modifier = Modifier.fillMaxSize())
                else AllDoneCard(t, Modifier.fillMaxSize())
            }
            Column(Modifier.weight(0.54f).fillMaxHeight().verticalScroll(scroll), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                focus?.let { f ->
                    Column(Modifier.arrive(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        f.doses.forEachIndexed { i, d ->
                            medById(t.meds, d.medId)?.let { med ->
                                MedRow(med, amount = d.amount, state = doseState(Repo.now.logs, d, nowKey()), index = i) { Nav.open(Over.Dose(f.key)) }
                            }
                        }
                    }
                }
                Lists(t, focus, hold != null)
            }
        }
        return
    }

    Box(Modifier.fillMaxSize()) {
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(scroll)
                .padding(horizontal = if (l.mode == Mode.Phone) if (l.narrow) 12.dp else 16.dp else 32.dp)
                .padding(top = top + if (l.phone) 8.dp else 24.dp, bottom = LocalBottom.current),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Column(Modifier.widthIn(max = if (l.panel) 960.dp else 800.dp).fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(20.dp)) {
                Header(t)
                TravelCard()
                AnimatedContent(
                    focus, Modifier.arrive(), contentKey = { it?.key }, label = "due",
                    transitionSpec = { fadeIn(tween(260, 60)) togetherWith fadeOut(tween(140)) using SizeTransform(clip = false) { _, _ -> spring(1f, 380f) } },
                ) { f ->
                    if (f != null) DueCard(
                        f, t.meds, onTake,
                        big = l.mode == Mode.Tab || l.mode == Mode.Lap,
                        onTakeVisible = { co.ashwin.tend.ui.Chrome.takeVisible = it },
                    ) else AllDoneCard(t)
                }
                Lists(t, focus, hold != null)
                if (l.mode == Mode.Tab || l.mode == Mode.Lap) YourMedicines(t)
            }
        }
    }
}

@Composable
private fun Header(t: TodayModel) {
    val p = LocalPalette.current
    val l = LocalLayout.current
    Column(Modifier.arrive()) {
        TitleRow(greeting(t.now.atZone(deviceZone()).hour, rememberStored().settings.name), fmtDay(t.today, "EEEE, d MMMM")) {
            if (l.phone) IconBtn(Ic.Plus, "Add medicine", tint = p.pipInk) { Nav.open(Over.Editor(null)) }
        }
        Box(Modifier.padding(horizontal = 4.dp)) { TravelChip() }
    }
}

@Composable
private fun TravelChip() {
    val s = rememberStored()
    val now = rememberNow()
    val t = s.settings.travel
    val here = deviceZone()
    if (!t.keepHome || t.home == here.id) return
    val p = LocalPalette.current
    Row(Modifier.padding(top = 4.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Ic.Globe, p.pipInk, size = 16.dp)
        Line("${zoneName(t.home)} time · ${co.ashwin.tend.core.clockText(now.atZone(here).toLocalTime())} here", body(14, 600, 1.3f, p.pipInk))
    }
}

/** Shown once after the phone arrives in a new zone, until a choice is made. */
@Composable
fun TravelCard() {
    val s = rememberStored()
    val t = s.settings.travel
    val here = deviceZone().id
    if (t.home == here || t.keepHome || t.seen == here) return
    val p = LocalPalette.current
    val home = zoneName(t.home)
    val h = zoneName(here)
    val breakfast = s.settings.routines.find { it.id == co.ashwin.tend.core.RoutineId.Breakfast }?.weekday ?: "08:00"
    val gap = co.ashwin.tend.core.zoneGap(ZoneId.of(t.home), deviceZone())
    CardBox(Modifier.arrive()) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Box(Modifier.size(44.dp).background(p.duskWash, RoundedCornerShape(14.dp)), contentAlignment = Alignment.Center) { Icon(Ic.Globe, p.ink, size = 22.dp) }
            Column(Modifier.weight(1f)) {
                Line("You're on $h time", body(17, 700, 1.3f, p.ink), Modifier.semantics { heading() })
                Txt(
                    "$home is ${co.ashwin.tend.core.gapText(gap)} $h. Doses now follow the clock here, so breakfast is ${fmtTime(breakfast)} local. If a medicine needs a steady gap, like insulin or the pill, keep $home time.",
                    body(15, 400, 1.4f, p.soft),
                )
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Btn("Use local time", Modifier.weight(1f), Kind.Soft, small = true, label = "Follow $h time") {
                Repo.settings { it.copy(travel = it.travel.copy(seen = here)) }
            }
            Btn("Keep home time", Modifier.weight(1f), small = true, label = "Keep $home time") {
                Repo.settings { it.copy(travel = it.travel.copy(mode = "home", seen = here)) }
            }
        }
    }
}

private fun hereSuffix(key: String): String {
    val keeping = activeZone() != deviceZone()
    return if (keeping) ", ${fmtHere(key)} here" else ""
}

@Composable
private fun DueCard(
    slot: Slot,
    meds: List<Medicine>,
    onTake: (Slot, String?) -> Unit,
    modifier: Modifier = Modifier,
    compact: Boolean = false,
    big: Boolean = false,
    onTakeVisible: (Boolean) -> Unit = {},
) {
    val s = rememberStored()
    val now = rememberNow()
    val nk = nowKey(now)
    var more by remember { mutableStateOf(false) }
    var late by remember { mutableStateOf(false) }
    val open = slot.doses.filter { doseState(s.logs, it, nk).pending }
    val due = slot.state == GroupState.Due
    val behind = if (due) minutesLate(slot.key, now) else 0
    val overdue = behind > 30
    val n = slot.doses.size
    val first = medById(meds, slot.doses.first().medId)
    val taken = open.isEmpty()
    var wasLate by remember { mutableStateOf(false) }
    if (behind >= 15 && !wasLate) wasLate = true
    val title = if (due || taken || slot.state == GroupState.Snoozed) {
        if (n == 1) "Time for ${first?.name ?: "your medicine"}" else "Time for ${plural(n, "medicine")}"
    } else if (n == 1) first?.name ?: "1 medicine" else plural(n, "medicine")
    val meta = if (slot.state == GroupState.Snoozed && slot.until != null) "${slot.label} · snoozed to ${fmtTime(slot.until)}"
    else fmtGap(slot.key, now)?.takeIf { !LocalLayout.current.narrow && hereSuffix(slot.key).isEmpty() }?.let { "${slot.label} · ${fmtTime(slot.key)} · $it" }
        ?: "${slot.label} · ${if (due) "due" else "at"} ${fmtTime(slot.key)}${hereSuffix(slot.key)}"
    val allTaken = taken
    val mood = when {
        allTaken -> Mood.Taken
        overdue -> Mood.Nudge
        due -> Mood.Due
        else -> Mood.Idle
    }
    val night = slot.scene == Scene.Night
    val palette = if (night) Dark else LocalPalette.current
    val windowH = with(LocalDensity.current) { androidx.compose.ui.platform.LocalWindowInfo.current.containerSize.height.toFloat() }

    val fold = with(LocalDensity.current) { 110.dp.toPx() }

    CompositionLocalProvider(LocalPalette provides palette) {
        val p = palette
        Box(modifier.fillMaxWidth().clip(RoundedCornerShape(30.dp)).heightIn(min = if (compact) 0.dp else if (big) 300.dp else 240.dp)) {
            SceneArt(slot.scene, Modifier.matchParentSize().hero(slot.scene), palette = p)
            Column(Modifier.padding(if (big) 24.dp else 16.dp).then(if (compact) Modifier.fillMaxHeight() else Modifier), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                Row(verticalAlignment = Alignment.Top) {
                    Column(Modifier.weight(1f).padding(top = 4.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Note(meta, display(14, 700, 1.25f, p.ink.copy(alpha = 0.8f)))
                        Name(title, display(if (big) 30 else 24, 800, 1.08f, p.ink), Modifier.semantics { heading() })
                    }
                    Pip(mood, Modifier.landing(p), size = if (big) 128.dp else if (compact) 80.dp else 88.dp, poke = true, palette = p)
                }
                if (compact) Spacer(Modifier.weight(1f))
                if (!compact) {
                    val rows: @Composable (Int, co.ashwin.tend.core.Dose) -> Unit = { i, d ->
                        medById(meds, d.medId)?.let { med ->
                            val c = courseDay(med, slot.day)
                            val st = doseState(s.logs, d, nk)
                            var hold by remember { mutableStateOf(false) }
                            val drop = { act(skip(Repo.now.data, listOf(d), slot.label)) }
                            GlassMenu(
                                hold, { hold = false }, med.name,
                                listOf(
                                    SheetAction("Taken", Ic.Check) { act(take(Repo.now.data, listOf(d), med.name, nowKey())) },
                                    SheetAction("See details", Ic.Meds) { Nav.push(Route.Medicine(med.id)) },
                                    SheetAction("Skip", Ic.Skip, danger = true) { drop() },
                                ),
                            )
                            SwipeRow(if (st.pending) listOf(SwipeAct("Skip ${med.name}", Ic.Skip, p.danger, drop)) else emptyList()) {
                                MedRow(
                                    med, amount = d.amount, state = st, index = i,
                                    extra = c?.total?.let { "day ${c.n} of $it" },
                                    onLongClick = if (st.pending) ({ hold = true }) else null,
                                ) { Nav.open(Over.Dose(slot.key)) }
                            }
                        }
                    }
                    if (big) {
                        @OptIn(ExperimentalLayoutApi::class)
                        FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp), maxItemsInEachRow = 2) {
                            slot.doses.forEachIndexed { i, d -> Box(Modifier.weight(1f)) { rows(i, d) } }
                        }
                    } else Column(verticalArrangement = Arrangement.spacedBy(6.dp)) { slot.doses.forEachIndexed { i, d -> rows(i, d) } }
                }
                @OptIn(ExperimentalLayoutApi::class)
                FlowRow(
                    Modifier.onGloballyPositioned { c ->
                        val b = c.boundsInWindow()
                        onTakeVisible(b.bottom > 0 && b.top < windowH - fold)
                    },
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    val takeText = when {
                        allTaken -> "Taken"
                        due || slot.state == GroupState.Snoozed -> takeLabel(open.size)
                        else -> "Take early"
                    }
                    Btn(
                        takeText,
                        if (big) Modifier.widthIn(min = 240.dp) else Modifier.weight(1f).widthIn(min = 140.dp),
                        Kind.Primary,
                        icon = Ic.Check,
                        label = if (!allTaken) "$takeText. Long-press for taken at another time" else null,
                        onLongClick = { if (!allTaken) late = true },
                    ) { if (!allTaken) onTake(slot, null) }
                    if (big) {
                        Btn("Snooze", kind = Kind.Ghost, icon = Ic.Snooze, enabled = !allTaken) { act(snooze(Repo.now.data, slot.group, 10)) }
                        Btn("Skip", kind = Kind.Ghost, icon = Ic.Skip, enabled = !allTaken) { act(skip(Repo.now.data, open, slot.label)) }
                    }
                    IconBtn(Ic.More, "More options", size = 52.dp, tone = if (night) androidx.compose.ui.graphics.Color(0x29FFFFFF) else p.card) { more = true }
                }
                if (behind >= 15 || wasLate && allTaken) Btn(
                    "Took ${if (slot.doses.size == 1) "it" else "them"} at ${fmtTime(slot.key)}",
                    if (big) Modifier.widthIn(min = 240.dp) else Modifier.fillMaxWidth(),
                    Kind.Ghost, enabled = !allTaken, icon = Ic.Logtime,
                ) { onTake(slot, slot.key) }
            }
        }
    }
    GlassMenu(
        open = more,
        onClose = { more = false },
        title = "${slot.label} · ${fmtTime(slot.key)}",
        actions = listOf(
            SheetAction("Snooze 10 min", Ic.Snooze) { act(snooze(Repo.now.data, slot.group, 10)) },
            SheetAction("Snooze 30 min", Ic.Snooze) { act(snooze(Repo.now.data, slot.group, 30)) },
            SheetAction("Log another time", Ic.Logtime) { late = true },
            SheetAction("Choose medicines", Ic.List) { Nav.open(Over.Dose(slot.key)) },
            SheetAction(if (open.size > 1) "Skip all" else "Skip", Ic.Skip, danger = true) { act(skip(Repo.now.data, open, slot.label)) },
        ),
    )
    TimeSheet(
        open = late,
        onClose = { late = false },
        title = "When did you take ${if (n == 1) "it" else "them"}?",
        defaultTime = dueParts(slot.key).time,
        day = slot.day,
        dueKey = slot.key,
    ) { time -> onTake(slot, "${slot.day}T$time") }
}

@Composable
private fun AllDoneCard(t: TodayModel, modifier: Modifier = Modifier) {
    val p = LocalPalette.current
    val next = t.next
    val first = next?.let { medById(t.meds, it.doses.first().medId) }
    Box(modifier.fillMaxWidth().clip(RoundedCornerShape(30.dp)).heightIn(min = 200.dp)) {
        SceneArt(Scene.Evening, Modifier.matchParentSize().hero(Scene.Evening))
        Pip(Mood.Done, Modifier.align(Alignment.TopEnd).padding(16.dp).landing(), size = 104.dp, poke = true)
        Column(Modifier.align(Alignment.BottomStart).padding(20.dp).padding(end = 96.dp)) {
            Line(if (t.missed.isEmpty()) "All done for now" else "Nothing due right now", display(24, 800, 1.15f, p.ink), Modifier.semantics { heading() })
            if (next != null && first != null) {
                Txt(
                    "Next up: ${first.name}${if (next.doses.size > 1) " and ${next.doses.size - 1} more" else ""} at ${fmtTime(next.key)}${relDayAfterTime(next.day, t.today)}.",
                    body(16, 400, 1.4f, p.soft),
                    Modifier.padding(top = 4.dp),
                )
            }
        }
    }
}

@Composable
private fun Lists(t: TodayModel, focus: Slot?, held: Boolean) {
    val l = LocalLayout.current
    val s = rememberStored()
    val later = t.slots.filter { it != focus && (it in t.later || held && it == t.focus) }
    val past = t.past.filter { it != focus }
    val cols = if (l.mode == Mode.Phone || l.mode == Mode.Land) 1 else 2
    if (t.missed.isNotEmpty()) MissedList(t.missed, t.meds, t.today, cols)
    if (later.isNotEmpty()) Section("Later today") { Slots(cols, t.slots, later, t.meds) }
    val low = if (s.settings.refillAlerts) t.low else emptyList()
    if (!l.panel) {
        if (cols == 2 && t.prn.size == 1 && t.courses.size == 1) Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(Modifier.weight(1f)) { Section("When needed") { Box(Modifier.arrive()) { PrnItem(t.prn[0]) } } }
            Box(Modifier.weight(1f)) { Section("Courses") { Box(Modifier.arrive()) { t.courses[0].let { CourseRow(it.med, it.day.n, it.day.total ?: 0) } } } }
        } else {
            if (t.prn.isNotEmpty()) Section("When needed") { Grid(cols, t.prn) { PrnItem(it) } }
            if (t.courses.isNotEmpty()) Section("Courses") { Grid(cols, t.courses) { CourseRow(it.med, it.day.n, it.day.total ?: 0) } }
        }
        if (low.isNotEmpty()) Section("Running low") { Grid(cols, low) { LowRow(it.med, it.info.days ?: 0, it.info.count) } }
    }
    if (past.isNotEmpty()) Section("Earlier today") { Slots(cols, t.slots, past, t.meds) }
}

@Composable
private fun PrnItem(row: PrnRow) {
    val st = row.state
    MedRow(
        row.med,
        withFood = false,
        flat = true,
        extra = when {
            st?.full == true -> "${st.todayCount} today, the most"
            st?.nextAt != null -> "next from ${fmtTime(st.nextAt)}"
            (st?.todayCount ?: 0) > 0 -> "${st!!.todayCount} today"
            else -> null
        },
        trailing = {
            Btn("Take", kind = Kind.Soft, small = true, enabled = st?.canTake == true, label = "Take ${row.med.name} now") {
                act(takePrn(Repo.now.data, row.med))
            }
        },
    )
}

@Composable
private fun MissedList(slots: List<Slot>, meds: List<Medicine>, today: String, cols: Int) {
    val p = LocalPalette.current
    val s = rememberStored()
    val now = rememberNow()
    var every by remember { mutableStateOf(false) }
    fun open(slot: Slot) = slot.doses.filter { doseState(s.logs, it, nowKey(now)).pending }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.resize()) {
        Row(Modifier.arrive(), verticalAlignment = Alignment.CenterVertically) {
            H2("Not logged yet", Modifier.weight(1f))
            if (slots.size > 1) Box(
                Modifier.heightIn(min = 44.dp).tap(label = "Log each one at the time it was due") { act(takeOnTime(Repo.now.data, slots.flatMap(::open), "All")) }.padding(horizontal = 4.dp),
                contentAlignment = Alignment.Center,
            ) { Line("All taken", display(15, 700, 1.2f, p.pipInk)) }
        }
        Grid(cols, if (every) slots else slots.takeLast(2)) { slot ->
            val left = open(slot)
            val shape = RoundedCornerShape(24.dp)
            Column(
                Modifier.fillMaxWidth().resize().softShadow(shape).background(p.card, shape).padding(10.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Row(
                    Modifier.fillMaxWidth().tap(sink = 0.98f) { Nav.open(Over.Dose(slot.key)) },
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    SceneTile(slot.key, slot.scene, 46.dp)
                    Column(Modifier.weight(1f)) {
                        Line(slot.label, display(16, 700, 1.2f, p.ink))
                        Txt(left.mapNotNull { medById(meds, it.medId)?.name }.joinToString(", "), body(14, 400, 1.35f, p.soft))
                    }
                    Column(Modifier.padding(end = 6.dp), horizontalAlignment = Alignment.End) {
                        Line(fmtTime(slot.key), display(15, 700, 1.2f, p.ink))
                        Line(if (slot.day == today) fmtGap(slot.key, now) ?: "today" else "yesterday", body(13, 400, 1.35f, p.soft))
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    MissedAction("Taken on time", p.pipInk, Ic.Check, Modifier.weight(1f)) { act(takeOnTime(Repo.now.data, left, slot.label)) }
                    MissedAction("Skipped", p.ink, null, Modifier.weight(1f)) { act(skip(Repo.now.data, left, slot.label)) }
                }
            }
        }
        if (slots.size > 2 && !every) Box(Modifier.fillMaxWidth().heightIn(min = 44.dp).tap(sink = 0.98f) { every = true }, contentAlignment = Alignment.Center) {
            Line("Show ${slots.size - 2} earlier", display(15, 700, 1.2f, p.pipInk))
        }
    }
}

private fun Modifier.resize(room: androidx.compose.ui.unit.Dp = 32.dp) = layout { m, c ->
    val r = room.roundToPx()
    val pl = m.measure(c.offset(r * 2, r * 2))
    layout(pl.width - r * 2, pl.height - r * 2) { pl.place(-r, -r) }
}.animateContentSize().padding(room)

@Composable
private fun MissedAction(text: String, color: androidx.compose.ui.graphics.Color, icon: Ic?, modifier: Modifier, onClick: () -> Unit) {
    val p = LocalPalette.current
    Row(
        modifier.heightIn(min = 44.dp).tap(onClick = onClick).background(p.milk, CircleShape).padding(horizontal = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally),
    ) {
        icon?.let { Icon(it, color, size = 18.dp) }
        Line(text, display(15, 700, 1.2f, color))
    }
}

@Composable
private fun Section(title: String, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        H2(title, Modifier.arrive())
        content()
    }
}

@Composable
private fun Slots(cols: Int, all: List<Slot>, shown: List<Slot>, meds: List<Medicine>) {
    val reduced = LocalReducedMotion.current
    if (cols > 1) AnimatedContent(
        shown, contentKey = { list -> list.map { it.key } }, label = "slots",
        transitionSpec = { fadeIn(tween(220, 80)) togetherWith fadeOut(tween(120)) using SizeTransform(clip = false) { _, _ -> if (reduced) snap() else spring(1f, 380f) } },
    ) { list -> Grid(cols, list) { SlotRow(it, meds) } }
    else Column(Modifier.layout { m, c ->
        val gap = 8.dp.roundToPx()
        val pl = m.measure(c)
        layout(pl.width, (pl.height - gap).coerceAtLeast(0)) { pl.place(0, 0) }
    }) {
        all.forEach { slot ->
            androidx.compose.runtime.key(slot.key) {
                AnimatedVisibility(
                    slot in shown,
                    enter = if (reduced) fadeIn(tween(160)) else expandVertically(spring(1f, 380f), clip = false) + fadeIn(tween(220, 80)),
                    exit = if (reduced) fadeOut(tween(120)) else shrinkVertically(spring(1f, 380f), clip = false) + fadeOut(tween(120)),
                ) { Box(Modifier.arrive().padding(bottom = 8.dp)) { SlotRow(slot, meds) } }
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun <T> Grid(cols: Int, items: List<T>, item: @Composable (T) -> Unit) {
    FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp), maxItemsInEachRow = cols) {
        items.forEach { Box(Modifier.weight(1f).arrive()) { item(it) } }
        // Keeps the last item half width in an odd two-column row.
        if (cols > 1 && items.size % cols != 0) Spacer(Modifier.weight(1f))
    }
}

@Composable
fun SlotRow(slot: Slot, meds: List<Medicine>) {
    val p = LocalPalette.current
    val names = slot.doses.mapNotNull { medById(meds, it.medId)?.name }
    val snoozed = slot.state == GroupState.Snoozed && slot.until != null
    val status = if (slot.state == GroupState.Unlogged) "not logged" else if (snoozed) "snoozed" else null
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 68.dp)
            .tap(sink = 0.98f) { Nav.open(Over.Dose(slot.key)) }
            .softShadow(RoundedCornerShape(20.dp))
            .background(p.card, RoundedCornerShape(20.dp))
            .padding(start = 10.dp, end = 16.dp, top = 10.dp, bottom = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        SceneTile(slot.key, slot.scene, 48.dp)
        Column(Modifier.weight(1f)) {
            Line(slot.label, display(16, 700, 1.2f, p.ink))
            Txt(names.joinToString(", "), body(14, 400, 1.35f, p.soft))
        }
        if (slot.state == GroupState.Done) {
            Tick(size = 28.dp)
        } else Column(horizontalAlignment = Alignment.End) {
            Line(fmtTime(if (snoozed) slot.until!! else slot.key), display(15, 700, 1.2f, p.ink))
            status?.let { Line(it, body(13, 400, 1.35f, p.soft)) }
        }
    }
}

@Composable
private fun LowRow(med: Medicine, days: Int, count: Double) {
    val p = LocalPalette.current
    Row(
        Modifier.fillMaxWidth().heightIn(min = 64.dp).softShadow(RoundedCornerShape(20.dp)).background(p.card, RoundedCornerShape(20.dp)).padding(start = 10.dp, end = 12.dp, top = 10.dp, bottom = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(Modifier.size(48.dp).background(p.noonWash, RoundedCornerShape(15.dp)), contentAlignment = Alignment.Center) { Pip(Mood.Low, size = 40.dp) }
        Column(Modifier.weight(1f)) {
            Name(med.name, display(16, 700, 1.2f, p.ink))
            Note("${fmtNum(count)} left · ${plural(days, "day")}", body(14, 400, 1.35f, p.soft))
        }
        RefillButton(med)
    }
}

@Composable
private fun CourseRow(med: Medicine, n: Int, total: Int) {
    val p = LocalPalette.current
    Row(
        Modifier.fillMaxWidth().heightIn(min = 64.dp).tap(sink = 0.98f) { Nav.push(Route.Medicine(med.id)) }
            .softShadow(RoundedCornerShape(20.dp)).background(p.card, RoundedCornerShape(20.dp)).padding(12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        PillChip(med.look, med.form, tile = p.sunWash, size = 44.dp)
        Column(Modifier.weight(1f)) {
            Name(med.name, display(16, 700, 1.2f, p.ink))
            Line("Day $n of $total", body(14, 400, 1.35f, p.soft))
        }
        Icon(Ic.Next, p.soft, size = 20.dp)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun YourMedicines(t: TodayModel) {
    val p = LocalPalette.current
    Section("Your medicines") {
        FlowRow(Modifier.arrive(), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalArrangement = Arrangement.spacedBy(12.dp), maxItemsInEachRow = if (LocalLayout.current.panel) 3 else 2) {
            t.meds.forEach { m ->
                val info = t.stock.find { it.med.id == m.id }?.info
                val c = courseDay(m, t.today)
                Column(
                    Modifier.weight(1f).fillMaxRowHeight().tap(sink = 0.98f) { Nav.push(Route.Medicine(m.id)) }
                        .softShadow(RoundedCornerShape(20.dp)).background(p.card, RoundedCornerShape(20.dp)).padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    PillChip(m.look, m.form)
                    NameLine(m.name, doseText(m), display(16, 700, 1.2f, p.ink), Modifier.padding(top = 6.dp))
                    Line(c?.total?.let { "Day ${c.n} of $it" } ?: shortSchedule(m.schedule), body(14, 400, 1.35f, p.soft))
                    if (info != null && m.stock != null) {
                        val fill = (info.count / maxOf(m.stock.pack * 3, info.count, 1.0)).toFloat().coerceIn(0f, 1f)
                        Box(Modifier.padding(top = 8.dp).fillMaxWidth().height(6.dp).background(p.line, CircleShape)) {
                            Box(Modifier.fillMaxWidth(fill).height(6.dp).background(if (info.low) p.noon else p.pip, CircleShape))
                        }
                        Note("${fmtNum(info.count)} left${if (info.low) " · refill soon" else ""}", body(13, 400, 1.3f, p.soft))
                    }
                }
            }
            if (t.meds.size % 2 != 0) Spacer(Modifier.weight(1f))
        }
    }
}

@Composable
private fun Empty(top: androidx.compose.ui.unit.Dp) {
    val p = LocalPalette.current
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 24.dp).padding(top = top, bottom = LocalBottom.current),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(16.dp, Alignment.CenterVertically),
    ) {
        Spacer(Modifier.height(24.dp))
        Pip(Mood.Hello, Modifier.landing(), size = 160.dp, poke = true)
        Line("Nothing to tend yet", display(28, 800, 1.1f, p.ink).copy(textAlign = TextAlign.Center), Modifier.semantics { heading() })
        Txt("Add what you take and when, and Pip will keep the day in order.", body(17, 400, 1.45f, p.soft).copy(textAlign = TextAlign.Center), Modifier.widthIn(max = 320.dp))
        Btn("Add a medicine", Modifier.padding(top = 8.dp), icon = Ic.Plus) { Nav.open(Over.Editor(null)) }
    }
}

@Composable
private fun Night(t: TodayModel, top: androidx.compose.ui.unit.Dp) {
    CompositionLocalProvider(LocalPalette provides Dark) {
        val p = Dark
        val next = t.next
        val first = next?.let { medById(t.meds, it.doses.first().medId) }
        val l = LocalLayout.current
        LaunchedEffect(Unit) { Feels.sound(co.ashwin.tend.feel.Sound.Night) }
        androidx.compose.runtime.DisposableEffect(Unit) {
            co.ashwin.tend.ui.Chrome.bleed = true
            onDispose { co.ashwin.tend.ui.Chrome.bleed = false }
        }
        Box(Modifier.fillMaxSize()) {
            SceneArt(Scene.Night, Modifier.matchParentSize(), palette = p)
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 24.dp).padding(top = top, bottom = LocalBottom.current),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp, Alignment.CenterVertically),
            ) {
                Spacer(Modifier.weight(1f))
                Pip(Mood.Sleep, Modifier.landing(p), size = if (l.mode == Mode.Land || l.heightDp < 640) 112.dp else 176.dp, label = "Pip asleep", poke = true, palette = p)
                Line("All done for today", display(32, 800, 1.15f, p.ink).copy(textAlign = TextAlign.Center), Modifier.semantics { heading() })
                Txt(
                    "${t.progress.done} of ${t.progress.total} logged." +
                        (if (next != null && first != null) " Next up: ${first.name}${if (next.doses.size > 1) " and ${next.doses.size - 1} more" else ""} at ${fmtTime(next.key)} ${relDay(next.day, t.today)}." else "") +
                        " Sleep well.",
                    body(17, 400, 1.45f, p.soft).copy(textAlign = TextAlign.Center),
                    Modifier.widthIn(max = 340.dp),
                )
                FlowRow(
                    Modifier.padding(top = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    t.missed.firstOrNull()?.let { m ->
                        val left = t.missed.sumOf { g -> g.doses.count { doseState(Repo.now.logs, it, nowKey(t.now)).pending } }
                        Btn("Log ${plural(left, "missed dose")}", kind = Kind.Ghost, background = p.night2) { Nav.open(Over.Dose(m.key)) }
                    }
                    Btn("See tomorrow", kind = Kind.Ghost, background = p.night2) { Nav.open(Over.Dose("next")) }
                }
                Spacer(Modifier.weight(1f))
            }
        }
    }
}

/** The tablet's right-hand pane: the week, refills, courses and when-needed history. */
@Composable
fun TodayPanel() {
    val t = rememberToday()
    val s = rememberStored()
    val p = LocalPalette.current
    Column(verticalArrangement = Arrangement.spacedBy(20.dp)) {
        CardBox(Modifier.arrive()) {
            Line("This week", body(17, 700, 1.3f, p.ink), Modifier.semantics { heading() })
            WeekRings(34.dp)
        }
        if (t.prn.isNotEmpty()) Section("When needed") { t.prn.forEach { Box(Modifier.arrive()) { PrnItem(it) } } }
        if (t.low.isNotEmpty() && s.settings.refillAlerts) Section("Running low") { t.low.forEach { Box(Modifier.arrive()) { LowRow(it.med, it.info.days ?: 0, it.info.count) } } }
        if (t.courses.isNotEmpty()) Section("Courses") { t.courses.forEach { Box(Modifier.arrive()) { CourseRow(it.med, it.day.n, it.day.total ?: 0) } } }
    }
}
