import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'remote_config_service.dart';

enum UpdateRequirement { none, flexible, immediate }

/// Which update this build needs, from the Remote Config thresholds. Builds below
/// `update_min_build` cannot work with the current data model (DB v17 / Sync v2) and must update;
/// builds below `update_recommended_build` are offered one. An unknown build (0) never updates.
UpdateRequirement updateRequirementFor({
  required int build,
  required int minBuild,
  required int recommendedBuild,
}) {
  if (build <= 0) return UpdateRequirement.none;
  if (build < minBuild) return UpdateRequirement.immediate;
  if (build < recommendedBuild) return UpdateRequirement.flexible;
  return UpdateRequirement.none;
}

/// Seam over Google Play In-App Updates, the installed build and the store listing.
class PlayUpdateClient {
  const PlayUpdateClient();

  static const String packageName = 'com.sleepyhead.packbuddy';

  Future<int> currentBuild() async =>
      int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0;
  Future<AppUpdateInfo> checkForUpdate() => InAppUpdate.checkForUpdate();
  Future<AppUpdateResult> performImmediateUpdate() =>
      InAppUpdate.performImmediateUpdate();
  Future<AppUpdateResult> startFlexibleUpdate() =>
      InAppUpdate.startFlexibleUpdate();
  Future<void> completeFlexibleUpdate() => InAppUpdate.completeFlexibleUpdate();

  /// Opens the Play Store app, or the web listing when it is missing.
  Future<void> openStore() async {
    for (final uri in [
      Uri.parse('market://details?id=$packageName'),
      Uri.parse('https://play.google.com/store/apps/details?id=$packageName'),
    ]) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
      } catch (_) {}
    }
  }
}

/// `required`: blocking "update required" screen; `ready`: a flexible update is downloaded.
enum AppUpdateStatus { idle, required, ready }

/// Runs the update check once per launch. Fail-open: offline, without Google Play (emulators,
/// sideloaded or debug builds), when Play has no update for this device yet, or on any error the
/// app is never blocked. Only a build below `update_min_build` whose Play update the user
/// declined or could not start is blocked, with the store listing as the way out.
class AppUpdateController extends StateNotifier<AppUpdateStatus> {
  AppUpdateController({
    this.client = const PlayUpdateClient(),
    RemoteConfigService? config,
    bool? isAndroid,
  }) : _config = config ?? RemoteConfigService.instance,
       _isAndroid =
           isAndroid ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.android),
       super(AppUpdateStatus.idle);

  final PlayUpdateClient client;
  final RemoteConfigService _config;
  final bool _isAndroid;

  static const Duration _timeout = Duration(seconds: 10);

  Future<void> check() async {
    if (!_isAndroid) return;
    try {
      // Fresh thresholds when online; the cached / built-in ones otherwise.
      await _config.refreshed.timeout(
        const Duration(seconds: 5),
        onTimeout: () {},
      );
      final minBuild = _config.get(RemoteConfigService.updateMinBuild);
      final recommendedBuild = _config.get(
        RemoteConfigService.updateRecommendedBuild,
      );
      if (minBuild == 0 && recommendedBuild == 0) return;

      final need = updateRequirementFor(
        build: await client.currentBuild(),
        minBuild: minBuild,
        recommendedBuild: recommendedBuild,
      );
      if (need == UpdateRequirement.none) return;

      final info = await client.checkForUpdate().timeout(_timeout);
      if (info.updateAvailability != UpdateAvailability.updateAvailable &&
          info.updateAvailability !=
              UpdateAvailability.developerTriggeredUpdateInProgress) {
        return; // nothing to install from Play (yet): never block
      }

      if (need == UpdateRequirement.immediate) {
        if (info.immediateUpdateAllowed &&
            await client.performImmediateUpdate() == AppUpdateResult.success) {
          return; // Play installs and restarts the app
        }
        state = AppUpdateStatus.required;
      } else if (info.flexibleUpdateAllowed &&
          await client.startFlexibleUpdate() == AppUpdateResult.success) {
        state = AppUpdateStatus.ready;
      }
    } catch (e) {
      debugPrint('[AppUpdate] Check skipped, app stays usable: $e');
    }
  }

  /// "Update now" on the blocking screen: the Play flow again, else the store listing.
  Future<void> updateNow() async {
    try {
      final info = await client.checkForUpdate().timeout(_timeout);
      if (info.immediateUpdateAllowed &&
          await client.performImmediateUpdate() == AppUpdateResult.success) {
        return;
      }
    } catch (e) {
      debugPrint('[AppUpdate] Immediate retry failed, opening the store: $e');
    }
    await client.openStore();
  }

  /// Installs a downloaded flexible update (Play restarts the app).
  Future<void> restartToUpdate() async {
    try {
      await client.completeFlexibleUpdate();
    } catch (e) {
      debugPrint('[AppUpdate] Completing the flexible update failed: $e');
      state = AppUpdateStatus.idle;
    }
  }
}

final appUpdateControllerProvider =
    StateNotifierProvider<AppUpdateController, AppUpdateStatus>(
      (ref) => AppUpdateController(),
    );
