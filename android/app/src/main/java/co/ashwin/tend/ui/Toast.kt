package co.ashwin.tend.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import co.ashwin.tend.core.Feel
import co.ashwin.tend.core.Outcome
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.abs

enum class Mark { Done, Skipped, Snoozed, Failed }

data class ToastMsg(val text: String, val mark: Mark, val undo: (() -> Unit)?, val id: Long = System.nanoTime())

/** One toast at a time, announced politely, with Undo where the action allows it. */
object Toasts {
    val current = mutableStateOf<ToastMsg?>(null)
    fun show(text: String, mark: Mark, undo: (() -> Unit)?) {
        current.value = ToastMsg(text, mark, undo)
    }
    fun dismiss() {
        current.value = null
    }
}

fun toast(text: String, mark: Mark = Mark.Done, undo: (() -> Unit)? = null) = Toasts.show(text, mark, undo)

fun toast(outcome: Outcome, undo: (() -> Unit)?) = toast(
    outcome.message,
    when (outcome.feel) {
        Feel.Skip -> Mark.Skipped
        Feel.Snooze -> Mark.Snoozed
        else -> Mark.Done
    },
    undo,
)

@Composable
fun ToastHost(modifier: Modifier = Modifier) {
    val msg = Toasts.current.value
    val reduced = LocalReducedMotion.current
    AnimatedContent(
        msg,
        modifier,
        transitionSpec = {
            (if (reduced) fadeIn(tween(160)) togetherWith fadeOut(tween(160))
            else (slideInVertically(tween(260, easing = EaseOut)) { it / 2 } + fadeIn(tween(200))) togetherWith
                (slideOutVertically(tween(180, easing = EaseOut)) { it / 2 } + fadeOut(tween(160)))) using SizeTransform(clip = false)
        },
        contentAlignment = Alignment.BottomCenter,
        label = "toast",
    ) { m ->
        val density = LocalDensity.current
        if (m == null) Box(Modifier)
        else CompositionLocalProvider(LocalDensity provides Density(density.density, density.fontScale.coerceAtMost(1.15f))) { ToastCard(m) }
    }
}

@Composable
private fun ToastCard(m: ToastMsg) {
    val p = LocalPalette.current
    val x = remember(m.id) { Animatable(0f) }
    val scope = rememberCoroutineScope()
    LaunchedEffect(m.id) {
        delay(if (m.undo != null) 5000 else 3000)
        if (Toasts.current.value?.id == m.id) Toasts.dismiss()
    }
    val drag = rememberDraggableState { d -> scope.launch { x.snapTo(x.value + d) } }
    val fg = p.ink
    Row(
        Modifier
            .padding(horizontal = 16.dp)
            .widthIn(max = 480.dp)
            .graphicsLayer { translationX = x.value; alpha = 1f - (abs(x.value) / 400f).coerceIn(0f, 0.9f) }
            .draggable(drag, Orientation.Horizontal, onDragStopped = { v ->
                if (abs(x.value) > 96 || abs(v) > 800) {
                    x.animateTo(if (x.value + v * 0.1f > 0) 900f else -900f, tween(160))
                    Toasts.dismiss()
                } else x.animateTo(0f, spring(1f, 500f))
            })
            .heightIn(min = 52.dp)
            .glass(CircleShape, p.card.copy(alpha = if (p.dark) 0.9f else 0.88f), blur = 14.dp, shade = 0.18f)
            .semantics { liveRegion = LiveRegionMode.Polite }
            .padding(start = 12.dp, end = if (m.undo == null) 20.dp else 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        when (m.mark) {
            Mark.Done -> Tick(size = 28.dp)
            Mark.Skipped -> Tick(size = 28.dp, skipped = true)
            Mark.Snoozed -> Badge(Ic.Snooze, p.pipInk, p.pipWash)
            Mark.Failed -> Badge(Ic.Close, p.soft, p.line)
        }
        Line(m.text, body(15, 600, 1.3f, fg), Modifier.weight(1f, fill = false).padding(vertical = 14.dp))
        m.undo?.let { undo ->
            Box(
                Modifier
                    .heightIn(min = 44.dp)
                    .tap(label = "Undo") { undo(); Toasts.dismiss() }
                    .padding(start = 4.dp),
                contentAlignment = Alignment.Center,
            ) {
                Box(Modifier.height(36.dp).background(p.pipWash, CircleShape).padding(horizontal = 14.dp), Alignment.Center) {
                    BasicText("Undo", style = display(15, 700, 1.2f, p.pipInk))
                }
            }
        }
    }
}

@Composable
private fun Badge(icon: Ic, ink: Color, disc: Color) {
    Box(Modifier.size(28.dp).background(disc, CircleShape), Alignment.Center) { Icon(icon, ink, size = 18.dp) }
}
