package com.sleepyhead.packbuddy.wear

import androidx.wear.tiles.TileService
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.WearableListenerService

/** Stores the phone's trip summary (or drops it after sign-out) and refreshes the tile. */
class TripDataListenerService : WearableListenerService() {
    override fun onDataChanged(dataEvents: DataEventBuffer) {
        for (event in dataEvents) {
            if (event.dataItem.uri.path != TRIP_PATH) continue
            val json = if (event.type == DataEvent.TYPE_DELETED) {
                null
            } else {
                DataMapItem.fromDataItem(event.dataItem).dataMap.getString("summary")
            }
            TripSummaryStore.save(this, json)
        }
        TileService.getUpdater(this).requestUpdate(TripTileService::class.java)
    }
}
