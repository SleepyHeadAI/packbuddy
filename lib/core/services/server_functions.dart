import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Entry point to the PackBuddy Cloud Functions (functions/, region europe-west1).
/// Callers only use it when `AppConstants.kServerFunctionsEnabled` is on.
class ServerFunctions {
  ServerFunctions._();

  static const String region = 'europe-west1';

  /// Replaced in tests; production calls the deployed callable.
  @visibleForTesting
  static Future<Map<String, dynamic>> Function(
    String name,
    Map<String, dynamic> data,
  )
  invoke = _invokeCallable;

  static Future<Map<String, dynamic>> _invokeCallable(
    String name,
    Map<String, dynamic> data,
  ) async {
    final result = await FirebaseFunctions.instanceFor(region: region)
        .httpsCallable(name)
        .call<Object?>(data);
    final raw = result.data;
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  static Future<Map<String, dynamic>> call(
    String name, [
    Map<String, dynamic> data = const {},
  ]) => invoke(name, data);

  /// The server's stable `details.reason` (e.g. `code_invalid`), or the error code.
  static String reasonOf(Object error) {
    if (error is! FirebaseFunctionsException) return 'unknown';
    final details = error.details;
    final reason = details is Map ? details['reason'] : null;
    return reason is String ? reason : error.code;
  }

  /// The backend could not answer (offline, not deployed, crash, Play outage): callers fall back
  /// to their offline path. Our callables reject on purpose only with a `details.reason`, so an
  /// error without one never reached PackBuddy code.
  static bool isUnavailable(Object error) {
    if (error is! FirebaseFunctionsException) return true;
    final reason = reasonOf(error);
    return reason == error.code || reason == 'play_unavailable';
  }
}
