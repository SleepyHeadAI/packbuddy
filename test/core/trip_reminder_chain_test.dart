// O1: trip notification chain (7 / 3 / 1 days before with packing progress, trip-day vault,
// recap the day after).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:packbuddy/core/services/notification_service.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/travel_reminders.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

final _now = DateTime(2026, 12, 1, 12);
final _en = lookupAppLocalizations(const Locale('en'));
final _tr = lookupAppLocalizations(const Locale('tr'));

Trip _trip({DateTime? start, DateTime? end}) => Trip(
  id: 't1',
  userId: 'me',
  title: 'Rome trip',
  destination: 'Roma',
  startDate: start ?? DateTime(2026, 12, 20),
  endDate: end ?? DateTime(2026, 12, 27),
  defaultCurrency: 'EUR',
  createdAt: _now,
  updatedAt: _now,
);

void main() {
  late FakeNotificationService notifications;
  late TravelReminders reminders;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
    notifications = FakeNotificationService();
    reminders = TravelReminders(notifications, clock: () => _now);
  });

  test(
    'schedule: 7 / 3 / 1 days at 09:00, trip day 08:00, day after 10:00',
    () {
      final steps = TravelReminders.tripChainSchedule(_trip(), _now);
      expect(steps.map((s) => s.when), [
        DateTime(2026, 12, 13, 9),
        DateTime(2026, 12, 17, 9),
        DateTime(2026, 12, 19, 9),
        DateTime(2026, 12, 20, 8),
        DateTime(2026, 12, 28, 10),
      ]);
      expect(steps.map((s) => s.id).toSet(), hasLength(5));
      for (final s in steps) {
        expect(s.id, greaterThanOrEqualTo(ReminderIds.tripChainStart));
        expect(s.id, lessThan(ReminderIds.tripChainEnd));
      }
      // Two days out: only the 1-day, trip-day and recap steps are still ahead.
      final late = TravelReminders.tripChainSchedule(
        _trip(start: DateTime(2026, 12, 3), end: DateTime(2026, 12, 5)),
        _now,
      );
      expect(late.map((s) => s.slot), [2, 3, 4]);
    },
  );

  test(
    'texts follow packing progress; payloads open trip, vault, recap',
    () async {
      await reminders.syncTripChain(
        _trip(),
        packed: 3,
        total: 8,
        vaultDocId: 'doc9',
      );
      final r = notifications.reminders.values.toList()
        ..sort((a, b) => a.when.compareTo(b.when));
      expect(r, hasLength(5));
      expect(r[0].title, _en.notificationTripCountdownTitle(7, 'Roma'));
      expect(r[0].body, _en.notificationPackingLeftBody(5));
      expect(r[2].title, _en.notificationTripCountdownTitle(1, 'Roma'));
      expect(r[0].payload, 'trip:t1');
      expect(r[3].title, _en.notificationTripDayTitle('Roma'));
      expect(r[3].payload, 'vault:doc9');
      expect(r[4].title, _en.notificationRecapTitle('Roma'));
      expect(r[4].payload, 'recap:t1');

      await reminders.syncTripChain(_trip(), packed: 8, total: 8);
      final done = notifications.reminders.values.toList()
        ..sort((a, b) => a.when.compareTo(b.when));
      expect(done, hasLength(5), reason: 'resync replaces, never duplicates');
      expect(done[0].body, _en.notificationPackingDoneBody);
      expect(done[3].payload, 'vault:');

      await reminders.syncTripChain(_trip(), packed: 0, total: 0);
      expect(
        notifications.reminders.values.first.body,
        _en.notificationPackingEmptyBody,
      );
    },
  );

  test('plural forms are correct in Turkish and English', () {
    expect(
      _en.notificationPackingLeftBody(1),
      isNot(_en.notificationPackingLeftBody(2)),
    );
    expect(_tr.notificationTripCountdownTitle(1, 'Roma'), contains('Roma'));
    expect(_tr.notificationTripCountdownTitle(3, 'Roma'), contains('3'));
  });

  test('the packing reminders switch turns the whole chain off', () async {
    await reminders.syncTripChain(_trip(), packed: 0, total: 4);
    expect(notifications.reminders, hasLength(5));
    await PreferencesService.instance.setPackingRemindersEnabled(false);
    await reminders.syncTripChain(_trip(), packed: 0, total: 4);
    expect(notifications.reminders, isEmpty);
  });
}
