package co.ashwin.tend.ui

import co.ashwin.tend.ui.screens.rememberToday
import co.ashwin.tend.ui.screens.act
import co.ashwin.tend.core.fmtTime
import co.ashwin.tend.core.doseState
import co.ashwin.tend.core.nowKey
import co.ashwin.tend.core.pending
import co.ashwin.tend.core.take
import co.ashwin.tend.core.GroupState
import co.ashwin.tend.core.Slot
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.AnimatedVisibility
import com.kyant.backdrop.backdrops.layerBackdrop
import com.kyant.backdrop.backdrops.rememberLayerBackdrop
import androidx.activity.compose.PredictiveBackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.EnterExitState
import androidx.compose.animation.core.SeekableTransitionState
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.rememberTransition
import androidx.compose.ui.unit.IntOffset
import kotlin.math.roundToInt
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.focusable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.key.onKeyEvent
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.traversalIndex
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import co.ashwin.tend.data.Repo
import co.ashwin.tend.data.Theme
import co.ashwin.tend.feel.Feels
import co.ashwin.tend.feel.Haptic
import co.ashwin.tend.feel.Sound
import co.ashwin.tend.ui.screens.DayView
import co.ashwin.tend.ui.screens.DoseSheet
import co.ashwin.tend.ui.screens.HistoryPart
import co.ashwin.tend.ui.screens.HistoryScreen
import co.ashwin.tend.ui.screens.MealTimesScreen
import co.ashwin.tend.ui.screens.MedicineDetail
import co.ashwin.tend.ui.screens.MedicineEdit
import co.ashwin.tend.ui.screens.MedicinesScreen
import co.ashwin.tend.ui.screens.TodayPanel
import co.ashwin.tend.ui.screens.TodayScreen
import co.ashwin.tend.ui.screens.WelcomeScreen
import co.ashwin.tend.ui.screens.YouScreen
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

/** Set by full-bleed screens (the night scene) that draw their own sky under the status bar. */
object Chrome {
    var bleed by mutableStateOf(false)
    var welcomeNight by mutableStateOf(false)
    var takeVisible by mutableStateOf(true)
    var foot by mutableStateOf(0.dp)
}

/** Cross-fades every token, so theme and system changes ease rather than flash. */
@Composable
fun animatePalette(target: Palette): Palette {
    @Composable
    fun c(v: Color) = animateColorAsState(v, tween(320, easing = EaseOut), label = "palette").value
    return Palette(
        c(target.milk), c(target.card), c(target.ink), c(target.soft), c(target.line), c(target.lineStrong),
        c(target.pip), c(target.pipDeep), c(target.pipInk), c(target.onPip), c(target.pipWash),
        c(target.sun), c(target.sunWash), c(target.noon), c(target.noonWash), c(target.dusk), c(target.duskWash),
        c(target.night), c(target.night2), c(target.star), c(target.eye), c(target.scrim), c(target.danger), target.dark,
    )
}

@Composable
fun blend(on: Boolean, yes: Color, no: Color, ms: Int = 150): Color {
    val f by animateFloatAsState(if (on) 1f else 0f, tween(ms), label = "blend")
    return lerp(if (no.alpha == 0f) yes.copy(alpha = 0f) else no, if (yes.alpha == 0f) no.copy(alpha = 0f) else yes, f)
}

@Composable
fun isDark(): Boolean {
    val theme = rememberStored().settings.theme
    val system = isSystemInDarkTheme()
    return theme == Theme.Dark || (theme == Theme.System && system)
}

