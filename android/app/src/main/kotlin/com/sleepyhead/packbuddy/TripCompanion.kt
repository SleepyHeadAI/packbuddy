package com.sleepyhead.packbuddy

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.util.Log
import com.google.android.gms.wearable.CapabilityClient
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import org.json.JSONObject
import java.util.Calendar

/**
 * U5-B: the live trip progress notification (packing % + trip stage) and the Wear OS summary.
 *
 * Flutter (TripCompanionService) sends ready-made, localized text over the `trip_companion`
 * channel. The last notification payload is kept here so the stage moves on at midnight and the
 * notification comes back after a reboot without the app. Only text: no images, paths or PIN.
 */
object TripCompanion {
    private const val TAG = "TripCompanion"
    const val CHANNEL = "com.sleepyhead.packbuddy/trip_companion"
    private const val NOTIFICATION_CHANNEL_ID = "packbuddy_live_trip"
    private const val NOTIFICATION_ID = 7301
    private const val PREFS = "packbuddy_trip_companion"
    private const val KEY_LIVE = "live_payload"
    const val ACTION_TURN_OFF = "com.sleepyhead.packbuddy.action.LIVE_TRIP_OFF"
    const val ACTION_REFRESH = "com.sleepyhead.packbuddy.action.LIVE_TRIP_REFRESH"

    /** Data Layer path and the capability the :wear app declares (res/values/wear.xml). */
    const val WEAR_PATH = "/packbuddy/trip"
    private const val WEAR_CAPABILITY = "packbuddy_wear"

    fun liveTripId(context: Context): String? =
        livePayload(context)?.optString("tripId")?.takeIf { it.isNotEmpty() }

    fun showLive(context: Context, payload: JSONObject) {
        prefs(context).edit().putString(KEY_LIVE, payload.toString()).apply()
        render(context)
    }

    fun cancelLive(context: Context) {
        prefs(context).edit().remove(KEY_LIVE).apply()
        manager(context).cancel(NOTIFICATION_ID)
        alarm(context)?.cancel(broadcast(context, ACTION_REFRESH))
    }

    /** Sign-out / account deletion: notification off and the watch copy removed. */
    fun clear(context: Context) {
        cancelLive(context)
        pushWear(context, null)
    }

    /** Stage text for [today]; null once the trip is over (the :wear app mirrors this). */
    fun stageText(p: JSONObject, today: Long): String? {
        val start = p.optLong("startEpochDay")
        val end = maxOf(start, p.optLong("endEpochDay", start))
        return when {
            today < start -> p.optString("daysLeft").replace("{n}", (start - today).toString())
            today == start -> p.optString("stageToday")
            today <= end -> p.optString("stageDuring")
            else -> null
        }
    }

    /** (Re)posts the stored notification for today's stage; ends it once the trip is over. */
    fun render(context: Context) {
        val p = livePayload(context) ?: return
        val stage = stageText(p, PackBuddyWidgetProvider.todayEpochDay())
        if (stage == null) {
            cancelLive(context)
            return
        }
        val percent = p.optInt("percent").coerceIn(0, 100)
        ensureChannel(context, p.optString("channelName", "Trip progress"))

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, NOTIFICATION_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        builder
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(p.optString("title"))
            .setContentText("$stage · ${p.optString("packedText")}")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setContentIntent(openApp(context))
            .addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(context, R.drawable.ic_notification),
                    p.optString("turnOff", "Turn off"),
                    broadcast(context, ACTION_TURN_OFF)
                ).build()
            )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            // Android 16+: the segmented progress style (packing share of 100).
            builder.setStyle(
                Notification.ProgressStyle()
                    .setProgressSegments(listOf(Notification.ProgressStyle.Segment(100)))
                    .setProgress(percent)
            )
        } else {
            builder.setProgress(100, percent, false)
        }
        try {
            manager(context).notify(NOTIFICATION_ID, builder.build())
        } catch (e: SecurityException) {
            Log.w(TAG, "Notification permission missing", e) // POST_NOTIFICATIONS revoked
        }
        scheduleMidnightRefresh(context)
    }

    /**
     * Writes the summary for the watch, or deletes it ([summary] null). Skipped when no node has
     * the PackBuddy watch app, so phones without a watch never store the data in the Data Layer.
     */
    fun pushWear(context: Context, summary: JSONObject?) {
        val app = context.applicationContext
        try {
            Wearable.getCapabilityClient(app)
                .getCapability(WEAR_CAPABILITY, CapabilityClient.FILTER_ALL)
                .addOnSuccessListener { info ->
                    if (info.nodes.isEmpty()) return@addOnSuccessListener
                    val client = Wearable.getDataClient(app)
                    if (summary == null) {
                        client.deleteDataItems(Uri.Builder().scheme("wear").path(WEAR_PATH).build())
                    } else {
                        val request = PutDataMapRequest.create(WEAR_PATH).apply {
                            dataMap.putString("summary", summary.toString())
                        }.asPutDataRequest().setUrgent()
                        client.putDataItem(request)
                    }
                }
                .addOnFailureListener { Log.d(TAG, "Wearable API unavailable: ${it.message}") }
        } catch (e: Throwable) {
            Log.d(TAG, "Wear sync skipped", e) // no Google Play services
        }
    }

    private fun livePayload(context: Context): JSONObject? =
        prefs(context).getString(KEY_LIVE, null)?.let {
            try {
                JSONObject(it)
            } catch (_: Exception) {
                null
            }
        }

    private fun ensureChannel(context: Context, name: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        // Low importance: silent, no heads-up; re-creating only updates the (localized) name.
        manager(context).createNotificationChannel(
            NotificationChannel(NOTIFICATION_CHANNEL_ID, name, NotificationManager.IMPORTANCE_LOW)
        )
    }

    private fun scheduleMidnightRefresh(context: Context) {
        try {
            val next = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 10)
                set(Calendar.MILLISECOND, 0)
            }
            // Inexact RTC like the home widget (K9): no exact-alarm permission, no wake-up.
            alarm(context)?.set(AlarmManager.RTC, next.timeInMillis, broadcast(context, ACTION_REFRESH))
        } catch (e: Throwable) {
            Log.w(TAG, "Midnight refresh not scheduled", e)
        }
    }

    private fun openApp(context: Context): PendingIntent = PendingIntent.getActivity(
        context,
        NOTIFICATION_ID,
        Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun broadcast(context: Context, action: String): PendingIntent = PendingIntent.getBroadcast(
        context,
        action.hashCode(),
        Intent(context, LiveTripReceiver::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun manager(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun alarm(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
}

/** "Turn off" action, the midnight stage refresh and re-posting after a reboot. */
class LiveTripReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            TripCompanion.ACTION_TURN_OFF -> TripCompanion.cancelLive(context)
            TripCompanion.ACTION_REFRESH,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> TripCompanion.render(context)
        }
    }
}
