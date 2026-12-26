package co.ashwin.tend.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay

private fun shape(d: String?): Path? = d?.let { PathParser().parsePathString(it).toPath() }

enum class Ic(line: String? = null, soft: String? = null, half: String? = null, solid: String? = null, val width: Float = 2f) {
    Today(line = "M7.1 13.7a5 5 0 1 1 9.9.7 M12 3v2.2 M4.6 6.3l1.5 1.5 M19.4 6.3l-1.5 1.5 M2.8 18.7c3.1-2.5 6.3-2.3 9.2-1.1s6 1.4 9.2-.8", soft = "M7 14.6a5 5 0 1 1 10 .6c-2.3.8-4 .3-5.8-.3-1.5-.5-2.9-.7-4.2-.3z"),
    TodayOn(line = "M12 2.7v2 M4.3 6l1.4 1.4 M19.7 6l-1.4 1.4", solid = "M6.3 14.5a5.8 5.8 0 1 1 11.4.7c-2.1.5-3.8 0-5.5-.7-2-.8-3.9-.9-5.9 0z M2.8 18.4c3.1-2.5 6.3-2.3 9.2-1.1s6 1.4 9.2-.8V18.6a2.6 2.6 0 0 1-2.6 2.6H5.4a2.6 2.6 0 0 1-2.6-2.6z"),
    Meds(line = "M5.77,9.65A4.4 4.4 0 0 1 13.54,5.52L18.23,14.35A4.4 4.4 0 0 1 10.46,18.48Z M8.12,14.07L15.88,9.93", soft = "M8.12,14.07L15.88,9.93L18.23,14.35A4.4 4.4 0 0 1 10.46,18.48Z"),
    MedsOn(half = "M5.06,10.03A5.2 5.2 0 0 1 14.24,5.14L18.94,13.97A5.2 5.2 0 0 1 9.76,18.86Z", solid = "M7.41,14.44L16.59,9.56L18.94,13.97A5.2 5.2 0 0 1 9.76,18.86Z"),
    History(line = "M5 18.5v-4 M12 18.5v-13 M19 18.5V11", width = 4.2f),
    HistoryOn(line = "M5 18.5v-4 M12 18.5v-13 M19 18.5V11", width = 5f),
    You(line = "M8 8a4 4 0 1 0 8 0a4 4 0 1 0 -8 0 M4.5 20c.9-3.9 3.8-5.7 7.5-5.7s6.6 1.8 7.5 5.7", soft = "M4.5 20c.9-3.9 3.8-5.7 7.5-5.7s6.6 1.8 7.5 5.7z"),
    YouOn(solid = "M7.2 7.6a4.8 4.8 0 1 0 9.6 0a4.8 4.8 0 1 0 -9.6 0z M3.7 19.6c.8-4.3 4.1-6.2 8.3-6.2s7.5 1.9 8.3 6.2c.2.9-.5 1.6-1.4 1.6H5.1c-.9 0-1.6-.7-1.4-1.6z"),
    Plus(line = "M12 5.5v13 M5.5 12h13", width = 2.6f),
    Check(line = "M5.6 12.8c1.7 1 3 2.3 4 4.1 2-4.2 4.8-7.6 8.8-10.3", width = 3.4f),
    Close(line = "M6.8 6.8l10.4 10.4 M17.2 6.8L6.8 17.2", width = 2.6f),
    More(solid = "M3.8 12a1.8 1.8 0 1 0 3.6 0a1.8 1.8 0 1 0 -3.6 0z M10.2 12a1.8 1.8 0 1 0 3.6 0a1.8 1.8 0 1 0 -3.6 0z M16.6 12a1.8 1.8 0 1 0 3.6 0a1.8 1.8 0 1 0 -3.6 0z"),
    Back(line = "M14.8 5.5L8.3 12l6.5 6.5", width = 2.6f),
    Next(line = "M9.2 5.5l6.5 6.5-6.5 6.5", width = 2.6f),
    Down(line = "M5.5 9.2l6.5 6.5 6.5-6.5", width = 2.6f),
    Snooze(line = "M20 14.6A8.3 8.3 0 1 1 10 4.3a6.7 6.7 0 0 0 10 10.3z M15.2 4h4.3l-4.3 5h4.3", soft = "M20 14.6A8.3 8.3 0 1 1 10 4.3a6.7 6.7 0 0 0 10 10.3z"),
    Clock(line = "M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0z M12 7.3V12l3 2", soft = "M3.5 12a8.5 8.5 0 0 0 17 0z"),
    Logtime(line = "M4.3 8.5a8.5 8.5 0 1 1-.7 4.7 M3.8 4.3v4.4h4.4 M12 7.6V12l2.9 1.9", soft = "M3.5 12a8.5 8.5 0 0 0 17 0z"),
    Skip(line = "M4 14.5c1.2-5 4.3-7.5 8-7.5 3.3 0 6 1.9 7.5 5.5 M20.3 7.6l-.6 5.2-5-1.3 M9.4 17.4a2.6 2.6 0 1 0 5.2 0a2.6 2.6 0 1 0 -5.2 0z", soft = "M9.4 17.4a2.6 2.6 0 1 0 5.2 0a2.6 2.6 0 1 0 -5.2 0z"),
    Bell(line = "M5 17c1.3-1.5 1.6-3.3 1.6-6a5.4 5.4 0 0 1 10.8 0c0 2.7.3 4.5 1.6 6z M10 20.3c1.1.9 2.9.9 4 0", soft = "M5 17c1.3-1.5 1.6-3.3 1.6-6a5.4 5.4 0 0 1 10.8 0c0 2.7.3 4.5 1.6 6z"),
    Alarm(line = "M4.5 13a7.5 7.5 0 1 0 15 0a7.5 7.5 0 1 0 -15 0z M12 9v4l2.6 1.7 M3 6.2L5.9 3.7 M21 6.2l-2.9-2.5", soft = "M4.5 13a7.5 7.5 0 0 0 15 0z"),
    Share(line = "M12 14.5V3.8 M8.2 7.3L12 3.5l3.8 3.8 M8 10.8H7a2 2 0 0 0-2 2V17a3.5 3.5 0 0 0 3.5 3.5h7A3.5 3.5 0 0 0 19 17v-4.2a2 2 0 0 0-2-2h-1", soft = "M5 12.5h14V17a3.5 3.5 0 0 1-3.5 3.5h-7A3.5 3.5 0 0 1 5 17z"),
    Download(line = "M12 3.8V14 M8 10.3l4 4 4-4 M4 15v1.7a3.8 3.8 0 0 0 3.8 3.8h8.4a3.8 3.8 0 0 0 3.8-3.8V15", soft = "M4 14.5h16v2.2a3.8 3.8 0 0 1-3.8 3.8H7.8A3.8 3.8 0 0 1 4 16.7z"),
    Upload(line = "M12 14.3V4 M8 7.7l4-4 4 4 M4 15v1.7a3.8 3.8 0 0 0 3.8 3.8h8.4a3.8 3.8 0 0 0 3.8-3.8V15", soft = "M4 14.5h16v2.2a3.8 3.8 0 0 1-3.8 3.8H7.8A3.8 3.8 0 0 1 4 16.7z"),
    Calendar(line = "M8 5.3h8a4 4 0 0 1 4 4v7a4 4 0 0 1 -4 4h-8a4 4 0 0 1 -4 -4v-7a4 4 0 0 1 4 -4z M4 10.5h16 M8.3 3.3v3.5 M15.7 3.3v3.5", soft = "M4 10.5h16v5.8a4 4 0 0 1-4 4H8a4 4 0 0 1-4-4z"),
    Sound(line = "M4 10.3v3.4a1.5 1.5 0 0 0 1.5 1.5H8l3.7 3a.8.8 0 0 0 1.3-.6V6.4a.8.8 0 0 0-1.3-.6L8 8.8H5.5A1.5 1.5 0 0 0 4 10.3z M16.3 9.3a3.8 3.8 0 0 1 0 5.4 M18.9 6.7a7.5 7.5 0 0 1 0 10.6", soft = "M4 10.3v3.4a1.5 1.5 0 0 0 1.5 1.5H8l3.7 3a.8.8 0 0 0 1.3-.6V6.4a.8.8 0 0 0-1.3-.6L8 8.8H5.5A1.5 1.5 0 0 0 4 10.3z"),
    Mute(line = "M4 10.3v3.4a1.5 1.5 0 0 0 1.5 1.5H8l3.7 3a.8.8 0 0 0 1.3-.6V6.4a.8.8 0 0 0-1.3-.6L8 8.8H5.5A1.5 1.5 0 0 0 4 10.3z M16.8 9.8l4.4 4.4 M21.2 9.8l-4.4 4.4", soft = "M4 10.3v3.4a1.5 1.5 0 0 0 1.5 1.5H8l3.7 3a.8.8 0 0 0 1.3-.6V6.4a.8.8 0 0 0-1.3-.6L8 8.8H5.5A1.5 1.5 0 0 0 4 10.3z"),
    Edit(line = "M4.3 19.7l1-4.3L15.6 5.1a2.33 2.33 0 0 1 3.3 3.3L8.6 18.7z M13.4 7.3l3.3 3.3", soft = "M4.3 19.7l1-4.3L15.6 5.1a2.33 2.33 0 0 1 3.3 3.3L8.6 18.7z"),
    Archive(line = "M5.8 4.5h12.4a2 2 0 0 1 2 2v1a2 2 0 0 1 -2 2h-12.4a2 2 0 0 1 -2 -2v-1a2 2 0 0 1 2 -2z M5.2 9.5v7A3.5 3.5 0 0 0 8.7 20h6.6a3.5 3.5 0 0 0 3.5-3.5v-7 M10 13.5h4", soft = "M5.2 9.5h13.6v7a3.5 3.5 0 0 1-3.5 3.5H8.7a3.5 3.5 0 0 1-3.5-3.5z"),
    Trash(line = "M4.5 7.5h15 M6 7.5l.8 10a3 3 0 0 0 3 2.8h4.4a3 3 0 0 0 3-2.8l.8-10 M9.3 7.3V6a2 2 0 0 1 2-2h1.4a2 2 0 0 1 2 2v1.3", soft = "M6 7.5h12l-.8 10a3 3 0 0 1-3 2.8H9.8a3 3 0 0 1-3-2.8z"),
    Lock(line = "M8.8 10.5h6.4a4 4 0 0 1 4 4v2a4 4 0 0 1 -4 4h-6.4a4 4 0 0 1 -4 -4v-2a4 4 0 0 1 4 -4z M8 10.3V8a4 4 0 0 1 8 0v2.3", soft = "M8.8 10.5h6.4a4 4 0 0 1 4 4v2a4 4 0 0 1 -4 4h-6.4a4 4 0 0 1 -4 -4v-2a4 4 0 0 1 4 -4z"),
    Globe(line = "M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0z M3.5 12h17 M12 3.5c2.6 2.5 3.7 5.4 3.7 8.5s-1.1 6-3.7 8.5c-2.6-2.5-3.7-5.4-3.7-8.5s1.1-6 3.7-8.5z", soft = "M3.5 12a8.5 8.5 0 0 0 17 0z"),
    Copy(line = "M12.1 8.5h4.3a3.6 3.6 0 0 1 3.6 3.6v4.3a3.6 3.6 0 0 1 -3.6 3.6h-4.3a3.6 3.6 0 0 1 -3.6 -3.6v-4.3a3.6 3.6 0 0 1 3.6 -3.6z M5.3 15.3A2.6 2.6 0 0 1 4 13V7.6A3.6 3.6 0 0 1 7.6 4H13a2.6 2.6 0 0 1 2.3 1.3", soft = "M12.1 8.5h4.3a3.6 3.6 0 0 1 3.6 3.6v4.3a3.6 3.6 0 0 1 -3.6 3.6h-4.3a3.6 3.6 0 0 1 -3.6 -3.6v-4.3a3.6 3.6 0 0 1 3.6 -3.6z"),
    Card(line = "M8.8 4.7h6.4a3.8 3.8 0 0 1 3.8 3.8v8.5a3.8 3.8 0 0 1 -3.8 3.8h-6.4a3.8 3.8 0 0 1 -3.8 -3.8v-8.5a3.8 3.8 0 0 1 3.8 -3.8z M10.6 3h2.8a1.6 1.6 0 0 1 1.6 1.6v0.4a1.6 1.6 0 0 1 -1.6 1.6h-2.8a1.6 1.6 0 0 1 -1.6 -1.6v-0.4a1.6 1.6 0 0 1 1.6 -1.6z M9 11.5h6 M9 15.5h3.5", soft = "M5 11h14v6a3.8 3.8 0 0 1-3.8 3.8H8.8A3.8 3.8 0 0 1 5 17z"),
    List(line = "M3.9 7l1.5 1.5L8.3 5.3 M3.9 16l1.5 1.5 2.9-3.2 M12 7h8 M12 16h8"),
    Filter(line = "M4.5 7.5h15 M7.5 12.5h9 M10.5 17.5h3", width = 2.4f),
    Camera(line = "M4 10a3 3 0 0 1 3-3h1.1l1.2-1.9A2.3 2.3 0 0 1 11.2 4h1.6a2.3 2.3 0 0 1 1.9 1.1L15.9 7H17a3 3 0 0 1 3 3v6.3a3.7 3.7 0 0 1-3.7 3.7H7.7A3.7 3.7 0 0 1 4 16.3z M8.4 13.3a3.6 3.6 0 1 0 7.2 0a3.6 3.6 0 1 0 -7.2 0z", soft = "M8.4 13.3a3.6 3.6 0 1 0 7.2 0a3.6 3.6 0 1 0 -7.2 0z"),
    Photo(line = "M8.2 4h7.6a4.2 4.2 0 0 1 4.2 4.2v7.6a4.2 4.2 0 0 1 -4.2 4.2h-7.6a4.2 4.2 0 0 1 -4.2 -4.2v-7.6a4.2 4.2 0 0 1 4.2 -4.2z M4.3 16.3l3.6-3.6a1.8 1.8 0 0 1 2.5 0L17 19.3", soft = "M4.3 16.3l3.6-3.6a1.8 1.8 0 0 1 2.5 0L17 19.3A4.2 4.2 0 0 1 15.8 20H8.2a4.2 4.2 0 0 1-3.9-3.7z", solid = "M13.7 8.8a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0z"),
    Scan(line = "M4 8.2V7.5A3.5 3.5 0 0 1 7.5 4h.7 M15.8 4h.7A3.5 3.5 0 0 1 20 7.5v.7 M20 15.8v.7a3.5 3.5 0 0 1-3.5 3.5h-.7 M8.2 20h-.7A3.5 3.5 0 0 1 4 16.5v-.7 M8.3 9.8h7.4 M8.3 14.2h4.7"),
    Moon(line = "M20 14.6A8.3 8.3 0 1 1 10 4.3a6.7 6.7 0 0 0 10 10.3z", soft = "M20 14.6A8.3 8.3 0 1 1 10 4.3a6.7 6.7 0 0 0 10 10.3z"),
    Phone(line = "M9.5 3h5a3.5 3.5 0 0 1 3.5 3.5v11a3.5 3.5 0 0 1 -3.5 3.5h-5a3.5 3.5 0 0 1 -3.5 -3.5v-11a3.5 3.5 0 0 1 3.5 -3.5z M10.7 17.5h2.6", soft = "M6 12.5h12v5a3.5 3.5 0 0 1-3.5 3.5h-5A3.5 3.5 0 0 1 6 17.5z"),
    Box(line = "M10.8 3.7a2.5 2.5 0 0 1 2.4 0l5.5 3A2.5 2.5 0 0 1 20 8.9v6.2a2.5 2.5 0 0 1-1.3 2.2l-5.5 3a2.5 2.5 0 0 1-2.4 0l-5.5-3A2.5 2.5 0 0 1 4 15.1V8.9a2.5 2.5 0 0 1 1.3-2.2z M4.5 7.9L12 12l7.5-4.1 M12 12v8.5", soft = "M4 8.3l8 4.2v8.7l-6.7-3.6A2.5 2.5 0 0 1 4 15.4z"),
    Theme(line = "M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0z", solid = "M12 3.5a8.5 8.5 0 0 1 0 17z"),
    Home(line = "M3.5 11.3l6.7-6a2.7 2.7 0 0 1 3.6 0l6.7 6 M5.3 10v7.2a3.3 3.3 0 0 0 3.3 3.3h6.8a3.3 3.3 0 0 0 3.3-3.3V10 M10 20.3v-3.8a2 2 0 0 1 4 0v3.8", soft = "M5 11h14v6.2a3.3 3.3 0 0 1-3.3 3.3H8.3A3.3 3.3 0 0 1 5 17.2z"),
    Meals(line = "M4 11.5h16a8 8 0 0 1-16 0z M9 20.5h6 M9.5 8c-1-1.3 1-2.2 0-3.8 M14.5 8c-1-1.3 1-2.2 0-3.8", soft = "M4 11.5h16a8 8 0 0 1-16 0z"),
    Minus(line = "M6 12h12", width = 3f),
    Text(line = "M5 7h14 M5 12h10 M5 17h12"),
    Refill(line = "M6.4,9.99A4 4 0 0 1 13.47,6.24L17.6,14.01A4 4 0 0 1 10.53,17.76Z M8.47,13.88L15.53,10.12 M18.5 3v5 M16 5.5h5", soft = "M8.47,13.88L15.53,10.12L17.6,14.01A4 4 0 0 1 10.53,17.76Z"),
    Undo(line = "M9 5L4.5 9.5 9 14 M5 9.5h9a5.2 5.2 0 0 1 0 10.4H11");