@Composable
fun TendRoot(reduced: Boolean, splash: Boolean, onSplashDone: () -> Unit, setBars: (light: Boolean) -> Unit) {
    val s = rememberStored()
    val dark = isDark()
    val ground = if (isSystemInDarkTheme()) Dark.milk else Light.milk
    val overlays = remember { Overlays() }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val density = LocalDensity.current
        val layout = with(density) { layoutFor(constraints.maxWidth.toDp().value.toInt(), constraints.maxHeight.toDp().value.toInt()) }
        // Onboarding stays until it is finished or dismissed, even after its first medicine is added.
        val welcome = !s.settings.onboarded
        var leaving by remember { mutableStateOf(false) }
        val juggler = remember { Juggler().apply { if (splash) ready(welcome) } }
        val fade = remember { Animatable(1f) }
        LaunchedEffect(Unit) {
            if (!splash) return@LaunchedEffect
            juggler.calm()
            if (reduced) {
                Stage.settle()
                fade.animateTo(0f, tween(200, easing = EaseOut))
                juggler.end()
            } else {
                juggler.cue(if (welcome) Act.First else Act.Back)
                juggler.play()
            }
            onSplashDone()
        }
        LaunchedEffect(leaving) {
            if (!leaving) return@LaunchedEffect
            if (reduced) {
                fade.snapTo(1f)
                fade.animateTo(0f, tween(220, easing = EaseOut))
            } else juggler.play()
            leaving = false
        }
        // The night sky takes the tab bar, rail and side pane with it, so no light strip sits under it.
        val palette = animatePalette(if (dark || (Chrome.bleed && !welcome)) Dark else Light)
        setBars(
            when {
                !Stage.arrived && !leaving -> ground == Light.milk
                welcome || !Stage.arrived -> !Chrome.welcomeNight
                else -> !dark && !Chrome.bleed
            },
        )
        TendTheme(palette, reduced) {
            CompositionLocalProvider(
                LocalLayout provides layout,
                LocalOverlays provides overlays,
                LocalWide provides layout.dialogs,
                LocalDensity provides Density(density.density, density.fontScale.coerceAtMost(if (layout.narrow) 1.15f else 1.3f)),
            ) {
                val keys = remember { FocusRequester() }
                val page = rememberLayerBackdrop()
                LaunchedEffect(Unit) { runCatching { keys.requestFocus() } }
                Box(Modifier.fillMaxSize().background(palette.milk).focusRequester(keys).focusable().onKeyEvent(::shortcut)) {
                    Box(Modifier.fillMaxSize().layerBackdrop(page).background(palette.milk).semantics { if (overlays.any) hideFromAccessibility() }) {
                        if (!welcome || Chrome.welcomeNight) Box(
                            Modifier.fillMaxSize()
                                .then(if (welcome) Modifier.semantics { hideFromAccessibility() } else Modifier)
                                .drawWithContent { if (!welcome) drawContent() },
                        ) { Shell(layout) }
                        if (welcome || leaving) Box(
                            Modifier.fillMaxSize().graphicsLayer { if (reduced && leaving) alpha = fade.value },
                        ) {
                            WelcomeScreen(juggler, leaving, ground) {
                                Feels.haptic(Haptic.Success)
                                Feels.sound(Sound.Taken)
                                if (!reduced) juggler.cue(Act.Home)
                                leaving = true
                                Repo.settings { it.copy(onboarded = true) }
                            }
                        }
                    }
                    Box(Modifier.fillMaxSize().imePadding().semantics { traversalIndex = -1f }) {
                        CompositionLocalProvider(LocalGlass provides page) { OverlayHost(overlays) }
                    }
                    // Over a sheet the toast moves to the top, so it never covers the sheet's buttons.
                    Box(
                        if (overlays.any || welcome) Modifier.align(Alignment.TopCenter).windowInsetsPadding(WindowInsets.statusBars).padding(top = 8.dp)
                        else Modifier.align(Alignment.BottomCenter)
                            .padding(bottom = Chrome.foot + 8.dp),
                    ) { CompositionLocalProvider(LocalGlass provides page) { ToastHost() } }
                    if (juggler.on) Juggle(juggler, ground) { if (reduced && !leaving) fade.value else 1f }
                }
            }
        }
    }
}

