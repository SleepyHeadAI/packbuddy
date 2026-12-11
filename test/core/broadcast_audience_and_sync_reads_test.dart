// O10: extended broadcast audiences (consent only) and the per-day sync read meter.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:packbuddy/core/services/broadcast_audience.dart';
import 'package:packbuddy/core/services/preferences_service.dart';

final _now = DateTime(2026, 12, 11, 12);

bool _match(
  Map<String, dynamic> b, {
  bool isPro = false,
  bool consent = true,
  String language = 'de',
  DateTime? nextTrip,
  DateTime? gate,
}) => BroadcastAudience.matches(
  b,
  isPro: isPro,
  analyticsConsent: consent,
  language: language,
  now: _now,
  nextTripStart: nextTrip,
  lastProGateAt: gate,
);

void main() {
  test('plan audiences keep working without consent', () {
    expect(_match({'targetAudience': 'all'}, consent: false), isTrue);
    expect(_match({'targetAudience': 'free_only'}, isPro: true), isFalse);
    expect(_match({'targetAudience': 'pro_only'}), isFalse);
    expect(_match({'targetLanguage': ''}, consent: false), isTrue);
  });

  test('extended filters reach only consenting users that match', () {
    final b = {
      'targetLanguage': 'DE',
      'targetUpcomingTrip': true,
      'targetProGate7d': true,
    };
    final trip = DateTime(2026, 12, 20);
    final gate = _now.subtract(const Duration(days: 2));
    expect(_match(b, nextTrip: trip, gate: gate), isTrue);
    expect(_match(b, consent: false, nextTrip: trip, gate: gate), isFalse);
    expect(_match(b, language: 'tr', nextTrip: trip, gate: gate), isFalse);
    expect(_match(b, gate: gate), isFalse, reason: 'no upcoming trip');
    expect(
      _match({'targetUpcomingTrip': true}, nextTrip: DateTime(2026, 12, 11)),
      isTrue,
      reason: 'a trip starting today counts',
    );
    expect(
      _match({
        'targetProGate7d': true,
      }, gate: _now.subtract(const Duration(days: 8))),
      isFalse,
    );
  });

  test('sync read meter keeps today and the finished day before', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();
    expect(prefs.getSyncReads('u1'), isEmpty);
    await prefs.addSyncReads('u1', 40, DateTime.utc(2026, 12, 10, 9));
    await prefs.addSyncReads('u1', 2, DateTime.utc(2026, 12, 10, 22));
    expect(prefs.getSyncReads('u1'), {'day': '2026-12-10', 'docs': 42});
    await prefs.addSyncReads('u1', 7, DateTime.utc(2026, 12, 11, 1));
    expect(prefs.getSyncReads('u1'), {
      'day': '2026-12-11',
      'docs': 7,
      'prevDay': '2026-12-10',
      'prevDocs': 42,
    });
    expect(prefs.getSyncReads('u2'), isEmpty, reason: 'per account');
  });
}
