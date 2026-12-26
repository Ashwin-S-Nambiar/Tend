package co.ashwin.tend.ui.screens

import co.ashwin.tend.ui.fadeFoot
import androidx.compose.foundation.layout.asPaddingValues
import co.ashwin.tend.ui.glass
import co.ashwin.tend.ui.LocalGlass
import com.kyant.backdrop.backdrops.rememberLayerBackdrop
import com.kyant.backdrop.backdrops.layerBackdrop
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.layout.boundsInRoot
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.LineBreak
import androidx.compose.ui.unit.dp
import co.ashwin.tend.alarm.Permissions
import co.ashwin.tend.core.ROUTINE_NAME
import co.ashwin.tend.core.ROUTINE_ORDER
import co.ashwin.tend.core.ROUTINE_SCENE
import co.ashwin.tend.core.medicineDose
import co.ashwin.tend.core.readBackup
import co.ashwin.tend.core.shortSchedule
import co.ashwin.tend.core.sortMeds
import co.ashwin.tend.data.Repo
import co.ashwin.tend.feel.Feels
import co.ashwin.tend.feel.Haptic
import co.ashwin.tend.feel.Sound
import co.ashwin.tend.ui.Btn
import co.ashwin.tend.ui.Chrome
import co.ashwin.tend.ui.Dark
import co.ashwin.tend.ui.Drawer
import co.ashwin.tend.ui.EaseOut
import co.ashwin.tend.ui.Ic
import co.ashwin.tend.ui.Icon
import co.ashwin.tend.ui.Kind
import co.ashwin.tend.ui.Light
import co.ashwin.tend.ui.Line
import co.ashwin.tend.ui.LocalLayout
import co.ashwin.tend.ui.LocalPalette
import co.ashwin.tend.ui.LocalReducedMotion
import co.ashwin.tend.ui.Mode
import co.ashwin.tend.ui.Mood
import co.ashwin.tend.ui.PillChip
import co.ashwin.tend.ui.Pip
import co.ashwin.tend.ui.SceneIcon
import co.ashwin.tend.ui.Txt
import co.ashwin.tend.ui.body
import co.ashwin.tend.ui.display
import co.ashwin.tend.ui.rememberStored
import co.ashwin.tend.ui.tap
import co.ashwin.tend.ui.toast
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.sin

private const val LAST = 3

private val SKY = listOf(Color(0xFFFFC845), Color(0xFFFFC98A), Color(0xFFFFCDB6), Color(0xFFE6D0EE), Color(0xFFC3E4F9), Color(0xFF5C7FB8), Color(0xFF182544))
private val HILL = listOf(Color(0xFFF2B22E), Color(0xFFFBAE62), Color(0xFFFFAF8D), Color(0xFFCDB0E0), Color(0xFF9DD2F4), Color(0xFF3F5E9C), Color(0xFF22335C))
private val ORB = listOf(Color(0xFFFFE9A6), Color(0xFFFFB56E), Color(0xFFFF8B5E), Color(0xFFC99BE0), Color(0xFF7CC4F0), Color(0xFF6FA6DE), Color(0xFF6FA6DE))
private val STARS = listOf(
    Triple(0.08f, 0.2f, 1.6f), Triple(0.2f, 0.5f, 1.1f), Triple(0.33f, 0.12f, 1.3f), Triple(0.47f, 0.34f, 1f), Triple(0.6f, 0.08f, 1.4f),
    Triple(0.68f, 0.44f, 1.1f), Triple(0.8f, 0.2f, 1.6f), Triple(0.92f, 0.52f, 1f), Triple(0.14f, 0.74f, 1f), Triple(0.88f, 0.76f, 1.2f),
)

private fun List<Color>.at(pos: Float): Color {
    val x = pos * 2
    val i = floor(x).toInt().coerceIn(0, size - 2)
    return lerp(this[i], this[i + 1], (x - i).coerceIn(0f, 1f))
}

object WelcomeStage {
    var pip by mutableStateOf<Rect?>(null)
}

