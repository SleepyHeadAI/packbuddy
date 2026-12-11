package com.sleepyhead.packbuddy

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.Display
import android.view.WindowManager
import androidx.annotation.NonNull
import es.antonborri.home_widget.HomeWidgetPlugin
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterFragmentActivity() {
    private val SECURITY_CHANNEL = "com.sleepyhead.packbuddy/security"
    private val WIDGET_PIN_CHANNEL = "com.sleepyhead.packbuddy/widget_pin"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
    }

    override fun onResume() {
        super.onResume()
        // The display can change while paused (foldables, external screens).
        enableHighRefreshRate()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    /**
     * Asks for the fastest mode at the current resolution (e.g. 120 Hz on a Galaxy S25 FE):
     * adaptive panels otherwise often keep apps at 60 Hz. Modes with another resolution are
     * never picked, and the window is only updated when the preferred mode actually changes.
     */
    private fun enableHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val display: Display? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            }
            val current = display?.mode ?: return
            val best = display.supportedModes
                .filter {
                    it.physicalWidth == current.physicalWidth &&
                        it.physicalHeight == current.physicalHeight
                }
                .maxByOrNull { it.refreshRate } ?: return
            val params = window.attributes
            if (params.preferredDisplayModeId != best.modeId) {
                params.preferredDisplayModeId = best.modeId
                window.attributes = params
            }
        } catch (_: Exception) {
            // Some OEM builds restrict mode switching: the default rate stays.
        }
    }

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SECURITY_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "enableSecureScreen" -> {
                    window.setFlags(WindowManager.LayoutParams.FLAG_SECURE, WindowManager.LayoutParams.FLAG_SECURE)
                    result.success(true)
                }
                "disableSecureScreen" -> {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    result.success(true)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }

        // U5-B: live trip progress notification and the Wear OS summary (TripCompanion.kt).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TripCompanion.CHANNEL).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "liveTripId" -> result.success(TripCompanion.liveTripId(this))
                    "showLive" -> {
                        TripCompanion.showLive(this, JSONObject(call.arguments as Map<*, *>))
                        result.success(null)
                    }
                    "cancelLive" -> {
                        TripCompanion.cancelLive(this)
                        result.success(null)
                    }
                    "pushWear" -> {
                        TripCompanion.pushWear(this, JSONObject(call.arguments as Map<*, *>))
                        result.success(null)
                    }
                    "clear" -> {
                        TripCompanion.clear(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Throwable) {
                result.error("TRIP_COMPANION", e.message, null)
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_PIN_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "pinWidget") {
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val appWidgetManager = AppWidgetManager.getInstance(this)
                        if (appWidgetManager.isRequestPinAppWidgetSupported) {
                            val mode = call.argument<String>("mode") ?: "trip"
                            val theme = call.argument<String>("theme") ?: "midnight"
                            val sizeInt = call.argument<Int>("size") ?: 0
                            val providerName = call.argument<String>("provider") ?: "PackBuddyWidgetProvider"

                            val showContinents = call.argument<Boolean>("showContinents") ?: true
                            val showWishlist = call.argument<Boolean>("showWishlist") ?: true
                            val showCountdown = call.argument<Boolean>("showCountdown") ?: true
                            val showPacking = call.argument<Boolean>("showPacking") ?: true
                            val showBudget = call.argument<Boolean>("showBudget") ?: true
                            val showLiveRate = call.argument<Boolean>("showLiveRate") ?: true
                            val showReverseRate = call.argument<Boolean>("showReverseRate") ?: true
                            val showRemainingBudget = call.argument<Boolean>("showRemainingBudget") ?: true
                            val showLastExpense = call.argument<Boolean>("showLastExpense") ?: true

                            val size = when (sizeInt) {
                                2 -> WidgetLayoutSize.LARGE
                                1 -> WidgetLayoutSize.MEDIUM
                                else -> WidgetLayoutSize.SMALL
                            }

                            val widgetData = HomeWidgetPlugin.getData(this)
                            widgetData.edit()
                                .putString("pending_pin_mode", mode)
                                .putString("pending_pin_theme", theme)
                                .putBoolean("pending_pin_map_show_continents", showContinents)
                                .putBoolean("pending_pin_map_show_wishlist", showWishlist)
                                .putBoolean("pending_pin_trip_show_countdown", showCountdown)
                                .putBoolean("pending_pin_trip_show_packing", showPacking)
                                .putBoolean("pending_pin_trip_show_budget", showBudget)
                                .putBoolean("pending_pin_currency_show_live_rate", showLiveRate)
                                .putBoolean("pending_pin_currency_show_reverse_rate", showReverseRate)
                                .putBoolean("pending_pin_quick_expense_show_remaining", showRemainingBudget)
                                .putBoolean("pending_pin_quick_expense_show_last", showLastExpense)
                                .putString("${mode}_theme", theme)
                                .putString("widget_theme", theme)
                                .commit()

                            val providerClass = Class.forName("com.sleepyhead.packbuddy.$providerName")
                            val previewViews = PackBuddyWidgetProvider.populateViews(
                                this,
                                widgetData,
                                mode,
                                theme,
                                size,
                                -1, // Preview mode: do not bind active click intents
                                providerClass
                            )

                            val providerComponent = ComponentName(this, providerClass)
                            val bundle = Bundle().apply {
                                putParcelable(AppWidgetManager.EXTRA_APPWIDGET_PREVIEW, previewViews)
                            }
                            val success = appWidgetManager.requestPinAppWidget(providerComponent, bundle, null)
                            result.success(success)
                            return@setMethodCallHandler
                        }
                    }
                    result.success(false)
                } catch (e: Throwable) {
                    result.error("PIN_FAILED", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
