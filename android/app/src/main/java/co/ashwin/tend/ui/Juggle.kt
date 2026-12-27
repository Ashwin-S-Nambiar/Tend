package co.ashwin.tend.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.toSize
import co.ashwin.tend.core.Scene
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt
import kotlinx.coroutines.delay

class Perch(val scene: Scene, val at: LayoutCoordinates) {
    val rect: Rect? get() = if (at.isAttached) Rect(at.positionInRoot(), at.size.toSize()) else null
}

object Stage {
    var landed by mutableStateOf(true)
    var arrived by mutableStateOf(true)
    var flying by mutableStateOf(emptySet<String>())
    var pip: LayoutCoordinates? = null
    var palette = Light
    var welcome: LayoutCoordinates? = null
    var track: LayoutCoordinates? = null
    var fall = 0f
    var hero: Perch? = null
    val perches = mutableMapOf<String, Perch>()

    fun hold() { landed = false; arrived = false }

    fun settle() { landed = true; arrived = true; flying = emptySet() }
}

private fun LayoutCoordinates?.rect(): Rect? = this?.takeIf { it.isAttached }?.let { Rect(it.positionInRoot(), it.size.toSize()) }

fun Modifier.landing(palette: Palette? = null): Modifier = composed {
    Stage.palette = palette ?: LocalPalette.current
    onGloballyPositioned { Stage.pip = it }.graphicsLayer { alpha = if (Stage.landed) 1f else 0f }
}

fun Modifier.hero(scene: Scene): Modifier = composed {
    val mine = remember { arrayOfNulls<Perch>(1) }
    DisposableEffect(Unit) { onDispose { if (Stage.hero === mine[0]) Stage.hero = null } }
    onGloballyPositioned { mine[0] = Perch(scene, it); Stage.hero = mine[0] }
}

fun Modifier.arrive(): Modifier = composed {
    val reduced = LocalReducedMotion.current
    val up = remember { Animatable(if (Stage.arrived) 1f else 0f) }
    val spot = remember { arrayOfNulls<LayoutCoordinates>(1) }
    LaunchedEffect(Stage.arrived) {
        if (!Stage.arrived) up.snapTo(0f)
        else if (up.value < 1f) {
            val y = spot[0].rect()?.top ?: 0f
            if (!reduced) delay((y / 14f).toLong().coerceIn(0L, 160L))
            up.animateTo(1f, spring(1f, 224f))
        }
    }
    onGloballyPositioned { spot[0] = it }.graphicsLayer {
        alpha = up.value.coerceIn(0f, 1f)
        translationY = if (reduced) 0f else (1f - up.value) * 24.dp.toPx()
    }
}

@Composable
fun SceneTile(key: String, scene: Scene, size: Dp) {
    val p = LocalPalette.current
    val out = key in Stage.flying
    val squash = remember { Animatable(0f) }
    var was by remember { mutableStateOf(out) }
    LaunchedEffect(out) {
        if (was && !out) {
            squash.animateTo(0.14f, tween(60, easing = EaseOut))
            squash.animateTo(0f, spring(0.5f, 340f))
        }
        was = out
    }
    DisposableEffect(key) { onDispose { Stage.perches.remove(key) } }
    Box(
        Modifier.size(size).onGloballyPositioned { Stage.perches[key] = Perch(scene, it) }
            .graphicsLayer { scaleX = 1f + squash.value; scaleY = 1f - squash.value }
            .background(p.sceneTile(scene), RoundedCornerShape(15.dp)),
        contentAlignment = Alignment.Center,
    ) { Box(Modifier.graphicsLayer { alpha = if (key in Stage.flying) 0f else 1f }) { SceneIcon(scene) } }
}

private fun span(t: Float, at: Float, d: Float) = ((t - at) / d).coerceIn(0f, 1f)
private fun bump(t: Float, at: Float, d: Float) = sin(PI.toFloat() * span(t, at, d))
private fun ease(x: Float) = x * x * (3 - 2 * x)
private fun mix(a: Float, b: Float, f: Float) = a + (b - a) * f

private fun bounce(t: Float, at: Float, d: Float, bounce: Float = 0f): Float {
    if (t <= at) return 0f
    val s = (t - at) / 1000f
    val w = 2 * PI.toFloat() / (d / 1000f)
    val z = 1 - bounce
    if (z >= 1f) return 1 - (1 + w * s) * exp(-w * s)
    val wd = w * sqrt(1 - z * z)
    return 1 - exp(-z * w * s) * (cos(wd * s) + z * w / wd * sin(wd * s))
}

private class Held(val y: Float, val scale: Float)

