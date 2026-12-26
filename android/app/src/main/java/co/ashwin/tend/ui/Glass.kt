package co.ashwin.tend.ui

import android.os.Build
import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.traversalIndex
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.kyant.backdrop.Backdrop
import com.kyant.backdrop.drawBackdrop
import com.kyant.backdrop.effects.blur
import com.kyant.backdrop.effects.lens
import com.kyant.backdrop.effects.vibrancy
import com.kyant.backdrop.highlight.Highlight
import com.kyant.backdrop.shadow.Shadow
import kotlin.math.roundToInt

val LocalGlass = staticCompositionLocalOf<Backdrop?> { null }

val LocalBottom = staticCompositionLocalOf { 32.dp }

object Anchor {
    var rect = Rect.Zero
}

fun Modifier.glass(shape: Shape, tint: Color? = null, blur: Dp = 10.dp, bend: Dp = 18.dp, shade: Float = 0.12f, live: (() -> Color)? = null): Modifier = composed {
    val p = LocalPalette.current
    val back = LocalGlass.current
    val fill = tint ?: p.card.copy(alpha = if (p.dark) 0.5f else 0.55f)
    if (back == null || Build.VERSION.SDK_INT < 31) softShadow(shape).clip(shape).drawBehind { drawRect((live?.invoke() ?: fill).copy(alpha = 0.97f)) }.edge(shape)
    else drawBackdrop(
        backdrop = back,
        shape = { shape },
        effects = {
            vibrancy()
            blur(blur.toPx())
            lens(bend.toPx(), bend.toPx() * 1.6f, depthEffect = true)
        },
        highlight = { Highlight.Default.copy(alpha = if (p.dark) 0.5f else 1f) },
        shadow = { Shadow(radius = 24.dp, color = Color.Black.copy(alpha = shade)) },
        onDrawSurface = { drawRect(live?.invoke() ?: fill) },
    ).edge(shape)
}

fun Modifier.edge(shape: Shape): Modifier = composed {
    val dark = LocalPalette.current.dark
    border(
        0.75.dp,
        Brush.verticalGradient(
            if (dark) listOf(Color.White.copy(alpha = 0.30f), Color.White.copy(alpha = 0.08f), Color.White.copy(alpha = 0.16f))
            else listOf(Color(0x0F1D2430), Color(0x1A1D2430), Color(0x2B1D2430)),
        ),
        shape,
    )
}

fun Modifier.sheen(shape: Shape): Modifier = border(
    1.dp,
    Brush.verticalGradient(listOf(Color.White.copy(alpha = 0.42f), Color.White.copy(alpha = 0.06f), Color.White.copy(alpha = 0.18f))),
    shape,
)

fun Modifier.fadeFoot(size: Dp = 16.dp): Modifier = graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent {
    drawContent()
    val h = this.size.height
    if (h > 0f) drawRect(Brush.verticalGradient(0f to Color.Black, (1f - size.toPx() / h).coerceIn(0f, 1f) to Color.Black, 1f to Color.Transparent), blendMode = BlendMode.DstIn)
}

