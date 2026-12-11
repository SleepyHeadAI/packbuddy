import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// K6: reports a caught (non-fatal) error to Crashlytics without personal data.
///
/// Only the error type and its technical code are sent, never the message: a Firestore or
/// billing message can carry document paths, trip ids or purchase details. Custom keys are
/// technical only (`error_stage`, `build_number`, `sync_stage` …); no user, trip or document data.
class CrashReporter {
  CrashReporter._();

  static String? _buildNumber;

  /// Fire-and-forget: never throws and never blocks the caller's error path.
  static Future<void> recordNonFatal(
    Object error,
    StackTrace stack, {
    required String stage,
    Map<String, Object> keys = const {},
  }) async {
    try {
      if (kIsWeb || Firebase.apps.isEmpty) return;
      final crashlytics = FirebaseCrashlytics.instance;
      _buildNumber ??= (await PackageInfo.fromPlatform()).buildNumber;
      await crashlytics.setCustomKey('error_stage', stage);
      await crashlytics.setCustomKey('build_number', _buildNumber!);
      for (final entry in keys.entries) {
        await crashlytics.setCustomKey(entry.key, entry.value);
      }
      await crashlytics.recordError(sanitize(error), stack, fatal: false);
    } catch (e) {
      debugPrint('[CrashReporter] notice: $e');
    }
  }

  /// `FirebaseException(cloud_firestore/permission-denied)`: the type and code only.
  @visibleForTesting
  static String sanitize(Object error) => switch (error) {
    FirebaseException(:final plugin, :final code) =>
      'FirebaseException($plugin/$code)',
    PlatformException(:final code) => 'PlatformException($code)',
    _ => error.runtimeType.toString(),
  };
}