private const val HELD = 0.58f
private const val PIP_Y = 73f
private const val PIP_SIZE = 196f
private val TOWER = listOf(Held(-29f, 3.1f), Held(-79f, 2.7f), Held(-117f, 2.5f), Held(-145f, 1.9f))

private sealed interface Goal {
    class Tile(val key: String) : Goal
    data object Orb : Goal
    data object Bead : Goal
    data object Pip : Goal
}

private class Timing(
    val arrive: Float, val start: Float, val gap: Float, val flight: Float, val pip: Float, val glide: Float,
    val lift: List<Float>, val hold: Float = 0f,
)

enum class Act { Back, First, Home }

class Dawn(val box: Rect, val radius: Float, val scene: Scene, val light: Float, val show: Float, val fade: Float)

class Juggler {
    var act by mutableStateOf(Act.Back)
        private set
    var on by mutableStateOf(false)
        private set
    private var t by mutableFloatStateOf(0f)
    private val rig = Rig(Mood.Idle)
    private var goals = emptyList<Goal>()
    private val down = mutableSetOf<Int>()
    private var from: Rect? = null
    private var time = timing(Act.Back)
    var size = Size.Zero
    var density = 1f

    private fun timing(act: Act) = when (act) {
        Act.Back -> Timing(270f, 150f, 48f, 400f, 330f, 540f, listOf(70f, 96f, 120f, 150f))
        Act.First -> Timing(220f, 170f, 85f, 520f, 460f, 520f, listOf(190f, 170f, 180f, 190f), 170f)
        Act.Home -> Timing(430f, 150f, 60f, 560f, 420f, 540f, listOf(250f, 300f, 300f, 280f))
    }

    private fun leaves(i: Int) = time.start + (3 - i) * time.gap
    private fun lands(i: Int) = leaves(i) + time.flight + time.hold
    private val settled get() = time.pip + time.glide
    private val end get() = maxOf(settled, lands(0)) + 40f

    fun ready(first: Boolean) {
        act = if (first) Act.First else Act.Back
        t = 0f
        on = true
    }

    fun end() {
        Stage.settle()
        on = false
    }

    suspend fun calm() {
        val first = withFrameNanos { it }
        var last = first
        var still = 0
        while (still < 2) {
            val now = withFrameNanos { it }
            still = if (now - last < 30_000_000) still + 1 else 0
            last = now
            if (now - first > 600_000_000) return
        }
    }

    fun cue(next: Act) {
        act = next
        time = timing(next)
        t = 0f
        down.clear()
        from = Stage.welcome.rect()
        goals = Scene.entries.map { if (next == Act.First) Goal.Bead else perch(it) }
        Stage.flying = goals.mapNotNull { (it as? Goal.Tile)?.key }.toSet() + if (next == Act.Back) emptySet() else (0..3).map { "bead$it" }.toSet()
        if (next == Act.Home) Stage.hold()
        on = true
    }

    suspend fun play() {
        val next = act
        var last = -1L
        while (t < end) withFrameNanos { now ->
            if (last >= 0) {
                val gap = ((now - last) / 1e9f).coerceAtMost(1 / 30f)
                rig.mood = if (next == Act.Home || t > 240) Mood.Hello else Mood.Idle
                rig.step((t + gap * 1000).toLong(), gap)
                t += gap * 1000
            }
            last = now
            if (t >= time.arrive && !Stage.arrived) Stage.arrived = true
            for (i in 0..3) if (t >= lands(i) && down.add(i)) when (val g = goals[i]) {
                is Goal.Tile -> Stage.flying -= g.key
                Goal.Bead -> Stage.flying -= "bead$i"
                else -> Unit
            }
            if (t >= settled && !Stage.landed) {
                Rig.relay = rig
                Stage.landed = true
            }
        }
        end()
    }

    private fun perch(s: Scene): Goal {
        val seen = Stage.perches.filterValues { it.scene == s }.mapNotNull { (k, v) -> v.rect?.let { k to it } }
            .filter { (_, r) -> r.center.y < size.height - 110 * density && r.top > 40 * density }
        return seen.minByOrNull { it.second.top }?.let { Goal.Tile(it.first) } ?: if (Stage.hero?.takeIf { it.rect != null }?.scene == s) Goal.Orb else Goal.Pip
    }

    private class Spot(val at: Offset, val scale: Float, val fades: Boolean)

    private fun bead(i: Int): Offset {
        val r = Stage.track.rect() ?: return Offset(size.width / 2, size.height)
        val edge = 25 * density
        return Offset(r.left + edge + (r.width - edge * 2) / 3 * i, r.center.y - Stage.fall)
    }