    val line by lazy { shape(line) }
    val soft by lazy { shape(soft) }
    val half by lazy { shape(half) }
    val solid by lazy { shape(solid) }
}

@Composable
fun Icon(icon: Ic, color: Color, modifier: Modifier = Modifier, size: Dp = 24.dp) {
    Canvas(modifier.size(size)) {
        scale(this.size.minDimension / 24f, pivot = Offset.Zero) {
            icon.soft?.let { drawPath(it, color, alpha = 0.22f) }
            icon.half?.let { drawPath(it, color, alpha = 0.45f) }
            icon.solid?.let { drawPath(it, color) }
            icon.line?.let { drawPath(it, color, style = Stroke(icon.width, cap = StrokeCap.Round, join = StrokeJoin.Round)) }
        }
    }
}

private val checkPath by lazy {
    Path().apply {
        moveTo(6.6f, 12.7f)
        cubicTo(8.2f, 13.6f, 9.4f, 14.8f, 10.3f, 16.4f)
        cubicTo(12f, 13f, 14.3f, 10.1f, 17.6f, 7.9f)
    }
}

private val checkMeasure by lazy { PathMeasure().apply { setPath(checkPath, false) } }

private val coatPath by lazy {
    Path().apply {
        moveTo(0f, 14.9f)
        lineTo(24f, 9.1f)
        lineTo(24f, 24f)
        lineTo(0f, 24f)
        close()
    }
}

