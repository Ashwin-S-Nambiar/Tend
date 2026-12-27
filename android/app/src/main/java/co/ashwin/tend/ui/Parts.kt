package co.ashwin.tend.ui

import androidx.compose.ui.graphics.Color
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.derivedStateOf
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.layout.positionInWindow
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import co.ashwin.tend.core.DoseState
import co.ashwin.tend.core.Medicine
import co.ashwin.tend.core.clock
import co.ashwin.tend.core.doseNote
import co.ashwin.tend.core.doseText
import co.ashwin.tend.core.dueDate
import co.ashwin.tend.core.fmtTime
import co.ashwin.tend.core.keepTogether
import co.ashwin.tend.core.minutesBetween
import co.ashwin.tend.core.refill
import co.ashwin.tend.data.Repo
import co.ashwin.tend.data.Stored
import co.ashwin.tend.feel.Feels
import co.ashwin.tend.feel.Haptic
import co.ashwin.tend.feel.Sound
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.time.Instant
import kotlin.math.abs

@Composable
fun rememberStored(): Stored = Repo.state.collectAsState().value

/** The current minute, ticking on the minute while the app is visible. */
@Composable
fun rememberNow(): Instant {
    var now by remember { mutableStateOf(clock()) }
    val owner = LocalLifecycleOwner.current
    LaunchedEffect(owner) {
        owner.lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) {
            while (true) {
                now = clock()
                delay(60_000L - now.toEpochMilli() % 60_000L + 50)
            }
        }
    }
    return now
}

enum class Mode { Phone, Land, Tab, Lap }

@Stable
data class Layout(val mode: Mode, val widthDp: Int, val heightDp: Int) {
    val phone get() = mode == Mode.Phone
    /** Room for side panels and a context pane. */
    val panel get() = mode == Mode.Lap
    val split get() = mode != Mode.Land && widthDp >= 840
    /** Room for dialogs instead of bottom sheets. */
    val dialogs get() = (mode == Mode.Tab || mode == Mode.Lap)
    /** Compact phones (320 to 360dp wide) tighten type and padding. */
    val narrow get() = widthDp < 360
}

fun layoutFor(widthDp: Int, heightDp: Int): Layout {
    val mode = when {
        heightDp < 480 && widthDp > heightDp -> Mode.Land
        widthDp < 600 -> Mode.Phone
        widthDp < 1000 -> Mode.Tab
        else -> Mode.Lap
    }
    return Layout(mode, widthDp, heightDp)
}

val LocalLayout = compositionLocalOf { Layout(Mode.Phone, 400, 800) }

@Composable
fun Txt(
    text: String,
    style: androidx.compose.ui.text.TextStyle,
    modifier: Modifier = Modifier,
    lines: Int = Int.MAX_VALUE,
) = BasicText(text, modifier, style = style, maxLines = lines, overflow = if (lines == Int.MAX_VALUE) TextOverflow.Clip else TextOverflow.Ellipsis)

@Composable
fun Line(text: String, style: androidx.compose.ui.text.TextStyle, modifier: Modifier = Modifier) = BasicText(
    text,
    modifier,
    style = style,
    maxLines = 1,
    softWrap = false,
    overflow = TextOverflow.Ellipsis,
    autoSize = TextAutoSize.StepBased(
        minFontSize = (style.fontSize.value * 0.75f).coerceAtLeast(11f).coerceAtMost(style.fontSize.value - 0.5f).sp,
        maxFontSize = style.fontSize,
        stepSize = 0.5.sp,
    ),
)

@Composable
fun NameLine(name: String, dose: String, style: androidx.compose.ui.text.TextStyle, modifier: Modifier = Modifier) {
    val p = LocalPalette.current
    val text = buildAnnotatedString {
        append(name)
        if (dose.isNotEmpty()) withStyle(SpanStyle(fontFamily = Ui, fontWeight = FontWeight(600), fontSize = 14.sp, color = p.soft, letterSpacing = 0.sp)) { append("\u2002" + keepTogether(dose)) }
    }
    BasicText(text, modifier, style = style)
}

@Composable
fun Name(name: String, style: androidx.compose.ui.text.TextStyle, modifier: Modifier = Modifier) = NameLine(name, "", style, modifier)

@Composable
fun Note(text: String, style: androidx.compose.ui.text.TextStyle, modifier: Modifier = Modifier) = Txt(keepTogether(text.replaceFirstChar { it.uppercase() }), style, modifier)

