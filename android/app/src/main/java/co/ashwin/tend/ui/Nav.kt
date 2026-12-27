package co.ashwin.tend.ui

import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

enum class Tab(val label: String, val icon: Ic, val lit: Ic) {
    Today("Today", Ic.Today, Ic.TodayOn),
    Medicines("Medicines", Ic.Meds, Ic.MedsOn),
    History("History", Ic.History, Ic.HistoryOn),
    You("You", Ic.You, Ic.YouOn),
}

sealed interface Route {
    val tab: Tab

    data object Today : Route { override val tab = Tab.Today }
    data object Medicines : Route { override val tab = Tab.Medicines }
    data class Medicine(val id: String) : Route { override val tab = Tab.Medicines }
    data object History : Route { override val tab = Tab.History }
    data class Day(val date: String) : Route { override val tab = Tab.History }
    data object You : Route { override val tab = Tab.You }
    data object MealTimes : Route { override val tab = Tab.You }
}

/** Things that open over the page: the dose sheet and the medicine editor. */
sealed interface Over {
    data class Dose(val due: String) : Over
    data class Editor(val id: String?) : Over
}

/**
 * A small navigation stack. Pushes slide over, pops slide away, tab switches glide and cross-fade.
 * Each tab keeps its own stack, as a native bottom bar does.
 */
object Nav {
    private val stacks = Tab.entries.associateWith { mutableStateListOf<Route>(root(it)) }
    var tab by mutableStateOf(Tab.Today)
        private set
    var over by mutableStateOf<Over?>(null)
        private set

    private fun root(t: Tab): Route = when (t) {
        Tab.Today -> Route.Today
        Tab.Medicines -> Route.Medicines
        Tab.History -> Route.History
        Tab.You -> Route.You
    }

    val stack get() = stacks.getValue(tab)
    val current: Route get() = stack.last()
    val canPop get() = stack.size > 1 || tab != Tab.Today

    val beneath: Route? get() = stack.getOrNull(stack.lastIndex - 1) ?: if (tab != Tab.Today) stacks.getValue(Tab.Today).last() else null

    fun depth(r: Route) = if (r == root(r.tab)) 0 else 1

    fun go(t: Tab) {
        if (t == tab) {
            // A second tap on the current tab goes back to its root.
            while (stack.size > 1) stack.removeAt(stack.lastIndex)
            return
        }
        tab = t
    }

    fun push(r: Route) {
        tab = r.tab
        if (stack.last() != r) stack += r
    }

    fun replace(r: Route) {
        stack[stack.lastIndex] = r
    }

    fun pop(): Boolean {
        if (stack.size > 1) {
            stack.removeAt(stack.lastIndex)
            return true
        }
        if (tab != Tab.Today) {
            tab = Tab.Today
            return true
        }
        return false
    }

    fun open(o: Over) { over = o }
    fun closeOver() { over = null }

    /** tend://today, tend://dose/next, tend://dose/2026-10-19T08:00, tend://medicine/new, tend://medicine/{id}, tend://history */
    fun deepLink(uri: Uri?) {
        uri ?: return
        val parts = listOfNotNull(uri.host) + uri.pathSegments
        when (parts.firstOrNull()) {
            "today" -> { go(Tab.Today); while (stack.size > 1) stack.removeAt(stack.lastIndex) }
            "dose" -> { go(Tab.Today); open(Over.Dose(parts.getOrNull(1) ?: "next")) }
            "medicine" -> when (val id = parts.getOrNull(1)) {
                null, "new" -> open(Over.Editor(null))
                else -> { go(Tab.Medicines); push(Route.Medicine(id)) }
            }
            "history" -> go(Tab.History)
            "medicines" -> go(Tab.Medicines)
            "you" -> go(Tab.You)
        }
    }
}