    private fun spot(i: Int): Spot {
        when (val g = goals[i]) {
            is Goal.Tile -> Stage.perches[g.key]?.rect?.let { return Spot(it.center, 1f, false) }
            Goal.Bead -> return Spot(bead(i), (if (i > 0) 17f else 22f) / 26f, false)
            Goal.Orb -> Stage.hero?.let { h ->
                val r = h.rect ?: return@let
                val (c, d) = sceneOrb(r.size, h.scene, density)
                val (x, y, m) = listOf(Triple(13f, 15f, 7f), Triple(13f, 13f, 9f), Triple(13f, 18f, 10f), Triple(12f, 14f, 9f))[i]
                val k = d / m
                return Spot(r.topLeft + c - Offset((x - 13) * k, (y - 13) * k), k / density, true)
            }
            Goal.Pip -> Unit
        }
        return Spot((Stage.pip.rect() ?: Rect(size.width / 2, size.height / 2, size.width / 2, size.height / 2)).center, 0.6f, true)
    }

    fun DrawScope.paint(ground: Color) {
        this@Juggler.size = size
        this@Juggler.density = density
        if (act == Act.Back) drawRect(ground, alpha = 1 - span(t, 270f, 180f))
        if (!Stage.landed || t == 0f) pip()
        for (i in 0..3) if (i !in down) shape(i)
    }

    private fun DrawScope.shape(i: Int) {
        val u = span(t, leaves(i), time.flight)
        val a: Offset
        val scale: Float
        if (act == Act.Home) {
            a = bead(i)
            scale = (if (i == 3) 22f else 17f) / 26f
        } else {
            val held = minOf(t, leaves(i))
            val sway = sin(held / 95 + i * 0.8f) * (1.5f + i * 1.3f) * span(held, 0f, 90f)
            a = center + Offset(sway, TOWER[i].y + bump(held, 0f, 220f) * (16 - i * 2)) * (HELD * density)
            scale = TOWER[i].scale * HELD
        }
        if (u <= 0f || goals.isEmpty()) return mark(a, scale, i)
        val z = spot(i)
        val x = mix(a.x, z.at.x, u + 0.35f * (1 - (1 - u).pow(3) - u))
        val y = mix(a.y, z.at.y, u * u * 0.55f + u * 0.45f) - time.lift[i] * density * 4 * u * (1 - u)
        val after = t - leaves(i) - time.flight
        val jelly = if (after > 0) 0.3f * exp(-after / 90) * sin(after / 36) else 0f
        val alpha = if (z.fades) 1 - span(u, 0.72f, 0.28f) else if (act == Act.First && i > 0) 1 - 0.6f * span(after, 0f, time.hold) else 1f
        mark(Offset(x, y), mix(scale, z.scale, ease(u)), i, sin(PI.toFloat() * u) * if (i % 2 == 0) -26 else 26, jelly, if (act == Act.First) u else 0f, alpha)
    }

    private fun DrawScope.mark(at: Offset, scale: Float, i: Int, turn: Float = 0f, jelly: Float = 0f, tint: Float = 0f, alpha: Float = 1f) {
        if (alpha <= 0f) return
        val k = scale * density
        val c = when (i) { 0 -> Light.sun; 1 -> Light.noon; 2 -> Light.dusk; else -> lerp(Light.star, NightBead, tint) }.copy(alpha = alpha)
        withTransform({
            translate(at.x, at.y)
            rotate(turn, Offset.Zero)
            scale(1 + jelly, 1 - jelly, Offset.Zero)
            translate(-13 * k, -13 * k)
        }) { drawSceneIcon(Scene.entries[i], Light.copy(sun = c, noon = c, dusk = c, star = c), k) }
    }