private fun DrawScope.sky(pos: Float, ground: Float, reach: Float) {
    val w = size.width
    val at = pos.coerceIn(0f, LAST.toFloat())
    drawRect(SKY.at(at))
    val night = (at - 2f).coerceIn(0f, 1f)
    if (night > 0f) for ((x, y, r) in STARS) drawCircle(Light.star, r * density, Offset(x * w, y * ground), alpha = night)

    val rx = minOf(reach * 0.36f, 260 * density)
    val r = minOf(reach * 0.17f, ground * 0.2f, 92 * density)
    val ry = ground * 0.74f
    fun arc(t: Float) = Offset(reach / 2 - cos(PI.toFloat() * t) * rx, ground - sin(PI.toFloat() * t) * ry)
    val t = if (at <= 2f) 0.24f + at * 0.29f else 0.82f + (at - 2f) * 0.4f
    val c = arc(t)
    if (c.y < ground + r) drawCircle(ORB.at(at), r, c)
    if (night > 0f) {
        val m = arc(-0.12f + 0.4f * night)
        val d = r * 0.62f
        val moon = Path().apply { addOval(Rect(m, d)) }
        val bite = Path().apply { addOval(Rect(m + Offset(d * 0.55f, -d * 0.25f), d * 0.9f)) }
        drawPath(Path.combine(PathOperation.Difference, moon, bite), Light.star)
    }

    val far = Path().apply {
        moveTo(0f, ground + 6 * density)
        quadraticTo(w * 0.24f, ground - 52 * density, w * 0.56f, ground - 6 * density)
        quadraticTo(w * 0.8f, ground + 22 * density, w, ground - 30 * density)
        lineTo(w, size.height); lineTo(0f, size.height); close()
    }
    drawPath(far, HILL.at(at), alpha = 0.55f)
    val near = Path().apply {
        moveTo(0f, ground - 18 * density)
        quadraticTo(w * 0.3f, ground + 26 * density, w * 0.62f, ground - 8 * density)
        quadraticTo(w * 0.84f, ground - 30 * density, w, ground + 4 * density)
        lineTo(w, size.height); lineTo(0f, size.height); close()
    }
    drawPath(near, HILL.at(at))
}

@Composable
private fun Rise(i: Int, content: @Composable () -> Unit) {
    val reduced = LocalReducedMotion.current
    val v = remember { Animatable(if (reduced) 1f else 0f) }
    LaunchedEffect(Unit) {
        delay(70L + i * 45L)
        v.animateTo(1f, tween(380, easing = EaseOut))
    }
    Box(Modifier.fillMaxWidth().graphicsLayer { alpha = v.value; translationY = (1 - v.value) * 18.dp.toPx() }) { content() }
}

