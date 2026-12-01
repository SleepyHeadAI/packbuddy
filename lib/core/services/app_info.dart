import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// `users/{uid}` fields the web admin panel reads for the platform / version charts and the share
/// of users below `update_min_build`. Non-personal technical data, written on every sign-in and
/// app resume (no analytics consent needed). Empty when the platform plugin is unavailable.
Future<Map<String, Object>> appInfoFields() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return {
      'appPlatform': kIsWeb ? 'web' : Platform.operatingSystem,
      'appVersion': info.version,
      'appBuild': int.tryParse(info.buildNumber) ?? 0,
    };
  } catch (_) {
    return const {};
  }
}
