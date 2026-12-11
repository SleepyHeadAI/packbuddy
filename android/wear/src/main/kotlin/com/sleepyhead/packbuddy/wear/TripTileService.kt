package com.sleepyhead.packbuddy.wear

import android.content.ComponentName
import androidx.wear.protolayout.ActionBuilders.launchAction
import androidx.wear.protolayout.TimelineBuilders.Timeline
import androidx.wear.protolayout.material3.MaterialScope
import androidx.wear.protolayout.material3.Typography
import androidx.wear.protolayout.material3.primaryLayout
import androidx.wear.protolayout.material3.text
import androidx.wear.protolayout.modifiers.clickable
import androidx.wear.protolayout.types.layoutString
import androidx.wear.tiles.Material3TileService
import androidx.wear.tiles.RequestBuilders.TileRequest
import androidx.wear.tiles.TileBuilders.Tile

/** Countdown / trip stage and packing share at a glance; tapping opens [TripActivity]. */
class TripTileService : Material3TileService() {
    override suspend fun MaterialScope.tileResponse(requestParams: TileRequest): Tile {
        val context = this@TripTileService
        val view = TripView.from(TripSummaryStore.load(context), todayEpochDay())
        val title = view?.title?.takeIf { it.isNotEmpty() } ?: context.getString(R.string.app_name)
        val headline = view?.headline ?: context.getString(R.string.wear_open_phone)
        val packed = view?.takeIf { it.percent != null }?.packedText

        val layout = primaryLayout(
            titleSlot = { text(title.layoutString) },
            mainSlot = {
                text(headline.layoutString, typography = Typography.TITLE_MEDIUM, maxLines = 3)
            },
            bottomSlot = if (packed != null) ({ text(packed.layoutString) }) else null,
            onClick = clickable(launchAction(ComponentName(context, TripActivity::class.java))),
        )
        return Tile.Builder()
            // Recount the days after midnight even when the phone sends nothing new.
            .setFreshnessIntervalMillis(millisToNextMidnight())
            .setTileTimeline(Timeline.fromLayoutElement(layout))
            .build()
    }
}
