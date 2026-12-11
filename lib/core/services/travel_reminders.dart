import 'dart:convert';

import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/utils/currency_formatter.dart';
import 'package:packbuddy/core/utils/date_formatter.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/itinerary/domain/itinerary_item.dart';
import 'package:packbuddy/features/vault/domain/document.dart';

import 'notification_service.dart';
import 'preferences_service.dart';

/// Phase 5 reminder kinds, each with its own settings switch and [ReminderIds] range.
enum ReminderKind {
  documentExpiry('packbuddy_document_expiry_reminders_enabled'),
  activity('packbuddy_activity_reminders_enabled'),
  budget('packbuddy_budget_alerts_enabled');

  const ReminderKind(this.prefKey);
  final String prefKey;
}

/// Offline reminders for document expiry, activity start times and budget thresholds.
/// Every sync first cancels the record's own ids, so add / edit / delete stay consistent.
class TravelReminders {
  final INotificationService _notifications;
  final PreferencesService _prefs;
  final DateTime Function() _now;

  TravelReminders(
    this._notifications, {
    PreferencesService? prefs,
    DateTime Function()? clock,
  }) : _prefs = prefs ?? PreferencesService.instance,
       _now = clock ?? DateTime.now;

  /// Days before expiry; the index is the id slot ([ReminderIds.document]).
  static const List<int> documentLeadDays = [Document.expirySoonDays, 7];
  static const int documentReminderHour = 9;

  /// Minutes before an activity's start; 0 = off.
  static const List<int> activityLeadOptions = [0, 15, 30, 60];
  static const int defaultActivityLeadMinutes = 30;

  bool _enabled(ReminderKind kind) => _prefs.isReminderEnabled(kind.prefKey);

  // ---------------------------------------------------------------- documents

  /// Future reminder times of [doc]: 09:00 local, [documentLeadDays] before expiry.
  static List<({int id, DateTime when, int daysLeft})> documentSchedule(
    Document doc,
    DateTime now,
  ) {
    final expiry = doc.expiryDate;
    if (expiry == null || doc.isDeleted) return const [];
    return [
      for (var slot = 0; slot < documentLeadDays.length; slot++)
        (
          id: ReminderIds.document(doc.id, slot),
          when: DateTime(
            expiry.year,
            expiry.month,
            expiry.day - documentLeadDays[slot],
            documentReminderHour,
          ),
          daysLeft: documentLeadDays[slot],
        ),
    ].where((r) => r.when.isAfter(now)).toList();
  }

  static List<int> _documentIds(String docId) => [
    for (var slot = 0; slot < documentLeadDays.length; slot++)
      ReminderIds.document(docId, slot),
  ];

  Future<void> cancelDocument(String docId) =>
      _notifications.cancelIds(_documentIds(docId));

  Future<void> syncDocument(Document doc) async {
    await cancelDocument(doc.id);
    if (_enabled(ReminderKind.documentExpiry)) await _scheduleDocument(doc);
  }

  /// Full resync: also drops reminders of documents that no longer exist on this device.
  Future<void> resyncDocuments(Iterable<Document> docs) async {
    await _notifications.cancelIdRange(
      ReminderIds.documentStart,
      ReminderIds.documentEnd,
    );
    if (!_enabled(ReminderKind.documentExpiry)) return;
    for (final doc in docs) {
      await _scheduleDocument(doc);
    }
  }

  Future<void> _scheduleDocument(Document doc) async {
    final l10n = appL10nFor();
    final date = AppDateFormatter.formatYMMMd(
      doc.expiryDate ?? _now(),
      locale: l10n.localeName,
    );
    for (final r in documentSchedule(doc, _now())) {
      await _notifications.scheduleReminder(
        id: r.id,
        when: r.when,
        title: l10n.notificationDocumentExpiryTitle(doc.title),
        body: l10n.notificationDocumentExpiryBody(r.daysLeft, date),
        payload: 'vault:${doc.id}',
      );
    }
  }

  // --------------------------------------------------------------- activities