@Composable
private fun Shell(layout: Layout) {
    val p = LocalPalette.current
    val top = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val behind = rememberLayerBackdrop()
    val lift = if (bottomInset > 32.dp) bottomInset + 8.dp else maxOf(bottomInset, 14.dp)
    val due = dueNow()
    val nudge = layout.mode != Mode.Land && due != null && (Nav.tab != Tab.Today || !Chrome.takeVisible)
    val foot = (if (layout.phone) lift + BarHeight else maxOf(bottomInset, 14.dp)) + if (nudge) 64.dp else 0.dp
    LaunchedEffect(foot) { Chrome.foot = foot }
    Row(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal))) {
        if (!layout.phone) Rail(slim = layout.mode == Mode.Land, top = top)
        Box(Modifier.weight(1f).fillMaxHeight()) {
            Box(Modifier.fillMaxSize().layerBackdrop(behind).background(p.milk)) {
                Box(
                    Modifier
                        .fillMaxSize()
                        .then(if (!layout.phone) Modifier.padding(bottom = bottomInset) else Modifier),
                ) {
                    CompositionLocalProvider(LocalBottom provides if (layout.phone) foot + 28.dp else if (nudge) 104.dp else 32.dp) { Screens(layout, top) }
                    if (!Chrome.bleed) Box(
                        Modifier.fillMaxWidth().height(top + 6.dp).background(
                            androidx.compose.ui.graphics.Brush.verticalGradient(
                                0f to p.milk, top.value / (top.value + 6f) to p.milk, 1f to p.milk.copy(alpha = 0f),
                            ),
                        ),
                    )
                    if (layout.phone && !Chrome.bleed) Box(
                        Modifier.align(Alignment.BottomCenter).fillMaxWidth().height(lift + BarHeight * 0.7f).background(
                            androidx.compose.ui.graphics.Brush.verticalGradient(0f to p.milk.copy(alpha = 0f), 0.75f to p.milk, 1f to p.milk),
                        ),
                    )
                }
            }
            if (layout.mode != Mode.Land) CompositionLocalProvider(LocalGlass provides behind) {
                Column(Modifier.align(Alignment.BottomCenter).padding(horizontal = if (layout.narrow) 12.dp else 18.dp).padding(bottom = if (layout.phone) lift else maxOf(bottomInset, 14.dp)).widthIn(max = if (layout.phone) 460.dp else 400.dp)) {
                    AnimatedVisibility(
                        nudge,
                        enter = slideInVertically(spring(0.85f, 420f)) { it } + fadeIn(tween(160)),
                        exit = slideOutVertically(tween(200, easing = EaseOut)) { it } + fadeOut(tween(140)),
                    ) { NudgeBar(due) }
                    if (layout.phone) TabBar()
                }
            }
        }
        if (layout.panel) ContextPane(top)
    }
    when (val o = Nav.over) {
        is Over.Dose -> androidx.compose.runtime.key(o.due) { DoseSheet(o.due) { Nav.closeOver() } }
        is Over.Editor -> androidx.compose.runtime.key(o.id) { MedicineEdit(o.id) { Nav.closeOver() } }
        null -> Unit
    }
}

private const val Span = 400
private val Travel = spring(1f, 330f, 0.0005f)
private val Along = tween<IntOffset>(Span, easing = LinearEasing)

@Composable
private fun Screens(layout: Layout, top: Dp) {
    val reduced = LocalReducedMotion.current
    val p = LocalPalette.current
    val density = LocalDensity.current
    val glide = with(density) { 28.dp.roundToPx() }
    val route = Nav.current
    val stage = remember { SeekableTransitionState(route) }
    val shown = rememberTransition(stage, label = "screens")
    val scope = rememberCoroutineScope()
    fun place(r: Route): Any = if (layout.split) when (r) {
        is Route.Medicine -> Route.Medicines
        is Route.Day -> Route.History
        else -> r
    } else r
    LaunchedEffect(route) {
        if (stage.currentState != route || stage.targetState != route) stage.animateTo(route, Travel)
    }
    PredictiveBackHandler(enabled = Nav.canPop && Nav.over == null) { progress ->
        val under = Nav.beneath
        try {
            progress.collect { if (under != null) stage.seekTo(it.progress.coerceIn(0f, 1f), under) }
            Nav.pop()
        } catch (e: CancellationException) {
            scope.launch { stage.animateTo(Nav.current, Travel) }
            throw e
        }
    }
    shown.AnimatedContent(
        transitionSpec = {
            val from = initialState
            val to = targetState
            val deeper = Nav.depth(to) - Nav.depth(from)
            fun drift(way: Int) = (slideInHorizontally(Along) { glide * way } + fadeIn(tween(Span / 2, Span / 6, LinearEasing))) togetherWith
                (slideOutHorizontally(Along) { -glide * way } + fadeOut(tween(Span / 4, easing = LinearEasing)))
            val move = when {
                reduced -> fadeIn(tween(Span, easing = LinearEasing)) togetherWith fadeOut(tween(Span / 2, easing = LinearEasing))
                from.tab != to.tab -> drift(if (to.tab.ordinal > from.tab.ordinal) 1 else -1)
                from is Route.Day && to is Route.Day -> drift(if (to.date > from.date) 1 else -1)
                deeper < 0 -> slideInHorizontally(Along) { -(it * 0.3f).roundToInt() } togetherWith slideOutHorizontally(Along) { it }
                else -> slideInHorizontally(Along) { it } togetherWith slideOutHorizontally(Along) { -(it * 0.3f).roundToInt() }
            }
            move.apply { targetContentZIndex = Nav.depth(to).toFloat() } using null
        },
        contentKey = ::place,
    ) { r ->
        val deep = Nav.depth(r) > 0
        val cover by transition.animateFloat({ tween(Span, easing = LinearEasing) }, label = "cover") { if (it == EnterExitState.Visible) 0f else 1f }
        val under = !deep && shown.currentState.tab == shown.targetState.tab && !reduced
        Box(
            Modifier.fillMaxSize()
                .then(if (deep) Modifier.background(p.milk) else Modifier)
                .drawWithContent {
                    drawContent()
                    if (under) drawRect(p.scrim, alpha = 0.35f * cover)
                    if (deep && cover in 0.001f..0.999f) {
                        val w = 24.dp.toPx()
                        drawRect(
                            androidx.compose.ui.graphics.Brush.horizontalGradient(0f to Color.Transparent, 1f to Color.Black.copy(alpha = 0.08f), startX = -w, endX = 0f),
                            topLeft = androidx.compose.ui.geometry.Offset(-w, 0f),
                            size = androidx.compose.ui.geometry.Size(w, size.height),
                        )
                    }
                },
        ) {
            if (layout.split && place(r) == Route.Medicines) MedicinesSplit((r as? Route.Medicine)?.id, top)
            else if (layout.split && place(r) == Route.History) HistorySplit((r as? Route.Day)?.date, top)
            else when (r) {
                Route.Today -> TodayScreen(top)
                Route.Medicines -> MedicinesScreen(top)
                is Route.Medicine -> MedicineDetail(r.id, top)
                Route.History -> HistoryScreen(top)
                is Route.Day -> DayView(r.date, top, page = true)
                Route.You -> YouScreen(top)
                Route.MealTimes -> MealTimesScreen(top)
            }
        }
    }
}

