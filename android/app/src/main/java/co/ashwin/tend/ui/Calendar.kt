package co.ashwin.tend.ui

import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import co.ashwin.tend.core.addDays
import co.ashwin.tend.core.dayKey
import co.ashwin.tend.core.fmtDay
import co.ashwin.tend.core.monthPeriod
import co.ashwin.tend.core.parseDay
import co.ashwin.tend.core.weekday
import co.ashwin.tend.feel.Feels
import co.ashwin.tend.feel.Haptic
import java.time.temporal.ChronoUnit

@Composable
fun MonthGrid(first: String, day: @Composable (String) -> Unit) {
    val p = LocalPalette.current
    val lead = (weekday(first) + 6) % 7
    val length = parseDay(first).lengthOfMonth()
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Row(Modifier.fillMaxWidth().semantics { hideFromAccessibility() }) {
            listOf("M", "T", "W", "T", "F", "S", "S").forEach {
                Txt(it, body(12, 600, 1.2f, p.soft).copy(textAlign = TextAlign.Center), Modifier.weight(1f).padding(bottom = 4.dp))
            }
        }
        (0 until (lead + length + 6) / 7).forEach { week ->
            Row(Modifier.fillMaxWidth()) {
                (0 until 7).forEach { i ->
                    val n = week * 7 + i - lead
                    Box(Modifier.weight(1f).heightIn(min = 44.dp), contentAlignment = Alignment.Center) {
                        if (n in 0 until length) day(addDays(first, n))
                    }
                }
            }
        }
    }
}

@Composable
fun MonthNav(title: String, canNext: Boolean, onPrev: () -> Unit, onNext: () -> Unit, canPrev: Boolean = true, unit: String = "month") {
    val p = LocalPalette.current
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.alpha(if (canPrev) 1f else 0f)) {
            if (canPrev) IconBtn(Ic.Back, "Earlier $unit", tone = null, onClick = onPrev) else Box(Modifier.size(46.dp))
        }
        Crossfade(title, Modifier.weight(1f).semantics { liveRegion = LiveRegionMode.Polite }, tween(200), label = "title") {
            Txt(it, body(17, 700, 1.3f, p.ink).copy(textAlign = TextAlign.Center), Modifier.fillMaxWidth())
        }
        if (canNext) IconBtn(Ic.Next, "Later $unit", tone = null, onClick = onNext) else Box(Modifier.size(46.dp))
    }
}

@Composable
fun CalendarSheet(open: Boolean, onClose: () -> Unit, label: String, value: String, min: String? = null, max: String? = null, onPick: (String) -> Unit) {
    val p = LocalPalette.current
    val today = dayKey()
    var draft by remember(open, value) { mutableStateOf(value) }
    var back by remember(open) {
        mutableIntStateOf(ChronoUnit.MONTHS.between(parseDay(value).withDayOfMonth(1), parseDay(today).withDayOfMonth(1)).toInt())
    }
    val month = monthPeriod(back, today)
    Sheet(
        open = open,
        onClose = onClose,
        label = label,
        header = { Txt(label, display(22, 800, 1.15f, p.ink), Modifier.padding(top = 4.dp, bottom = 4.dp)) },
        footer = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Btn("Cancel", Modifier.weight(1f), Kind.Soft) { onClose() }
                Btn("Choose", Modifier.weight(1f), label = "Choose ${fmtDay(draft, "d MMMM yyyy")}") { onPick(draft); onClose() }
            }
        },
    ) {
        MonthNav(
            fmtDay(month.from, "MMMM yyyy"),
            canNext = max == null || month.to < max,
            canPrev = min == null || month.from > min,
            onPrev = { back += 1 },
            onNext = { back -= 1 },
        )
        MonthGrid(month.from) { d ->
            val on = d == draft
            val ok = (min == null || d >= min) && (max == null || d <= max)
            Box(
                Modifier
                    .size(44.dp)
                    .alpha(if (ok) 1f else 0.35f)
                    .tap(enabled = ok) { Feels.haptic(Haptic.Tick); draft = d }
                    .semantics { selected = on; contentDescription = fmtDay(d, "EEEE, d MMMM") }
                    .background(if (on) p.pipDeep else Color.Transparent, CircleShape)
                    .then(if (d == today && !on) Modifier.border(1.5.dp, p.pip, CircleShape) else Modifier),
                contentAlignment = Alignment.Center,
            ) { Txt(fmtDay(d, "d"), body(16, if (on || d == today) 700 else 500, 1.2f, if (on) p.onPip else p.ink)) }
        }
    }
}