/** A medicine in a list: its pill, name and dose, the details under them and, once logged, a check or a dash. */
@Composable
fun MedRow(
    med: Medicine,
    modifier: Modifier = Modifier,
    amount: Double? = null,
    state: DoseState? = null,
    extra: String? = null,
    milk: Boolean = false,
    flat: Boolean = false,
    withFood: Boolean = true,
    index: Int = 0,
    trailing: (@Composable RowScope.() -> Unit)? = null,
    onLongClick: (() -> Unit)? = null,
    // Last, so MedRow(...) { } reads as a tap handler, never as content.
    onClick: (() -> Unit)? = null,
) {
    val p = LocalPalette.current
    val done = state == DoseState.Taken || state == DoseState.Skipped
    val row = Modifier
        .fillMaxWidth()
        .heightIn(min = 56.dp)
        .then(if (onClick != null) Modifier.tap(onClick = onClick, onLongClick = onLongClick, sink = 0.98f) else Modifier)
        .background(if (milk) p.milk else if (p.dark && !p.raised && !flat) Color(0x1FFFFFFF) else p.card, RoundedCornerShape(20.dp))
        .semantics(mergeDescendants = true) {
            if (state != null) stateDescription = when (state) {
                DoseState.Taken -> "taken"
                DoseState.Skipped -> "skipped"
                DoseState.Snoozed -> "snoozed"
                DoseState.Open -> "not yet"
            }
        }
        .padding(horizontal = 10.dp, vertical = 8.dp)
    Row(modifier.then(row), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        PillChip(med.look, med.form, tile = if (milk) p.card else p.milk)
        Column(Modifier.weight(1f)) {
            NameLine(med.name, doseText(med, amount), body(16, 700, 1.25f, if (done) p.soft else p.ink))
            doseNote(med, withFood, extra).takeIf { it.isNotEmpty() }?.let { Note(it, body(14, 400, 1.35f, p.soft)) }
        }
        trailing?.invoke(this)
        if (state != null) DoseMark(state, index)
    }
}

/** The check that pops in when a dose is logged, staggered down a list. */
@Composable
fun DoseMark(state: DoseState, index: Int) {
    val p = LocalPalette.current
    val on = state == DoseState.Taken || state == DoseState.Skipped
    val reduced = LocalReducedMotion.current
    var shown by remember { mutableStateOf(on) }
    LaunchedEffect(on) {
        if (on && !shown && !reduced) delay(index * 60L)
        shown = on
    }
    if (shown) Tick(size = 28.dp, skipped = state == DoseState.Skipped)
    else Spacer(Modifier.size(28.dp))
}

data class SwipeAct(val label: String, val icon: Ic, val color: Color, val run: () -> Unit)

private object Swiped {
    var row by mutableStateOf<Any?>(null)
}

/**
 * Swipe a row left for its actions. A short swipe rests with the buttons showing, a long one runs
 * the button nearest the edge. The left 20dp of the screen belongs to the system back gesture, and
 * TalkBack gets every action as a custom action.
 */