private val roundPath by lazy { Path().apply { addOval(androidx.compose.ui.geometry.Rect(0f, 0f, 24f, 24f)) } }

private fun DrawScope.drawCheck(color: Color, width: Float, drawn: Float = 1f) {
    if (drawn <= 0f) return
    val part = if (drawn >= 1f) checkPath else Path().also { checkMeasure.getSegment(0f, checkMeasure.length * drawn, it, true) }
    drawPath(part, color, style = Stroke(width, cap = StrokeCap.Round, join = StrokeJoin.Round))
}

@Composable
fun Tick(on: Boolean = true, modifier: Modifier = Modifier, size: Dp = 28.dp, skipped: Boolean = false, wait: Int = 60) {
    val p = LocalPalette.current
    val reduced = LocalReducedMotion.current
    val fill by animateFloatAsState(if (on) 1f else 0f, if (reduced) tween(150) else spring(0.75f, 340f), label = "tick")
    val drawn = remember { Animatable(0f) }
    LaunchedEffect(on) {
        if (!on || reduced) drawn.snapTo(if (on) 1f else 0f)
        else {
            delay(wait.toLong())
            drawn.animateTo(1f, tween(320, easing = CubicBezierEasing(0.3f, 0.7f, 0.2f, 1f)))
        }
    }
    Canvas(modifier.size(size).semantics { hideFromAccessibility() }) {
        scale(this.size.minDimension / 24f, pivot = Offset.Zero) {
            val a = fill.coerceIn(0f, 1f)
            drawCircle(p.lineStrong, 11.1f, Offset(12f, 12f), alpha = 1f - a, style = Stroke(1.8f))
            scale(0.4f + 0.6f * fill, Offset(12f, 12f)) {
                drawCircle(if (skipped) p.line else p.pip, 12f, Offset(12f, 12f), alpha = a)
                if (!skipped && !p.dark) clipPath(roundPath) { drawPath(coatPath, p.pipDeep, alpha = 0.9f * a) }
            }
            if (skipped) {
                if (drawn.value > 0f) drawLine(p.soft, Offset(8f, 12f), Offset(8f + 8f * drawn.value, 12f), 3f, StrokeCap.Round)
            } else drawCheck(p.onPip, 3f, drawn.value)
        }
    }
}

@Composable
fun ButtonTick(disc: Color, ink: Color, size: Dp = 23.dp) {
    Canvas(Modifier.size(size).semantics { hideFromAccessibility() }) {
        scale(this.size.minDimension / 24f, pivot = Offset.Zero) {
            drawCircle(disc, 12f, Offset(12f, 12f))
            drawCheck(ink, 3f)
        }
    }
}