@Composable
private fun MedicinesSplit(selected: String?, top: Dp) {
    val route = Nav.current
    val s = rememberStored()
    val id = (route as? Route.Medicine)?.id ?: selected ?: s.meds.firstOrNull { !it.isArchived }?.id
    Row(Modifier.fillMaxSize()) {
        Box(Modifier.weight(0.46f)) { MedicinesScreen(top, id) }
        AnimatedContent(id, Modifier.weight(0.54f), transitionSpec = { fadeIn(tween(200)) togetherWith fadeOut(tween(90)) }, label = "detail") { m ->
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(top = top + 72.dp, end = 24.dp, bottom = LocalBottom.current)) {
                Box(Modifier.widthIn(max = 720.dp)) { MedicineDetail(m, top, inPanel = true) }
            }
        }
    }
}

@Composable
private fun HistorySplit(selected: String?, top: Dp) {
    val route = Nav.current
    val day = (route as? Route.Day)?.date ?: selected
    Row(Modifier.fillMaxSize()) {
        Box(Modifier.weight(0.48f)) { HistoryScreen(top, day, HistoryPart.Summary) }
        AnimatedContent(day, Modifier.weight(0.52f), transitionSpec = { fadeIn(tween(200)) togetherWith fadeOut(tween(90)) }, label = "day") { d ->
            if (d == null) HistoryScreen(top, null, HistoryPart.Days)
            else Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(top = top + 20.dp, end = 24.dp, bottom = LocalBottom.current)) {
                DayView(d, top, page = false)
            }
        }
    }
}

@Composable
private fun ContextPane(top: Dp) {
    if (Nav.current != Route.Today) return
    Box(Modifier.width(360.dp).fillMaxHeight().verticalScroll(rememberScrollState()).padding(top = top + 24.dp, end = 24.dp, bottom = 24.dp).semantics { contentDescription = "Details" }) {
        TodayPanel()
    }
}

private val BarHeight = 64.dp

@Composable
private fun dueNow(): Slot? {
    val f = rememberToday().focus
    return f?.takeIf { it.state == GroupState.Due || it.state == GroupState.Snoozed }
}

@Composable
private fun NudgeBar(slot: Slot?) {
    var held by remember { mutableStateOf(slot) }
    if (slot != null) held = slot
    val f = held ?: return
    CapsuleBar(
        f.label,
        "due ${fmtTime(f.key)}",
        "Take",
        Modifier.padding(bottom = 8.dp),
        lead = { Pip(Mood.Due, size = 36.dp) },
        onOpen = { Nav.open(Over.Dose(f.key)) },
        onAction = {
            val open = f.doses.filter { doseState(Repo.now.logs, it, nowKey()).pending }
            if (open.isNotEmpty()) act(take(Repo.now.data, open, f.label, nowKey()))
        },
    )
}

