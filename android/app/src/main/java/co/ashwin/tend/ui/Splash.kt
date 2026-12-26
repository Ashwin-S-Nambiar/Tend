package co.ashwin.tend.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameMillis
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.lerp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.toSize
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.sin
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch

object Stage {
    var landed by mutableStateOf(true)
    var spot: Rect? = null
    var mood = Mood.Idle
    var palette = Light
    var welcome by mutableStateOf<Rect?>(null)
}

fun Modifier.landing(mood: Mood, palette: Palette? = null): Modifier = composed {
    Stage.mood = mood
    Stage.palette = palette ?: LocalPalette.current
    onGloballyPositioned { Stage.spot = Rect(it.positionInRoot(), it.size.toSize()) }.graphicsLayer { alpha = if (Stage.landed) 1f else 0f }
}

val Glide = CubicBezierEasing(0.5f, 0f, 0.15f, 1f)

private fun swell(x: Float): Float = x.coerceIn(0f, 1f).let { it * it * (3 - 2 * it) }

private fun Modifier.arc(f: () -> Float, from: Rect, to: () -> Rect): Modifier = graphicsLayer {
    val t = f()
    val z = to()
    val lift = minOf(70.dp.toPx(), abs(z.center.y - from.center.y) * 0.25f + 24.dp.toPx())
    val c = lerp(from.center, z.center, t)
    translationX = c.x - from.center.x
    translationY = c.y - from.center.y - sin(PI.toFloat() * t) * lift
    val grow = 1f + (z.width / from.width.coerceAtLeast(1f) - 1f) * t
    scaleX = grow
    scaleY = grow
}

private suspend fun steady() {
    val first = withFrameMillis { it }
    var last = first
    var calm = 0
    while (calm < 2) {
        val now = withFrameMillis { it }
        calm = if (now - last < 30) calm + 1 else 0
        last = now
        if (now - first > 600) return
    }
}

@Composable
fun Splash(night: Boolean, welcome: Boolean, done: () -> Unit) {
    val reduced = LocalReducedMotion.current
    val sky = if (night) Dark.milk else Light.milk
    val f = remember { Animatable(0f) }
    val squash = remember { Animatable(1f) }
    val fade = remember { Animatable(1f) }
    var goal by remember { mutableStateOf<Rect?>(null) }
    var mood by remember { mutableStateOf(Mood.Idle) }
    LaunchedEffect(Unit) {
        steady()
        if (reduced) {
            Stage.landed = true
            fade.animateTo(0f, tween(200, easing = EaseOut))
            done()
            return@LaunchedEffect
        }
        squash.animateTo(0.88f, tween(90, easing = EaseOut))
        goal = if (welcome) Stage.welcome else Stage.spot
        if (goal != null) mood = if (welcome) Mood.Done else Stage.mood
        coroutineScope {
            launch { squash.animateTo(1f, spring(0.6f, 300f)) }
            async { f.animateTo(1f, tween(520, easing = Glide)) }.await()
            Stage.landed = true
        }
        if (welcome) fade.animateTo(0f, tween(180, easing = EaseOut))
        done()
    }
    BoxWithConstraints(Modifier.fillMaxSize().graphicsLayer { alpha = fade.value }.semantics { contentDescription = "Tend is opening" }) {
        val density = LocalDensity.current
        val side = with(density) { 114.dp.toPx() }
        val mid = with(density) { Offset(maxWidth.toPx() / 2, maxHeight.toPx() / 2) }
        val home = Rect(Offset(mid.x - side / 2, mid.y - side / 2), androidx.compose.ui.geometry.Size(side, side))
        Canvas(Modifier.fillMaxSize()) {
            val t = f.value
            val c = lerp(mid, goal?.center ?: mid, t)
            val far = hypot(maxOf(c.x, size.width - c.x), maxOf(c.y, size.height - c.y)) * 1.02f
            val sun = 80.dp.toPx().let { it + (far - it) * swell(t * 1.3f) }
            val hole = if (welcome) 0f else far * swell((t - 0.14f) / 0.86f)
            fun ring(outer: Rect?, inner: Float, color: Color) = drawPath(
                Path().apply {
                    fillType = PathFillType.EvenOdd
                    if (outer == null) addRect(Rect(Offset.Zero, size)) else addOval(outer)
                    if (inner > 0f) addOval(Rect(c, inner))
                },
                color,
            )
            if (sun < far) ring(null, sun, sky)
            if (hole < far) ring(Rect(c, sun), hole, Light.sun)
        }
        Pip(
            mood,
            Modifier.align(Alignment.Center).arc({ f.value }, home, { goal ?: home }).graphicsLayer {
                scaleX = 2f - squash.value
                scaleY = squash.value
                alpha = if (goal == null) 1f - f.value else 1f
                transformOrigin = TransformOrigin(0.5f, 0.95f)
            },
            size = 114.dp,
            palette = animatePalette(if (goal != null && !welcome) Stage.palette else Light),
        )
    }
}

@Composable
fun Carry(from: Rect, done: () -> Unit) {
    val f = remember { Animatable(0f) }
    var goal by remember { mutableStateOf<Rect?>(null) }
    var mood by remember { mutableStateOf(Mood.Done) }
    val size: Dp = with(LocalDensity.current) { from.width.toDp() }
    LaunchedEffect(Unit) {
        withFrameMillis { }
        goal = Stage.spot
        if (goal != null) mood = Stage.mood
        f.animateTo(1f, spring(0.86f, 110f, 0.001f))
        done()
    }
    Box(Modifier.fillMaxSize()) {
        Pip(
            mood,
            Modifier.offset { androidx.compose.ui.unit.IntOffset(from.left.toInt(), from.top.toInt()) }
                .arc({ f.value }, from, { goal ?: from }).graphicsLayer { alpha = if (goal == null) 1f - f.value else 1f },
            size = size,
            palette = animatePalette(if (goal != null) Stage.palette else Light),
        )
    }
}
