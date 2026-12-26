package co.ashwin.tend.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class HistoryTest {
    private val med = base.copy(id = "m", name = "Metformin", schedule = Schedule.Daily(listOf(br(), di())), stock = Stock(10.0, 7, 10.0))
    private val asNeeded = base.copy(id = "p", name = "Paracetamol", schedule = Schedule.Prn())
    private val meds = listOf(med, asNeeded)
    private val now get() = local(2026, 10, 10, 12)

    @Before fun setUp() = resetClock()

    private fun list(logs: List<DoseLog>, from: String = "2026-10-08", to: String = "2026-10-10") =
        entries(meds, DEFAULT_ROUTINES, logs, Period(from, to), now)

    @Test fun `every dose gets a status and the newest comes first`() {
        val all = list(listOf(
            DoseLog("m", "2026-10-08T08:00", DoseStatus.Taken, 1.0, "2026-10-08T08:12"),
            DoseLog("m", "2026-10-08T20:30", DoseStatus.Skipped),
        ))
        assertEquals(6, all.size)
        assertEquals("2026-10-10T20:30", all.first().due)
        assertEquals(Tally(1, 1, 2), tally(all))
        assertEquals(EntryStatus.Ahead, all.first().status)
    }

    @Test fun `logs survive a schedule change`() {
        val all = list(listOf(DoseLog("m", "2026-10-08T09:15", DoseStatus.Taken, 2.0, "2026-10-08T09:20")))
        val old = all.first { it.due == "2026-10-08T09:15" }
        assertEquals(EntryStatus.Taken, old.status)
        assertEquals(2.0, old.amount, 0.0)
    }

    @Test fun `when-needed doses are listed but not counted`() {
        val all = list(listOf(DoseLog("p", "2026-10-09T15:00", DoseStatus.Taken, 1.0, "2026-10-09T15:00")))
        assertTrue(all.any { it.prn })
        assertEquals(0, tally(all).taken)
    }

    @Test fun `changing an entry keeps the stock right and undoes`() {
        val start = Data(meds, emptyList())
        val missed = list(emptyList()).first { it.due == "2026-10-08T08:00" }
        assertEquals(EntryStatus.Missed, missed.status)
        val taken = record(start, missed, DoseStatus.Taken)
        assertEquals(9.0, taken.data.meds[0].stock!!.count, 0.0)
        val again = record(taken.data, missed, DoseStatus.Taken, "2026-10-08T09:00")
        assertEquals(9.0, again.data.meds[0].stock!!.count, 0.0)
        assertEquals("2026-10-08T09:00", again.data.logs.single().at)
        val skipped = record(again.data, missed, DoseStatus.Skipped)
        assertEquals(10.0, skipped.data.meds[0].stock!!.count, 0.0)
        assertEquals(again.data, skipped.undo(skipped.data))
        val cleared = erase(taken.data, missed)
        assertTrue(cleared.data.logs.isEmpty())
        assertEquals(10.0, cleared.data.meds[0].stock!!.count, 0.0)
        assertEquals(taken.data, cleared.undo(cleared.data))
    }

    @Test fun `periods step back by their own length`() {
        assertEquals(Period("2026-10-04", "2026-10-10"), lastPeriod(7, 0, "2026-10-10"))
        assertEquals(Period("2026-09-27", "2026-10-03"), lastPeriod(7, 1, "2026-10-10"))
        assertEquals(Period("2026-02-01", "2026-02-28"), monthPeriod(8, "2026-10-31"))
    }

    @Test fun `csv quotes commas and defuses formulas`() {
        val odd = med.copy(name = "=Vitamin B, complex")
        val all = entries(listOf(odd), DEFAULT_ROUTINES, listOf(DoseLog("m", "2026-10-08T08:00", DoseStatus.Taken, 1.0, "2026-10-08T08:12")), Period("2026-10-08", "2026-10-08"), now)
        assertEquals("2026-10-08,08:00,\"'=Vitamin B, complex\",1 tablet,Taken,2026-10-08 08:12", historyCsv(listOf(odd), all).lines()[1])
    }
}
