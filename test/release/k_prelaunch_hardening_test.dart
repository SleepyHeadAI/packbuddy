import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/services/app_widget_service.dart';
import 'package:packbuddy/core/services/crash_reporter.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/data/sync_engine/sync_engine.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';

/// Pre-launch package K1–K10: the client-side pieces that have no widget of their own.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('K2: sync write batches', () {
    test(
      'a batch commits once it touches maxTripsPerBatch trips or 450 writes',
      () {
        expect(SyncEngine.maxTripsPerBatch, lessThanOrEqualTo(15));
        expect(
          SyncEngine.batchFull(1, SyncEngine.maxTripsPerBatch - 1),
          isFalse,
        );
        expect(SyncEngine.batchFull(1, SyncEngine.maxTripsPerBatch), isTrue);
        expect(SyncEngine.batchFull(449, 1), isFalse);
        expect(SyncEngine.batchFull(450, 0), isTrue);
      },
    );
  });

  group('K7: live listener window', () {
    final now = DateTime(2026, 12, 11, 15, 30);
    Trip trip(DateTime end) => Trip(
      id: 't',
      title: 'Rome',
      destination: 'Rome',
      startDate: end.subtract(const Duration(days: 3)),
      endDate: end,
      collaborators: const ['ed'],
      createdAt: now,
      updatedAt: now,
    );

    test(
      'ongoing, upcoming and trips that ended up to 7 days ago stay live',
      () {
        expect(
          SyncEngine.inLiveWindow(trip(DateTime(2027, 1, 5)), now: now),
          isTrue,
        );
        expect(
          SyncEngine.inLiveWindow(trip(DateTime(2026, 12, 11)), now: now),
          isTrue,
        );
        expect(
          SyncEngine.inLiveWindow(trip(DateTime(2026, 12, 4)), now: now),
          isTrue,
        );
        expect(
          SyncEngine.inLiveWindow(
            trip(DateTime(2026, 12, 3, 23, 59)),
            now: now,
          ),
          isFalse,
        );
        expect(
          SyncEngine.inLiveWindow(trip(DateTime(2025, 6, 1)), now: now),
          isFalse,
        );
      },
    );
  });

  group('K6: Crashlytics reports carry no message text', () {
    test('only the error type and technical code are kept', () {
      expect(
        CrashReporter.sanitize(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
            message: 'Missing permission for trips/secret-trip-id of user@example.com',
          ),
        ),
        'FirebaseException(cloud_firestore/permission-denied)',
      );
      expect(
        CrashReporter.sanitize(
          PlatformException(
            code: 'BillingResponse.error',
            message: 'token abc',
          ),
        ),
        'PlatformException(BillingResponse.error)',
      );
      expect(
        CrashReporter.sanitize(StateError('user@example.com')),
        'StateError',
      );
    });

    test('recordNonFatal never throws without Firebase', () async {
      await CrashReporter.recordNonFatal(
        StateError('x'),
        StackTrace.current,
        stage: 'sync_batch_commit',
      );
    });
  });

  group('K8: paywall outcome telemetry', () {
    final telemetry = TelemetryService.instance;
    setUp(telemetry.clearTestHistory);

    test(
      'the open paywall entry point rides on every purchase outcome',
      () async {
        await telemetry.logPaywallViewed(
          triggerSource: 'trip_limit',
          highlightFeature: 'trip_limit',
        );
        await telemetry.logPurchaseStarted(
          productId: 'packbuddy_pro_annual',
          plan: 'annual',
        );
        await telemetry.logPurchaseFailed(reason: 'store_error');
        await telemetry.logPurchaseCancelled();
        await telemetry.logPaywallDismissed();

        final events = {
          for (final e in telemetry.testHistory) e.name: e.properties!,
        };
        expect(events.keys, [
          'paywall_viewed',
          'purchase_started',
          'purchase_failed',
          'purchase_cancelled',
          'paywall_dismissed',
        ]);
        for (final props in events.values) {
          expect(props['trigger_source'], 'trip_limit');
          expect(props['feature_key'], 'trip_limit');
        }
        expect(events['purchase_failed']!['reason'], 'store_error');
      },
    );

    test(
      'a paywall without a highlighted feature reports feature_key none',
      () async {
        await telemetry.logPaywallViewed(triggerSource: 'settings');
        await telemetry.logPaywallDismissed();
        final dismissed = telemetry.testHistory.last.properties!;
        expect(dismissed, {
          'trigger_source': 'settings',
          'feature_key': 'none',
          'paywall_variant': 'annual_default',
        });
      },
    );
  });

  group('K9: widget countdown date', () {
    test(
      'epochDay is the local calendar day, independent of the time of day',
      () {
        expect(AppWidgetService.epochDay(DateTime(2026, 12, 11)), 20798);
        expect(
          AppWidgetService.epochDay(DateTime(2026, 12, 11, 23, 59)),
          20798,
        );
        expect(
          AppWidgetService.epochDay(DateTime(2027, 1, 3)) -
              AppWidgetService.epochDay(DateTime(2026, 12, 11)),
          23,
        );
      },
    );
  });
}