    private fun DrawScope.pip() {
        val home = act == Act.Home
        val f = bounce(t, time.pip, time.glide, 0.08f)
        val arc = sin(PI.toFloat() * f.coerceIn(0f, 1f))
        val a = from
        val at = if (home && a != null) a.center else center + Offset(0f, PIP_Y * HELD * density)
        val side = if (home && a != null) a.width else PIP_SIZE * HELD * density
        val to = if (act == Act.First) from else Stage.pip.rect()
        val dip = if (home) bump(t, 90f, 200f) else bump(t, 0f, 220f)
        val up = if (home) 40 * bump(t, 190f, 300f) + 30 * arc else if (act == Act.Back) 24 * bump(t, 170f, 240f) + 30 * arc else 26 * bump(t, 190f, 260f)
        val stretch = if (home) 0.08f * bump(t, 200f, 180f) else 0.07f * bump(t, 180f, 200f)
        val turn = if (home) 0f else 14 * (1 - f)
        val c = if (to == null) at else Offset(mix(at.x, to.center.x, f), mix(at.y, to.center.y, f))
        val k = (if (to == null) side else mix(side, to.width, f)) / 200f
        val gaze = if (home) 0f else if (act == Act.Back) -9 * (1 - bounce(t, 150f, 520f, 0.12f).coerceAtMost(1f)) else -9 * (1 - span(t, 600f, 300f))
        val p = if (act != Act.First && Stage.palette.dark) f.coerceIn(0f, 1f).let { g ->
            Light.copy(pip = lerp(Light.pip, Dark.pip, g), pipDeep = lerp(Light.pipDeep, Dark.pipDeep, g), eye = lerp(Light.eye, Dark.eye, g))
        } else Light
        val fade = if (to == null) 1 - span(t, time.pip, 200f) else 1f
        if (fade <= 0f) return
        val dp = density
        withTransform({
            translate(c.x - k * 84 * sin(turn * PI.toFloat() / 180), c.y + 88 * k + (if (home) 0f else dip * 4 * (1 - f) * HELD * dp) - up * dp)
            rotate(turn, Offset.Zero)
            scale(k * (1 + 0.07f * dip), k * (1 - 0.1f * dip + stretch), Offset.Zero)
            translate(-100f, -188f)
        }) { rig.draw(this, t.toLong(), p, gaze, fade) }
    }

    fun dawn(): Dawn? {
        if (act != Act.Home || !on || size == Size.Zero) return null
        val f = bounce(t, 330f, 560f)
        val u = f.coerceIn(0f, 1f)
        val full = Rect(Offset.Zero, size)
        val show = span(t, 250f, 150f).coerceAtLeast(0.01f)
        val h = Stage.hero
        val r = h?.rect
        if (h == null || r == null) {
            if (Chrome.bleed) return Dawn(full, 0f, Scene.Night, 0f, 0f, 1 - span(t, 330f, 260f))
            val pip = Stage.pip.rect() ?: from ?: full
            return Dawn(blend(full, pip.deflate(pip.width * 0.42f), u), size.width / 2 * (u * 1.6f).coerceAtMost(1f), Scene.Morning, u, show, 1 - span(u, 0.8f, 0.2f))
        }
        return Dawn(blend(full, r, f), 30 * density * (u * 1.6f).coerceAtMost(1f), h.scene, (u * 1.15f).coerceAtMost(1f), show, 1 - span(t, 640f, 180f))
    }

    private fun blend(a: Rect, b: Rect, f: Float) = Rect(mix(a.left, b.left, f), mix(a.top, b.top, f), mix(a.right, b.right, f), mix(a.bottom, b.bottom, f))
}

val NightBead = Color(0xFF5C7FB8)

private val RAMP = listOf(0f to Color(0xFF182544), 0.3f to Color(0xFF3D4A78), 0.55f to Color(0xFFF0A98A), 0.78f to Color(0xFFFFD98F))

private fun wash(f: Float, scene: Scene, p: Palette): Color {
    val goal = p.wash(scene)
    if (p.dark || scene == Scene.Night || scene == Scene.Evening) return lerp(Light.night, goal, f)
    val stops = RAMP + (1f to goal)
    val i = stops.indexOfLast { it.first <= f }.coerceIn(0, stops.size - 2)
    return lerp(stops[i].second, stops[i + 1].second, (f - stops[i].first) / (stops[i + 1].first - stops[i].first))
}

private class Window(val box: Rect, val radius: Float) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline {
        val r = minOf(radius, box.width / 2, box.height / 2).coerceAtLeast(0f)
        return Outline.Rounded(RoundRect(box.left, box.top, box.right, box.bottom, r, r))
    }
}

fun Modifier.daybreak(juggler: Juggler): Modifier = graphicsLayer {
    juggler.dawn()?.let {
        shape = Window(it.box, it.radius)
        clip = true
        alpha = it.fade
    }
}

fun DrawScope.daylight(juggler: Juggler, night: DrawScope.() -> Unit) {
    val d = juggler.dawn() ?: return night()
    if (d.show < 1f) night()
    if (d.show <= 0f || d.box.width < 1f || d.box.height < 1f) return
    withTransform({ translate(d.box.left, d.box.top) }) {
        val p = if (Stage.palette.dark) Dark else Light
        drawScene(d.scene, p, wash = wash(d.light, d.scene, p), rise = d.light, area = d.box.size, alpha = d.show)
    }
}

@Composable
fun Juggle(juggler: Juggler, ground: Color, fade: () -> Float) {
    Canvas(Modifier.fillMaxSize().graphicsLayer { alpha = fade() }.semantics { contentDescription = "Tend is opening" }) {
        with(juggler) { paint(ground) }
    }
}
