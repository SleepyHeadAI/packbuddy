/// O10: who an admin broadcast is for. The plan filter (`targetAudience`) applies to everyone;
/// the extended filters (`targetLanguage`, `targetUpcomingTrip`, `targetProGate7d`) reach only
/// users with analytics consent. Mirrors `matchesAudience` in functions/src/push/notifications.ts.
class BroadcastAudience {
  BroadcastAudience._();

  static const Duration proGateWindow = Duration(days: 7);

  static bool hasExtendedFilters(Map<String, dynamic> b) =>
      _language(b).isNotEmpty ||
      b['targetUpcomingTrip'] == true ||
      b['targetProGate7d'] == true;

  static bool matches(
    Map<String, dynamic> b, {
    required bool isPro,
    required bool analyticsConsent,
    required String language,
    required DateTime now,
    DateTime? nextTripStart,
    DateTime? lastProGateAt,
  }) {
    final plan = b['targetAudience']?.toString() ?? 'all';
    if (plan == 'free_only' && isPro) return false;
    if (plan == 'pro_only' && !isPro) return false;
    if (!hasExtendedFilters(b)) return true;
    if (!analyticsConsent) return false;

    final lang = _language(b);
    if (lang.isNotEmpty && lang != language.toLowerCase()) return false;
    final today = DateTime(now.year, now.month, now.day);
    if (b['targetUpcomingTrip'] == true &&
        (nextTripStart == null || nextTripStart.isBefore(today))) {
      return false;
    }
    if (b['targetProGate7d'] == true &&
        (lastProGateAt == null ||
            now.difference(lastProGateAt) > proGateWindow)) {
      return false;
    }
    return true;
  }

  static String _language(Map<String, dynamic> b) =>
      (b['targetLanguage']?.toString() ?? '').trim().toLowerCase();
}