  /// Local start of an activity (`date` yyyy-MM-dd + `time` HH:mm), or null without a time.
  /// Older rows store a range ("09:30 - 11:00") in `time`: its start counts.
  static DateTime? activityStart(ItineraryItem item) {
    final day = DateTime.tryParse(item.date);
    final match = RegExp(r'^\s*(\d{1,2}):(\d{2})').firstMatch(item.time ?? '');
    if (day == null || match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) return null;
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  int activityLeadMinutes(String itemId) =>
      _prefs.getActivityReminderMinutes(itemId) ?? defaultActivityLeadMinutes;

  /// When to remind about [item], or null (no time, off, done, deleted or already past).
  static DateTime? activityReminderTime(
    ItineraryItem item,
    int leadMinutes,
    DateTime now,
  ) {
    final start = activityStart(item);
    if (start == null ||
        leadMinutes <= 0 ||
        item.isCompleted ||
        item.isDeleted) {
      return null;
    }
    final when = start.subtract(Duration(minutes: leadMinutes));
    return when.isAfter(now) ? when : null;
  }

  Future<void> cancelActivity(String itemId) =>
      _notifications.cancelIds([ReminderIds.activity(itemId)]);

  Future<void> syncActivities(Iterable<ItineraryItem> items) async {
    for (final item in items) {
      await cancelActivity(item.id);
      if (_enabled(ReminderKind.activity)) await _scheduleActivity(item);
    }
  }

  /// Full resync over every activity this device can see (drops deleted trips / items too).
  Future<void> resyncActivities(Iterable<ItineraryItem> items) async {
    await _notifications.cancelIdRange(
      ReminderIds.activityStart,
      ReminderIds.activityEnd,
    );
    if (!_enabled(ReminderKind.activity)) return;
    for (final item in items) {
      await _scheduleActivity(item);
    }
  }

  Future<void> _scheduleActivity(ItineraryItem item) async {
    final when = activityReminderTime(
      item,
      activityLeadMinutes(item.id),
      _now(),
    );
    if (when == null) return;
    final l10n = appL10nFor();
    final time = item.time!
        .split('-')
        .first
        .trim(); // start of a legacy "09:30 - 11:00" range
    final place = item.location?.trim() ?? '';
    await _notifications.scheduleReminder(
      id: ReminderIds.activity(item.id),
      when: when,
      title: l10n.notificationActivityTitle(item.title),
      body: place.isEmpty
          ? l10n.notificationActivityBody(time)
          : l10n.notificationActivityBodyWithPlace(time, place),
      payload: 'trip:${item.tripId}',
    );
  }

  // ---------------------------------------------------------- trip chain (O1)

  /// Days before departure of the packing reminders, at [documentReminderHour].
  static const List<int> packingLeadDays = [7, 3, 1];
  static const int tripDayHour = 8;
  static const int recapHour = 10;
  static const int _chainSlots = 5;

  /// Future steps of [trip]'s chain. Slots 0-2: packing (7 / 3 / 1 days before), 3: trip-day
  /// morning (opens the vault), 4: the day after the trip ends (offers the recap card).
  static List<({int id, DateTime when, int slot})> tripChainSchedule(
    Trip trip,
    DateTime now,
  ) {
    if (trip.isDeleted) return const [];
    final s = trip.startDate, e = trip.endDate;
    final times = [
      for (final d in packingLeadDays)
        DateTime(s.year, s.month, s.day - d, documentReminderHour),
      DateTime(s.year, s.month, s.day, tripDayHour),
      DateTime(e.year, e.month, e.day + 1, recapHour),
    ];
    return [
      for (var slot = 0; slot < times.length; slot++)
        if (times[slot].isAfter(now))
          (
            id: ReminderIds.tripChain(trip.id, slot),
            when: times[slot],
            slot: slot,
          ),
    ];
  }

  Future<void> cancelTripChain(String tripId) => _notifications.cancelIds([
    for (var slot = 0; slot < _chainSlots; slot++)
      ReminderIds.tripChain(tripId, slot),
  ]);

  /// (Re)schedules [trip]'s chain with its packing progress now ([packed] of [total]), so the
  /// text matches the list; callers resync whenever the list changes. [vaultDocId]: the trip's
  /// ticket in the vault, opened on the trip day. Follows the packing reminders switch.
  Future<void> syncTripChain(
    Trip trip, {
    required int packed,
    required int total,
    String? vaultDocId,
  }) async {
    await cancelTripChain(trip.id);
    if (!_prefs.isPackingRemindersEnabled()) return;
    final l10n = appL10nFor();
    final place = trip.destination.trim().isNotEmpty
        ? trip.destination.trim()
        : trip.title;
    final left = total - packed < 0 ? 0 : total - packed;
    for (final r in tripChainSchedule(trip, _now())) {
      final (title, body, payload) = switch (r.slot) {
        < 3 => (
          l10n.notificationTripCountdownTitle(packingLeadDays[r.slot], place),
          total == 0
              ? l10n.notificationPackingEmptyBody
              : left == 0
              ? l10n.notificationPackingDoneBody
              : l10n.notificationPackingLeftBody(left),
          'trip:${trip.id}',
        ),
        3 => (
          l10n.notificationTripDayTitle(place),
          l10n.notificationTripDayBody,
          'vault:${vaultDocId ?? ''}',
        ),
        _ => (
          l10n.notificationRecapTitle(place),
          l10n.notificationRecapBody,
          'recap:${trip.id}',
        ),
      };
      await _notifications.scheduleReminder(
        id: r.id,
        when: r.when,
        title: title,
        body: body,
        payload: payload,
      );
    }
  }

  // ------------------------------------------------------------------- budget

  /// Threshold reached by [spent] against [budget]: 0, 80 or 100 (integer math, no float drift).
  static int budgetLevel(double spent, double budget) {
    if (budget <= 0) return 0;
    if (spent >= budget) return 100;
    return spent * 5 >= budget * 4 ? 80 : 0;
  }

  /// Anti-spam: a threshold is announced once. Dropping below it, or raising the limit, re-arms it.
  /// Returns the level to remember and the threshold to announce (null = stay quiet).
  static ({int level, int? announce}) budgetAlert({
    required double spent,
    required double budget,
    required int lastLevel,
    required double lastBudget,
  }) {
    final level = budgetLevel(spent, budget);
    final armedAbove = budget > lastBudget ? 0 : lastLevel;
    return (level: level, announce: level > armedAbove ? level : null);
  }

  /// A trip whose last day is before today: its thresholds are recorded but never announced.
  static bool tripEnded(Trip trip, DateTime now) {
    final end = trip.endDate;
    return DateTime(
      end.year,
      end.month,
      end.day,
    ).isBefore(DateTime(now.year, now.month, now.day));
  }

  /// [spent] is the trip-currency total of expenses only (settlements are not spending).
  Future<void> evaluateBudget(Trip trip, double spent) async {
    final budget = trip.budgetLimit ?? 0;
    final last = _prefs.getBudgetAlertState(trip.id);
    final result = budgetAlert(
      spent: spent,
      budget: budget,
      lastLevel: last.level,
      lastBudget: last.limit,
    );
    if (result.level != last.level || budget != last.limit) {
      await _prefs.setBudgetAlertState(trip.id, result.level, budget);
    }
    final announce = result.announce;
    if (announce == null ||
        !_enabled(ReminderKind.budget) ||
        tripEnded(trip, _now())) {
      return;
    }

    final l10n = appL10nFor();
    String money(double v) => CurrencyFormatter.format(
      v,
      currency: trip.defaultCurrency,
      locale: l10n.localeName,
    );
    final title = announce == 100
        ? l10n.notificationBudgetExceededTitle(trip.title)
        : l10n.notificationBudget80Title(trip.title);
    final body = l10n.notificationBudgetBody(money(spent), money(budget));
    await _notifications.showInstantNotification(
      id: ReminderIds.budget(trip.id, announce == 100 ? 1 : 0),
      title: title,
      body: body,
      payload: 'trip:${trip.id}',
    );
    await _prefs.addNotificationHistoryItem(
      jsonEncode({
        'id': 'budget_${trip.id}_${announce}_${_now().millisecondsSinceEpoch}',
        'title': title,
        'body': body,
        'timestamp': _now().millisecondsSinceEpoch,
        'type': 'reminder',
      }),
    );
  }
}
