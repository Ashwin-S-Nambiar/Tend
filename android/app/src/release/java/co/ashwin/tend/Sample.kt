package co.ashwin.tend

/** Release builds never load sample data, reset anything or render debug widgets. */
object Sample {
    fun run(context: android.content.Context, what: String?) = Unit
}
