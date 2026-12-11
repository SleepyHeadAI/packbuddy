package com.sleepyhead.packbuddy.wear

import android.content.Context
import org.json.JSONObject
import java.util.Calendar
import java.util.TimeZone

/** Data Layer path written by the phone (TripCompanion.WEAR_PATH). */
const val TRIP_PATH = "/packbuddy/trip"

/** Last summary from the phone (TripCompanionService.wearSummary as JSON); mirrors the Data Layer. */
object TripSummaryStore {
    private const val PREFS = "packbuddy_trip_summary"
    private const val KEY = "summary"

    fun load(context: Context): JSONObject? =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)?.let {
            runCatching { JSONObject(it) }.getOrNull()
        }

    fun save(context: Context, json: String?) {
        val editor = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
        if (json == null) editor.remove(KEY) else editor.putString(KEY, json)
        editor.apply()
    }
}

/** What the screen and the tile show. All text arrives localized from the phone. */
data class TripView(
    val title: String,
    val headline: String,
    /** Packed share 0..100; null when there is no trip. */
    val percent: Int?,
    val packedText: String,
    val ticketsTitle: String,
    val tickets: List<String>,
) {
    companion object {
        /** Null before the first sync. The stage is recounted here, so it moves on at midnight. */
        fun from(summary: JSONObject?, today: Long): TripView? {
            summary ?: return null
            if (!summary.optBoolean("hasTrip")) {
                return TripView("", summary.optString("noTrip"), null, "", "", emptyList())
            }
            val start = summary.optLong("startEpochDay")
            val end = maxOf(start, summary.optLong("endEpochDay", start))
            val headline = when {
                today < start -> summary.optString("daysLeft").replace("{n}", (start - today).toString())
                today == start -> summary.optString("stageToday")
                today <= end -> summary.optString("stageDuring")
                else -> summary.optString("stageAfter")
            }
            val tickets = summary.optJSONArray("tickets")
                ?.let { arr -> List(arr.length()) { arr.optString(it) } }
                .orEmpty()
                .filter { it.isNotBlank() }
            return TripView(
                title = summary.optString("title"),
                headline = headline,
                percent = summary.optInt("percent").coerceIn(0, 100),
                packedText = summary.optString("packedText"),
                ticketsTitle = summary.optString("ticketsTitle"),
                tickets = tickets,
            )
        }
    }
}

/** Local calendar day as days since 1970-01-01 (same as the phone's AppWidgetService.epochDay). */
fun todayEpochDay(): Long {
    val now = Calendar.getInstance()
    val utc = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
    utc.clear()
    utc.set(now.get(Calendar.YEAR), now.get(Calendar.MONTH), now.get(Calendar.DAY_OF_MONTH))
    return utc.timeInMillis / 86_400_000L
}

fun millisToNextMidnight(): Long {
    val next = Calendar.getInstance().apply {
        add(Calendar.DAY_OF_YEAR, 1)
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 10)
        set(Calendar.MILLISECOND, 0)
    }
    return next.timeInMillis - System.currentTimeMillis()
}