@Composable
fun TitleRow(title: String, sub: String? = null, trailing: (@Composable () -> Unit)? = null) {
    val p = LocalPalette.current
    val l = LocalLayout.current
    Row(
        Modifier.fillMaxWidth().heightIn(min = 48.dp).padding(horizontal = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Column(Modifier.weight(1f)) {
            Line(title, display(if (sub == null) if (l.phone) 32 else 40 else if (l.narrow) 26 else if (l.phone) 28 else 38, 800, 1.1f, p.ink), Modifier.semantics { heading() })
            sub?.let { Line(it, body(14, 500, 1.3f, p.soft)) }
        }
        trailing?.invoke()
    }
}

@Composable
fun GlassMenu(open: Boolean, onClose: () -> Unit, title: String, actions: List<SheetAction>) {
    var shown by remember { mutableStateOf(open) }
    LaunchedEffect(open) { if (open) shown = true }
    if (!shown) return
    val list by rememberUpdatedState(actions)
    val close by rememberUpdatedState(onClose)
    val at = remember { Anchor.rect }
    Portal(raise = false) {
        val p = LocalPalette.current
        val reduced = LocalReducedMotion.current
        val grow = remember { Animatable(0f) }
        LaunchedEffect(open) {
            if (open) grow.animateTo(1f, if (reduced) tween(140) else spring(0.78f, 520f))
            else { grow.animateTo(0f, tween(140, easing = EaseOut)); shown = false }
        }
        BackHandler(open) { close() }
        Box(
            Modifier.fillMaxSize()
                .pointerInput(Unit) { detectTapGestures { close() } }
                .semantics { contentDescription = "Close"; traversalIndex = 1f },
        )
        val shape = RoundedCornerShape(28.dp)
        var corner by remember { mutableStateOf(TransformOrigin(1f, 0f)) }
        Column(
            Modifier
                .layout { m, c ->
                    val gap = 8.dp.roundToPx()
                    val edge = 12.dp.roundToPx()
                    val above = at.top.toInt() - gap - 40.dp.roundToPx()
                    val below = c.maxHeight - at.bottom.toInt() - gap - 32.dp.roundToPx()
                    val w = 264.dp.roundToPx().coerceAtMost(c.maxWidth - edge * 2)
                    val pl = m.measure(Constraints(w, w, 0, maxOf(above, below, 160.dp.roundToPx())))
                    val down = pl.height <= below || below >= above
                    val right = at.center.x > c.maxWidth / 2f
                    val x = (if (right) at.right.roundToInt() - w else at.left.roundToInt()).coerceIn(edge, maxOf(edge, c.maxWidth - w - edge))
                    val y = (if (down) at.bottom.roundToInt() + gap else at.top.roundToInt() - gap - pl.height).coerceIn(edge, maxOf(edge, c.maxHeight - pl.height - edge))
                    corner = TransformOrigin(((at.center.x - x) / w).coerceIn(0f, 1f), if (down) 0f else 1f)
                    layout(c.maxWidth, c.maxHeight) { pl.place(x, y) }
                }
                .graphicsLayer {
                    val g = grow.value
                    alpha = (g * 1.6f).coerceIn(0f, 1f)
                    if (!reduced) {
                        transformOrigin = corner
                        scaleX = 0.4f + 0.6f * g
                        scaleY = 0.4f + 0.6f * g
                    }
                }
                .glass(shape, p.card.copy(alpha = if (p.dark) 0.78f else 0.76f), blur = 16.dp, shade = 0.2f)
                .clip(shape)
                .semantics { paneTitle = title }
                .verticalScroll(rememberScrollState())
                .padding(8.dp),
        ) {
            list.forEachIndexed { i, a ->
                if (a.danger && i > 0 && !list[i - 1].danger) Box(Modifier.padding(horizontal = 14.dp, vertical = 4.dp).fillMaxWidth().height(1.dp).background(p.line))
                val color = if (a.danger) p.danger else p.ink
                Row(
                    Modifier.fillMaxWidth().heightIn(min = 48.dp).tap(sink = 0.97f) { close(); a.onSelect() }.padding(horizontal = 14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    Box(Modifier.width(22.dp)) { a.icon?.let { Icon(it, if (a.danger) p.danger else p.pipInk, size = 22.dp) } }
                    Line(a.label, body(16, 600, 1.3f, color), Modifier.weight(1f))
                }
            }
        }
    }
}

@Composable
fun CapsuleBar(title: String, sub: String, action: String, modifier: Modifier = Modifier, lead: @Composable () -> Unit, onOpen: () -> Unit, onAction: () -> Unit) {
    val p = LocalPalette.current
    Row(
        modifier.fillMaxWidth().heightIn(min = 56.dp).glass(CircleShape).padding(start = 14.dp, end = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        lead()
        Column(Modifier.weight(1f).tap(sink = 0.98f, label = "Open this dose", onClick = onOpen).padding(vertical = 8.dp)) {
            Line(title, display(15, 700, 1.2f, p.ink))
            Line(sub, body(13, 500, 1.3f, p.soft))
        }
        Btn(action, small = true, onClick = onAction)
    }
}
