// Phase 7: free-plan limits and update thresholds from Firebase Remote Config, with built-in
// defaults offline and clamping that keeps the vault quotas within the server-enforced caps.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/services/pro_entitlement_service.dart';
import 'package:packbuddy/core/services/remote_config_service.dart';

const _mb = 1024 * 1024;

void main() {
  final config = RemoteConfigService.instance;
  tearDown(() => config.setRemoteValuesForTesting({}));

  group('RemoteInt parsing', () {
    const p = RemoteInt('k', 3, min: 1, max: 10);

    test('missing or malformed values fall back to the built-in default', () {
      for (final raw in [null, '', '  ', 'abc', '3.5', '1e3', 'true']) {
        expect(p.parse(raw), 3, reason: '$raw');
      }
    });

    test('valid values are trimmed and clamped into the safe range', () {
      expect(p.parse(' 7 '), 7);
      expect(p.parse('0'), 1);
      expect(p.parse('-4'), 1);
      expect(p.parse('999999'), 10);
    });
  });

  group('offline / first launch', () {
    test(
      'without fetched values every limit is the current built-in default',
      () {
        expect(ProFeatureGate.kFreeMaxTrips, 0);
        expect(ProFeatureGate.kFreeMaxActiveTrips, 1);
        expect(ProFeatureGate.kFreeMaxVaultDocs, 5);
        expect(ProFeatureGate.kFreeMaxItineraryActivitiesPerDay, 3);
        expect(ProFeatureGate.kMaxSingleFileBytes, 10 * _mb);
        expect(ProFeatureGate.kFreeMaxCloudBytes, 50 * _mb);
        expect(ProFeatureGate.kProMaxCloudBytes, 5 * 1024 * _mb);
        expect(config.get(RemoteConfigService.updateMinBuild), 0);
        expect(config.get(RemoteConfigService.updateRecommendedBuild), 0);
      },
    );

    test('init without Firebase never throws and keeps the defaults', () async {
      await config.init();
      await config.refreshed;
      expect(ProFeatureGate.kFreeMaxTrips, 0);
    });

    test('every parameter default lies inside its own range', () {
      for (final p in RemoteConfigService.all) {
        expect(p.fallback, inInclusiveRange(p.min, p.max), reason: p.key);
      }
      expect(
        RemoteConfigService.all.map((p) => p.key).toSet(),
        hasLength(RemoteConfigService.all.length),
      );
    });
  });

  group('remote values drive the feature gates', () {
    test('trip and activity limits follow Remote Config', () {
      config.setRemoteValuesForTesting({
        'free_max_trips': '4',
        'free_max_active_trips': '2',
        'free_max_itinerary_activities_per_day': '5',
      });
      expect(
        ProFeatureGate.canCreateTrip(
          isPro: false,
          totalTrips: 3,
          activeTrips: 1,
        ),
        isTrue,
      );
      expect(
        ProFeatureGate.canCreateTrip(
          isPro: false,
          totalTrips: 4,
          activeTrips: 1,
        ),
        isFalse,
      );
      expect(
        ProFeatureGate.canCreateTrip(
          isPro: false,
          totalTrips: 1,
          activeTrips: 2,
        ),
        isFalse,
      );
      expect(
        ProFeatureGate.canAddItineraryActivity(
          isPro: false,
          currentActivitiesInDay: 4,
        ),
        isTrue,
      );
      expect(
        ProFeatureGate.canAddItineraryActivity(
          isPro: false,
          currentActivitiesInDay: 5,
        ),
        isFalse,
      );
    });

    test(
      'vault quotas can be tightened but never raised past the server caps',
      () {
        config.setRemoteValuesForTesting({
          'free_max_vault_docs': '3',
          'free_max_cloud_mb': '20',
          'max_single_file_mb': '4',
        });
        expect(ProFeatureGate.kFreeMaxVaultDocs, 3);
        expect(
          ProFeatureGate.canAddVaultDocument(
            isPro: false,
            currentDocCount: 3,
            fileSizeBytes: _mb,
            totalVaultBytes: 0,
          ),
          isFalse,
        );
        expect(
          ProFeatureGate.canAddVaultDocument(
            isPro: true,
            currentDocCount: 99,
            fileSizeBytes: 5 * _mb,
            totalVaultBytes: 0,
          ),
          isFalse,
        );
        expect(
          ProFeatureGate.canSyncToCloud(
            isPro: false,
            totalCloudBytes: 21 * _mb,
          ),
          isFalse,
        );

        config.setRemoteValuesForTesting({
          'free_max_vault_docs': '50',
          'free_max_cloud_mb': '5000',
          'max_single_file_mb': '100',
          'pro_max_cloud_gb': '50',
        });
        expect(ProFeatureGate.kFreeMaxVaultDocs, 5);
        expect(ProFeatureGate.kFreeMaxCloudBytes, 50 * _mb);
        expect(ProFeatureGate.kMaxSingleFileBytes, 10 * _mb);
        expect(ProFeatureGate.kProMaxCloudBytes, 5 * 1024 * _mb);
      },
    );

    test(
      'a zero or negative limit from the console cannot lock free users out',
      () {
        config.setRemoteValuesForTesting({
          'free_max_trips': '0',
          'free_max_active_trips': '-1',
        });
        expect(
          ProFeatureGate.canCreateTrip(
            isPro: false,
            totalTrips: 0,
            activeTrips: 0,
          ),
          isTrue,
        );
      },
    );
  });

  test(
    'vault caps equal the quotas the server enforces (functions LIMITS)',
    () {
      final src = File('functions/src/core/entitlement.ts').readAsStringSync();
      int limit(String pattern) =>
          int.parse(RegExp(pattern).firstMatch(src)!.group(1)!);
      expect(
        RemoteConfigService.freeMaxVaultDocs.max,
        limit(r'freeMaxVaultDocs:\s*(\d+)'),
      );
      expect(
        RemoteConfigService.freeMaxCloudMb.max,
        limit(r'freeMaxBytes:\s*(\d+) \* 1024 \* 1024'),
      );
      expect(
        RemoteConfigService.maxSingleFileMb.max,
        limit(r'maxSingleFileBytes:\s*(\d+) \* 1024 \* 1024'),
      );
      expect(
        RemoteConfigService.proMaxCloudGb.max,
        limit(r'proMaxBytes:\s*(\d+) \* 1024 \* 1024 \* 1024'),
      );
    },
  );
}