@Composable
fun SwipeRow(actions: List<SwipeAct>, modifier: Modifier = Modifier, clip: Boolean = false, content: @Composable () -> Unit) {
    val p = LocalPalette.current
    val density = LocalDensity.current
    val scope = rememberCoroutineScope()
    val x = remember { Animatable(0f) }
    val me = remember { Any() }
    var width by remember { mutableIntStateOf(1) }
    var windowX by remember { mutableFloatStateOf(0f) }
    var past by remember { mutableStateOf(false) }
    var blocked by remember { mutableStateOf(false) }
    val edge = with(density) { 20.dp.toPx() }
    val rest = with(density) { (54 * actions.size + 6).dp.toPx() }
    LaunchedEffect(Swiped.row) { if (Swiped.row !== me && x.value != 0f) x.animateTo(0f, spring(0.9f, 500f)) }
    fun shut() { scope.launch { x.animateTo(0f, spring(0.9f, 500f)) } }
    val drag = rememberDraggableState { d ->
        if (blocked) return@rememberDraggableState
        val raw = x.value + d
        val far = -raw > width * 0.6f
        if (far != past) {
            past = far
            Feels.haptic(Haptic.Tick)
        }
        scope.launch { x.snapTo(if (raw > 0) raw * 0.25f else raw) }
    }
    Box(
        modifier
            .fillMaxWidth()
            .then(if (clip) Modifier.clip(RoundedCornerShape(20.dp)) else Modifier)
            .onSizeChanged { width = it.width }
            .onGloballyPositioned { windowX = it.positionInWindow().x }
            .semantics { if (actions.isNotEmpty()) customActions = actions.map { a -> CustomAccessibilityAction(a.label) { a.run(); true } } },
    ) {
        val open by remember { derivedStateOf { x.value < -1f } }
        if (open) Row(
            Modifier.matchParentSize().semantics { hideFromAccessibility() },
            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            actions.forEachIndexed { i, a ->
                val last = i == actions.lastIndex
                Box(
                    Modifier
                        .graphicsLayer {
                            val shown = ((-x.value - (actions.lastIndex - i) * 54.dp.toPx()) / 54.dp.toPx()).coerceIn(0f, 1f)
                            alpha = if (past && !last) 0f else shown
                            scaleX = 0.5f + 0.5f * shown
                            scaleY = 0.5f + 0.5f * shown
                        }
                        .width(with(density) { if (last && past) maxOf(46.dp, (-x.value).toDp() - 8.dp) else 46.dp })
                        .height(46.dp)
                        .tap(label = a.label) { shut(); a.run() }
                        .background(a.color, CircleShape)
                        .sheen(CircleShape),
                    contentAlignment = Alignment.Center,
                ) { Icon(a.icon, if (p.dark) Color(0xFF0B1A2E) else Color.White, size = 22.dp) }
            }
        }
        Box(
            Modifier
                .graphicsLayer { translationX = x.value }
                .draggable(
                    drag,
                    Orientation.Horizontal,
                    enabled = actions.isNotEmpty(),
                    onDragStarted = { start ->
                        past = false
                        blocked = windowX + start.x < edge
                        if (!blocked) Swiped.row = me
                    },
                    onDragStopped = { v ->
                        val to = x.value + v * 0.12f
                        when {
                            !blocked && past && v <= 50 -> {
                                x.animateTo(-width.toFloat(), tween(160, easing = EaseOut))
                                actions.last().run()
                                past = false
                                x.snapTo(0f)
                            }
                            !blocked && -to > rest * 0.5f -> x.animateTo(-rest, spring(0.8f, 500f), v)
                            else -> x.animateTo(0f, spring(0.85f, 500f), v)
                        }
                    },
                ),
        ) {
            content()
            if (open) Box(Modifier.matchParentSize().pointerInput(Unit) { detectTapGestures { shut() } })
        }
    }
}

/** "When did you take them?" with the wheel, and a plain sentence saying what will be logged. */
@Composable
fun TimeSheet(open: Boolean, onClose: () -> Unit, title: String, defaultTime: String, day: String, dueKey: String?, onSave: (String) -> Unit) {
    val p = LocalPalette.current
    var time by remember(open, defaultTime) { mutableStateOf(defaultTime) }
    Sheet(
        open = open,
        onClose = onClose,
        label = title,
        header = { Line(title, display(22, 800, 1.15f, p.ink), Modifier.padding(top = 4.dp, bottom = 4.dp)) },
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Btn("Cancel", Modifier.weight(1f), Kind.Soft) { onClose() }
                Btn("Save", Modifier.weight(1f)) { onSave(time); onClose() }
            }
        },
    ) {
        if (open) TimeWheel(time) { time = it }
        val at = "${day}T$time"
        val sentence = buildString {
            append(fmtTime(time))
            append(if (day == co.ashwin.tend.core.dayKey()) " today" else " ${co.ashwin.tend.core.relDay(day)}")
            if (dueKey != null) {
                val m = minutesBetween(dueDate(dueKey), dueDate(at))
                when {
                    m == 0L -> append(", when it was due")
                    abs(m) < 120 -> append(", ${abs(m)} min ${if (m < 0) "before" else "after"} due")
                    else -> append(", ${co.ashwin.tend.core.fmtOffset(abs(m).toInt())} ${if (m < 0) "before" else "after"} due")
                }
            }
            append(".")
        }
        BasicText(sentence, style = body(15, 400, 1.4f, p.soft))
    }
}

@Composable
fun RefillButton(med: Medicine) {
    Btn("Refill", kind = Kind.Soft, small = true) {
        val o = refill(Repo.now.data, med)
        val undo = Repo.apply(o)
        Feels.haptic(Haptic.Tap)
        toast(o.message, undo)
    }
}