@Composable
fun WelcomeScreen(finish: () -> Unit) {
    var editor by remember { mutableStateOf<String?>(null) }
    var editing by remember { mutableStateOf(false) }
    if (editing) MedicineEdit(editor) { editing = false }

    val s = rememberStored()
    val context = LocalContext.current
    val l = LocalLayout.current
    val reduced = LocalReducedMotion.current
    val scope = rememberCoroutineScope()
    var step by remember { mutableIntStateOf(0) }
    val pos = remember { Animatable(0f) }
    val pull = remember { Animatable(0f) }
    val hop = remember { Animatable(0f) }
    val squash = remember { Animatable(1f) }
    var width by remember { mutableIntStateOf(1) }
    var ground by remember { mutableFloatStateOf(0f) }
    var tried by remember { mutableStateOf(false) }
    val perms = rememberPermissions()
    val askNotify = notificationLauncher()
    val ready = perms.notify && perms.exact

    fun go(to: Int, sound: Boolean = true) {
        val n = to.coerceIn(0, LAST)
        if (n != step && sound) { Feels.haptic(Haptic.Tick); Feels.sound(Sound.Whoosh) }
        val moved = n != step
        step = n
        scope.launch { if (reduced) pos.snapTo(n.toFloat()) else pos.animateTo(n.toFloat(), spring(1f, 90f)) }
        scope.launch { pull.animateTo(0f, spring(1f, 500f)) }
        if (moved && !reduced) scope.launch {
            squash.animateTo(0.92f, tween(70))
            launch { squash.animateTo(1f, spring(0.5f, 400f)) }
            hop.animateTo(-30f, tween(190, easing = EaseOut))
            hop.animateTo(0f, spring(0.55f, 420f))
        }
    }

    val restore = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        runCatching {
            val b = readBackup(context.contentResolver.openInputStream(uri)!!.use { it.readBytes().decodeToString() })
            Repo.update { st -> st.copy(meds = sortMeds(b.meds), logs = b.logs, settings = if (b.routines.isNotEmpty()) st.settings.copy(routines = b.routines) else st.settings) }
        }.onSuccess { toast("Backup restored"); go(2) }.onFailure { toast("That file isn't a Tend backup") }
    }

    BackHandler(step > 0) { go(step - 1) }
    DisposableEffect(Unit) { onDispose { Chrome.welcomeNight = false } }
    LaunchedEffect(step) { Chrome.welcomeNight = step == LAST }

    val drag = rememberDraggableState { d ->
        val raw = pull.value - d / width
        val end = (raw < 0 && step == 0) || (raw > 0 && step == LAST)
        val next = if (end) pull.value - d / width * 0.3f else raw
        scope.launch { pull.snapTo(next.coerceIn(-1f, 1f)); if (!reduced) pos.snapTo(step + pull.value) }
    }

    val mood = when {
        step == 0 -> Mood.Hello
        step == 1 -> Mood.Idle
        step == 2 -> if (s.meds.isEmpty()) Mood.Adding else Mood.Done
        tried -> Mood.Taken
        ready -> Mood.Done
        else -> Mood.Nudge
    }

    val stage: @Composable (Modifier) -> Unit = { m ->
        BoxWithConstraints(m, contentAlignment = Alignment.BottomCenter) {
            val room = maxHeight
            val pip = (room * 0.86f).coerceIn(64.dp, if (step == LAST && room > 230.dp) 132.dp else 200.dp)
            val size by animateDpAsState(pip, if (reduced) snap() else spring(0.8f, 260f), label = "pip")
            Pip(
                mood,
                Modifier
                    .onGloballyPositioned { WelcomeStage.pip = it.boundsInRoot() }
                    .graphicsLayer {
                        translationY = hop.value * density
                        scaleX = 2f - squash.value
                        scaleY = squash.value
                        rotationZ = if (reduced) 0f else pull.value * -16f
                        transformOrigin = TransformOrigin(0.5f, 0.94f)
                    },
                size = size,
                poke = true,
            )
            if (room > 230.dp && l.mode != Mode.Land) AnimatedVisibility(
                step == LAST,
                Modifier.align(Alignment.TopCenter).padding(horizontal = 16.dp).padding(top = 8.dp),
                enter = if (reduced) fadeIn() else slideInVertically(spring(0.72f, 260f)) { -it * 2 } + fadeIn(tween(160)),
                exit = if (reduced) fadeOut() else slideOutVertically(tween(180)) { -it } + fadeOut(tween(140)),
            ) { Preview(tried) { tried = true; Feels.haptic(Haptic.Success); Feels.sound(Sound.Taken) } }
        }
    }

    val steps: @Composable (Modifier) -> Unit = { m ->
        AnimatedContent(
            step,
            m.fadeFoot().graphicsLayer {
                translationX = -pull.value * width * 0.4f
                alpha = 1f - (abs(pull.value) * 1.1f).coerceAtMost(0.8f)
            },
            transitionSpec = {
                val dir = if (targetState > initialState) 1 else -1
                (if (reduced) fadeIn(tween(160)) togetherWith fadeOut(tween(160))
                else fadeIn(tween(200, 60)) togetherWith (slideOutHorizontally(tween(200, easing = Drawer)) { -it / 5 * dir } + fadeOut(tween(130))))
                    .using(SizeTransform(clip = false) { _, _ -> if (reduced) snap() else spring(1f, 320f) })
            },
            contentAlignment = Alignment.TopStart,
            label = "welcome",
        ) { st ->
            CompositionLocalProvider(LocalPalette provides if (st == LAST) Dark else Light) {
                val p = LocalPalette.current
                Column(
                    Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 22.dp).padding(bottom = 12.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Rise(0) {
                        Line(
                            listOf("Hi, I’m Pip", "When do you eat?", "What do you take?", if (ready) "You’re all set" else "Want a nudge?")[st],
                            display(if (l.narrow) 28 else 32, 800, 1.1f, p.ink),
                            Modifier.semantics { heading() },
                        )
                    }
                    Rise(1) {
                        Txt(
                            listOf(
                                "I’ll help you take your medicines on time. Everything stays on this phone.",
                                "Doses can follow your meals and sleep. Move these to match your day.",
                                if (s.meds.isEmpty()) "Tablets, insulin, creams and more. Add one now or later." else "Add as many as you need. You can change them later.",
                                if (ready) "I’ll ring at each time, and once more if you miss it." else "I’ll ring at each time. Tap Taken up there to try it.",
                            )[st],
                            body(16, 400, 1.45f, p.soft).copy(lineBreak = LineBreak.Paragraph),
                        )
                    }
                    when (st) {
                        1 -> MealRows()
                        2 -> {
                            s.meds.forEachIndexed { i, m ->
                                Rise(2 + i) {
                                    Row(
                                        Modifier.fillMaxWidth().tap(sink = 0.98f, label = "Edit ${m.name}") { editor = m.id; editing = true }
                                            .background(p.milk, RoundedCornerShape(18.dp)).padding(10.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                                    ) {
                                        PillChip(m.look, m.form, tile = p.card)
                                        Column(Modifier.weight(1f)) {
                                            Line(m.name, body(16, 700, 1.25f, p.ink))
                                            Line("${medicineDose(m)} · ${shortSchedule(m.schedule).lowercase()}", body(13, 400, 1.35f, p.soft))
                                        }
                                        Icon(Ic.Edit, p.soft, size = 18.dp)
                                    }
                                }
                            }
                            Rise(2 + s.meds.size) {
                                Btn(
                                    if (s.meds.isEmpty()) "Add a medicine" else "Add another",
                                    Modifier.fillMaxWidth(),
                                    Kind.Soft,
                                    icon = Ic.Plus,
                                ) { editor = null; editing = true }
                            }
                        }
                        LAST -> {
                            Rise(2) {
                                Permission(Ic.Bell, "Notifications", if (perms.notify) "Allowed" else "To reach you", perms.notify) { askNotify() }
                            }
                            Rise(3) {
                                Permission(Ic.Alarm, "Exact alarms", if (perms.exact) "Allowed" else "To ring on time", perms.exact) { Permissions.exactAlarmSettings(context) }
                            }
                            if (Permissions.needsAutostart) Rise(4) {
                                Permission(Ic.Phone, "Run in the background", if (perms.battery) "Allowed" else "Needed on this phone", perms.battery) { Permissions.backgroundSettings(context) }
                            }
                        }
                    }
                }
            }
        }
    }

    val controls: @Composable () -> Unit = {
        val night = step == LAST
        CompositionLocalProvider(LocalPalette provides if (night) Dark else Light) {
            val p = LocalPalette.current
            val next: @Composable (Modifier) -> Unit = { m ->
                Btn(
                    when {
                        step == 0 -> "Let’s set up"
                        step == 1 -> "That’s my day"
                        step == 2 -> if (s.meds.isEmpty()) "Add later" else "Continue"
                        perms.notify -> "Open Tend"
                        else -> "Turn on reminders"
                    },
                    m,
                    trailing = if (step < LAST) Ic.Next else null,
                ) {
                    if (step < LAST) go(step + 1) else if (perms.notify) finish() else askNotify()
                }
            }
            val other: @Composable (Modifier) -> Unit = { m ->
                Box(
                    m.heightIn(min = 44.dp).tap {
                        when (step) {
                            0 -> restore.launch(arrayOf("application/json", "text/plain", "application/octet-stream"))
                            LAST -> if (perms.notify) go(step - 1) else finish()
                            else -> go(step - 1)
                        }
                    },
                    contentAlignment = Alignment.Center,
                ) { Line(when { step == 0 -> "I have a backup"; step == LAST && !perms.notify -> "Not now"; else -> "Back" }, display(15, 700, 1.2f, p.soft)) }
            }
            val pad = Modifier.fillMaxWidth().padding(horizontal = 22.dp).padding(top = 4.dp, bottom = 10.dp)
            if (l.mode == Mode.Land || !l.phone) Row(pad, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                other(Modifier.weight(1f))
                next(Modifier.weight(2f))
            } else Column(pad, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                next(Modifier.fillMaxWidth())
                other(Modifier.fillMaxWidth())
            }
        }
    }

    val progress: @Composable () -> Unit = {
        val p = if (step == LAST) Dark else Light
        Row(
            Modifier.fillMaxWidth().padding(horizontal = 22.dp).padding(top = 18.dp, bottom = 16.dp)
                .semantics(mergeDescendants = true) { contentDescription = "Step ${step + 1} of ${LAST + 1}"; liveRegion = LiveRegionMode.Polite },
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            repeat(LAST + 1) { i ->
                Box(Modifier.weight(1f).height(4.dp).background(p.line, CircleShape)) {
                    Box(
                        Modifier.fillMaxSize().graphicsLayer {
                            scaleX = (pos.value - i + 1f).coerceIn(0f, 1f)
                            transformOrigin = TransformOrigin(0f, 0.5f)
                        }.background(p.pip, CircleShape),
                    )
                }
            }
        }
    }

    val sky = rememberLayerBackdrop()
    val shape = RoundedCornerShape(38.dp)
    val card = Modifier.glass(shape, blur = 22.dp, bend = 24.dp, shade = 0.16f) { lerp(Light.card, Dark.card, (pos.value - 2f).coerceIn(0f, 1f)).copy(alpha = 0.84f) }.clip(shape)

    CompositionLocalProvider(LocalGlass provides sky) {
    Box(
        Modifier.fillMaxSize().onSizeChanged { width = it.width.coerceAtLeast(1) }
            .draggable(drag, Orientation.Horizontal, onDragStopped = { v ->
                val far = pull.value - v / width * 0.15f
                go(if (far > 0.24f) step + 1 else if (far < -0.24f) step - 1 else step)
            }),
    ) {
        Canvas(Modifier.fillMaxSize().layerBackdrop(sky)) { sky(pos.value, if (ground > 0f) ground else size.height * 0.5f, if (l.mode == Mode.Land) size.width * 0.4f else size.width) }
        val sides = WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal)
        val topInset = WindowInsets.safeDrawing.only(WindowInsetsSides.Top)
        val bottomInset = WindowInsets.safeDrawing.only(WindowInsetsSides.Bottom)
        val nav = bottomInset.asPaddingValues().calculateBottomPadding()
        if (l.mode == Mode.Land) Row(Modifier.fillMaxSize()) {
            stage(Modifier.weight(0.4f).fillMaxHeight().windowInsetsPadding(sides.only(WindowInsetsSides.Left)).padding(bottom = 36.dp).onGloballyPositioned { ground = it.boundsInRoot().bottom })
            Column(
                Modifier.weight(0.6f).fillMaxHeight().windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Right + WindowInsetsSides.Vertical)).padding(8.dp).then(card),
            ) {
                progress()
                steps(Modifier.weight(1f).fillMaxWidth())
                controls()
            }
        } else Column(Modifier.fillMaxSize().windowInsetsPadding(sides), horizontalAlignment = Alignment.CenterHorizontally) {
            stage(Modifier.fillMaxWidth().weight(1f).windowInsetsPadding(topInset).heightIn(min = 110.dp))
            Spacer(Modifier.height(10.dp))
            Column(
                Modifier
                    .then(if (l.phone) Modifier.fillMaxWidth().padding(horizontal = 8.dp).padding(bottom = if (nav > 32.dp) nav + 8.dp else 8.dp) else Modifier.windowInsetsPadding(bottomInset).padding(bottom = 32.dp).widthIn(max = 520.dp).fillMaxWidth())
                    .heightIn(max = (l.heightDp - if (l.heightDp < 640) 128 else 190).dp)
                    .onGloballyPositioned { ground = it.positionInRoot().y }
                    .then(card)
                    .padding(bottom = 6.dp),
            ) {
                progress()
                steps(Modifier.weight(1f, fill = false).fillMaxWidth())
                controls()
            }
        }
    }
    }
}

