import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

/// An integer Remote Config parameter: its built-in default and the range a fetched value is
/// clamped to, so a typo in the console can never disable a limit or lock users out.
class RemoteInt {
  final String key;
  final int fallback;
  final int min;
  final int max;

  const RemoteInt(
    this.key,
    this.fallback, {
    required this.min,
    required this.max,
  });

  /// Missing or malformed values yield [fallback]; others are clamped into [min]..[max].
  int parse(String? raw) {
    final value = int.tryParse(raw?.trim() ?? '');
    return value == null ? fallback : value.clamp(min, max);
  }
}

/// A string Remote Config parameter restricted to [allowed] values; anything else (a typo in the
/// console, a missing value) yields [fallback].
class RemoteChoice {
  final String key;
  final String fallback;
  final List<String> allowed;

  const RemoteChoice(this.key, this.fallback, this.allowed);

  String parse(String? raw) {
    final value = raw?.trim() ?? '';
    return allowed.contains(value) ? value : fallback;
  }
}

/// Free-plan limits and in-app update thresholds, tunable (and A/B testable) from Firebase
/// Remote Config without an app release.
///
/// Every parameter has a built-in default that applies instantly: on the first (offline) launch,
/// without Firebase, or when a fetch fails. Fetched values are activated at the next start and in
/// the background once a fetch succeeds.
///
/// Server consistency: the vault quotas are also enforced server-side by storage.rules and
/// `LIMITS` in functions/src/core/entitlement.ts (5 docs, 50 MB free, 5 GB Pro, 10 MB per file).
/// Their maxima here equal those server values, so Remote Config can only tighten the vault
/// quotas; raising one needs a functions + rules release first. Trips, active trips and daily
/// activities are client-only limits.
class RemoteConfigService {
  RemoteConfigService._();
  static final RemoteConfigService instance = RemoteConfigService._();

  /// Total-trip cap for Free. 0 (default, O7) = no cap: 1 active trip + unlimited archive of
  /// finished trips; any positive value restores a total cap.
  static const freeMaxTrips = RemoteInt('free_max_trips', 0, min: 0, max: 50);
  static const freeMaxActiveTrips = RemoteInt(
    'free_max_active_trips',
    1,
    min: 1,
    max: 50,
  );
  static const freeMaxItineraryActivitiesPerDay = RemoteInt(
    'free_max_itinerary_activities_per_day',
    3,
    min: 1,
    max: 100,
  );
  static const freeMaxVaultDocs = RemoteInt(
    'free_max_vault_docs',
    5,
    min: 1,
    max: 5,
  );
  static const freeMaxCloudMb = RemoteInt(
    'free_max_cloud_mb',
    50,
    min: 1,
    max: 50,
  );
  static const maxSingleFileMb = RemoteInt(
    'max_single_file_mb',
    10,
    min: 1,
    max: 10,
  );
  static const proMaxCloudGb = RemoteInt('pro_max_cloud_gb', 5, min: 1, max: 5);

  /// Builds (Android versionCode) below this must update before using the app (Immediate).
  static const updateMinBuild = RemoteInt(
    'update_min_build',
    0,
    min: 0,
    max: 2100000000,
  );

  /// Builds below this are offered a background (Flexible) update.
  static const updateRecommendedBuild = RemoteInt(
    'update_recommended_build',
    0,
    min: 0,
    max: 2100000000,
  );

  /// Hours a gate-triggered paywall stays closed after the user dismissed one (0 = never).
  static const paywallCooldownHours = RemoteInt(
    'paywall_cooldown_hours',
    24,
    min: 0,
    max: 720,
  );

  /// Paywall A/B arm (O8): preselected plan and card order. Sent as `paywall_variant`.
  static const paywallVariant = RemoteChoice(
    'paywall_variant',
    'annual_default',
    ['annual_default', 'monthly_default', 'monthly_first'],
  );

  static const List<RemoteChoice> choices = [paywallVariant];

  static const List<RemoteInt> all = [
    freeMaxTrips,
    freeMaxActiveTrips,
    freeMaxItineraryActivitiesPerDay,
    freeMaxVaultDocs,
    freeMaxCloudMb,
    maxSingleFileMb,
    proMaxCloudGb,
    updateMinBuild,
    updateRecommendedBuild,
    paywallCooldownHours,
  ];

  /// Raw values that came from the server; anything absent uses the parameter's default.
  final Map<String, String> _remote = {};
  Future<void> _refresh = Future.value();

  int get(RemoteInt parameter) => parameter.parse(_remote[parameter.key]);

  String choice(RemoteChoice parameter) =>
      parameter.parse(_remote[parameter.key]);

  /// Completes once the background fetch started by [init] finished (or failed).
  Future<void> get refreshed => _refresh;

  @visibleForTesting
  void setRemoteValuesForTesting(Map<String, String> raw) {
    _remote
      ..clear()
      ..addAll(raw);
  }

  /// Applies the cached values at once and refreshes in the background. Never throws and never
  /// waits for the network.
  Future<void> init() async {
    try {
      if (Firebase.apps.isEmpty) return;
      final config = FirebaseRemoteConfig.instance;
      await config.setDefaults({
        for (final p in all) p.key: p.fallback,
        for (final p in choices) p.key: p.fallback,
      });
      await config.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: kReleaseMode
              ? const Duration(hours: 12)
              : const Duration(minutes: 5),
        ),
      );
      await config.activate();
      _read(config);
      _refresh = config
          .fetchAndActivate()
          .then((_) => _read(config))
          .catchError((Object e) {
            debugPrint(
              '[RemoteConfig] Fetch notice (defaults stay active): $e',
            );
          });
    } catch (e) {
      debugPrint('[RemoteConfig] Init notice (defaults stay active): $e');
    }
  }

  void _read(FirebaseRemoteConfig config) {
    for (final key in [
      ...all.map((p) => p.key),
      ...choices.map((p) => p.key),
    ]) {
      final value = config.getValue(key);
      if (value.source == ValueSource.valueRemote) {
        _remote[key] = value.asString();
      } else {
        _remote.remove(key);
      }
    }
  }
}
