package com.sleepyhead.packbuddy.wear

import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.wear.compose.foundation.lazy.TransformingLazyColumn
import androidx.wear.compose.foundation.lazy.rememberTransformingLazyColumnState
import androidx.wear.compose.material3.AppScaffold
import androidx.wear.compose.material3.LinearProgressIndicator
import androidx.wear.compose.material3.ListHeader
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.Text
import androidx.wear.tiles.TileService
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.Wearable
import org.json.JSONObject

class TripActivity : ComponentActivity() {
    private var summary by mutableStateOf<JSONObject?>(null)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { TripScreen(summary) }
    }

    override fun onResume() {
        super.onResume()
        summary = TripSummaryStore.load(this)
        // The listener may not have run since install: read the synced item directly as well.
        Wearable.getDataClient(this)
            .getDataItems(Uri.Builder().scheme("wear").path(TRIP_PATH).build())
            .addOnSuccessListener { buffer ->
                try {
                    val json = buffer.firstOrNull()?.let {
                        DataMapItem.fromDataItem(it).dataMap.getString("summary")
                    }
                    TripSummaryStore.save(this, json)
                    summary = TripSummaryStore.load(this)
                    TileService.getUpdater(this).requestUpdate(TripTileService::class.java)
                } finally {
                    buffer.release()
                }
            }
    }
}

@Composable
fun TripScreen(summary: JSONObject?) {
    val view = TripView.from(summary, todayEpochDay())
    MaterialTheme {
        AppScaffold {
            val listState = rememberTransformingLazyColumnState()
            ScreenScaffold(scrollState = listState) { contentPadding ->
                TransformingLazyColumn(
                    state = listState,
                    contentPadding = contentPadding,
                    modifier = Modifier.fillMaxSize(),
                ) {
                    if (view == null) {
                        item {
                            Text(
                                stringResource(R.string.wear_open_phone),
                                textAlign = TextAlign.Center,
                                modifier = Modifier.fillMaxWidth(),
                            )
                        }
                    } else {
                        if (view.title.isNotEmpty()) {
                            item {
                                ListHeader {
                                    Text(
                                        view.title,
                                        maxLines = 2,
                                        overflow = TextOverflow.Ellipsis,
                                        textAlign = TextAlign.Center,
                                    )
                                }
                            }
                        }
                        item {
                            Text(
                                view.headline,
                                style = MaterialTheme.typography.titleLarge,
                                textAlign = TextAlign.Center,
                                modifier = Modifier.fillMaxWidth(),
                            )
                        }
                        view.percent?.let { percent ->
                            item {
                                Column(
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    modifier = Modifier.fillMaxWidth().padding(top = 8.dp),
                                ) {
                                    LinearProgressIndicator(progress = { percent / 100f })
                                    Text(view.packedText, style = MaterialTheme.typography.bodyMedium)
                                }
                            }
                        }
                        if (view.tickets.isNotEmpty()) {
                            item { ListHeader { Text(view.ticketsTitle) } }
                            items(view.tickets.size) { index ->
                                Text(
                                    view.tickets[index],
                                    style = MaterialTheme.typography.bodySmall,
                                    modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