@Composable
private fun MealRows() {
    val p = LocalPalette.current
    val s = rememberStored()
    val routines = s.settings.routines
    ROUTINE_ORDER.forEachIndexed { i, r ->
        val routine = routines.find { it.id == r } ?: co.ashwin.tend.core.DEFAULT_ROUTINES.first { it.id == r }
        Rise(2 + i) {
            Row(
                Modifier.fillMaxWidth().background(p.milk, RoundedCornerShape(16.dp)).padding(start = 12.dp, end = 5.dp, top = 5.dp, bottom = 5.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                SceneIcon(ROUTINE_SCENE.getValue(r))
                Line(ROUTINE_NAME.getValue(r), body(16, 600, 1.3f, p.ink), Modifier.weight(1f))
                TimeField("${ROUTINE_NAME.getValue(r)} time", routine.weekday, { v ->
                    Feels.haptic(Haptic.Tick)
                    Repo.settings { st ->
                        st.copy(routines = ROUTINE_ORDER.map { id ->
                            val cur = st.routines.find { it.id == id } ?: co.ashwin.tend.core.DEFAULT_ROUTINES.first { it.id == id }
                            if (id == r) cur.copy(weekday = v) else cur
                        })
                    }
                }, tone = p.card)
            }
        }
    }
}

@Composable
private fun Preview(done: Boolean, onTaken: () -> Unit) {
    val s = rememberStored()
    val m = s.meds.firstOrNull { !it.isArchived }
    val what = m?.let { "${it.name}, ${medicineDose(it)}" } ?: "Vitamin D3, 1 capsule"
    val ink = Dark.ink
    Column(
        Modifier.widthIn(max = 420.dp).fillMaxWidth().background(Dark.night2, RoundedCornerShape(24.dp)).padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Box(Modifier.size(40.dp).background(Light.sun, CircleShape), contentAlignment = Alignment.Center) {
                Pip(Mood.Idle, size = 30.dp, palette = Light, animate = false)
            }
            Column(Modifier.weight(1f)) {
                Line("Morning medicines", body(15, 700, 1.3f, ink))
                Line(what, body(14, 400, 1.35f, Dark.soft))
            }
            Line("now", body(12, 500, 1.3f, Dark.soft))
        }
        AnimatedContent(done, transitionSpec = { fadeIn(tween(200)) togetherWith fadeOut(tween(120)) }, label = "try") { d ->
            if (d) Row(Modifier.heightIn(min = 44.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Icon(Ic.Check, Dark.pipInk, size = 20.dp, stroke = 2.6f)
                Line("Just like that", body(15, 600, 1.3f, Dark.pipInk))
            } else Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Btn("Taken", Modifier.weight(1f), small = true, background = Dark.pipWash, foreground = Dark.pipInk, label = "Try Taken") { onTaken() }
                Btn("Snooze", Modifier.weight(1f), small = true, background = Dark.card, foreground = ink, label = "Try Snooze") { onTaken() }
            }
        }
    }
}

@Composable
private fun Permission(icon: Ic, title: String, hint: String, done: Boolean, onClick: () -> Unit) {
    val p = LocalPalette.current
    val tile by animateColorAsState(if (done) p.pip else p.card, tween(240), label = "perm")
    Row(
        Modifier.fillMaxWidth().background(p.milk, RoundedCornerShape(18.dp)).padding(10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(Modifier.size(40.dp).background(tile, RoundedCornerShape(13.dp)), contentAlignment = Alignment.Center) {
            Icon(if (done) Ic.Check else icon, if (done) p.onPip else p.ink, size = 20.dp)
        }
        Column(Modifier.weight(1f)) {
            Line(title, body(16, 700, 1.25f, p.ink))
            Line(hint, body(13, 400, 1.35f, p.soft))
        }
        if (!done) Btn("Allow", small = true, background = p.card, foreground = p.ink, label = "Allow $title") { onClick() }
    }
}