@Composable
private fun TabBar() {
    val p = LocalPalette.current
    val density = LocalDensity.current
    val reduced = LocalReducedMotion.current
    var width by remember { mutableIntStateOf(0) }
    var finger by remember { mutableStateOf<Float?>(null) }
    val n = Tab.entries.size
    val cell = with(density) { (width / n).toDp() }
    val rest = cell * Tab.entries.indexOf(Nav.tab)
    val at = finger?.let { with(density) { (it - width / n / 2f).coerceIn(0f, width - width / n.toFloat()).toDp() } } ?: rest
    val x by animateDpAsState(at, if (reduced) tween(0) else if (finger != null) spring(0.8f, 1600f) else spring(1f, 480f), label = "tab")
    val swell by animateFloatAsState(if (finger != null && !reduced) 1.08f else 1f, spring(0.6f, 500f), label = "swell")
    Box(Modifier.fillMaxWidth().height(BarHeight).glass(CircleShape).padding(4.dp)) {
        if (width > 0) Box(
            Modifier.offset(x = x).size(cell, BarHeight - 8.dp).graphicsLayer { scaleX = swell; scaleY = swell }
                .background(if (p.dark) Color(0x24FFFFFF) else Color(0x141D2430), CircleShape),
        )
        Row(
            Modifier.fillMaxSize().onSizeChanged { width = it.width }.pointerInput(Unit) {
                detectHorizontalDragGestures(
                    onDragStart = { finger = it.x },
                    onDragEnd = {
                        finger?.let { f -> Nav.go(Tab.entries[(f / (size.width / n)).toInt().coerceIn(0, n - 1)]) }
                        finger = null
                    },
                    onDragCancel = { finger = null },
                ) { change, _ ->
                    val was = finger?.let { (it / (size.width / n)).toInt() }
                    finger = change.position.x
                    if ((change.position.x / (size.width / n)).toInt() != was) Feels.haptic(Haptic.Tick)
                }
            },
        ) { Tab.entries.forEach { t -> TabItem(t, Modifier.weight(1f)) } }
    }
}

@Composable
private fun TabItem(t: Tab, modifier: Modifier, slim: Boolean = false, pill: Boolean = false) {
    val p = LocalPalette.current
    val on = Nav.tab == t
    val fg = blend(on, p.pipInk, p.ink, 150)
    val bg = blend(on && pill, p.pipWash, Color.Transparent, 150)
    Column(
        modifier
            .height(56.dp)
            .tap(role = Role.Tab, sink = 0.92f) { if (!on) Feels.haptic(Haptic.Tick); Nav.go(t) }
            .semantics(mergeDescendants = true) { selected = on }
            .background(bg, CircleShape),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(2.dp, Alignment.CenterVertically),
    ) {
        Icon(if (on) t.lit else t.icon, fg, size = 26.dp)
        if (!slim) Line(t.label, body(11, if (on) 700 else 600, 1.2f, fg).copy(textAlign = TextAlign.Center))
    }
}

@Composable
private fun Rail(slim: Boolean, top: Dp) {
    val p = LocalPalette.current
    val shape = RoundedCornerShape(if (slim) 28.dp else 36.dp)
    Column(
        Modifier.zIndex(1f).fillMaxHeight()
            .windowInsetsPadding(WindowInsets.navigationBars.only(WindowInsetsSides.Bottom))
            .padding(start = 12.dp, end = 4.dp, top = top + 8.dp, bottom = 12.dp)
            .width(if (slim) 68.dp else 96.dp)
            .softShadow(shape).background(p.card, shape).edge(shape)
            .padding(vertical = if (slim) 8.dp else 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(if (slim) 2.dp else 10.dp),
    ) {
        if (!slim) Pip(Mood.Idle, size = 48.dp, poke = true)
        if (!slim) Spacer(Modifier.height(6.dp))
        Tab.entries.forEach { t -> TabItem(t, Modifier.width(if (slim) 56.dp else 80.dp), slim = slim, pill = true) }
        Spacer(Modifier.weight(1f))
        IconBtn(Ic.Plus, "Add medicine", tone = p.pipDeep, tint = p.onPip, size = if (slim) 48.dp else 56.dp) { Nav.open(Over.Editor(null)) }
    }
}
