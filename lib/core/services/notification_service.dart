import 'package:flutter/material.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';

import 'preferences_service.dart';
import 'push_notification_service.dart';
import 'travel_reminders.dart';

/// Abstract contract for the Smart Notification System in PackBuddy.
/// Decouples UI and business logic from the underlying notification engine
/// (Local Notifications, Firebase Cloud Messaging, OneSignal, etc.).
abstract class INotificationService {
  /// Initializes background receivers, channels, and timezone databases.
  Future<void> initialize();

  /// Requests notification permissions gracefully for iOS and Android 13+.
  Future<bool> requestPermissions();

  /// Schedules smart packing reminders (48 hours & 24 hours prior to departure).
  Future<void> scheduleTripReminder(Trip trip);

  /// Cancels all scheduled packing reminders associated with a specific trip.
  Future<void> cancelReminder(String tripId);

  /// Cancels all scheduled notifications across the entire app.
  Future<void> cancelAll();

  /// Reschedules packing reminders for all active upcoming trips.
  Future<void> syncAllTripReminders(List<Trip> trips);

  /// Displays an immediate high-priority alert notification banner
  Future<void> showInstantNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  });

  /// Schedules a one-off reminder on the reminders channel. A time not in the future is ignored.
  Future<void> scheduleReminder({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    String? payload,
  });

  /// Cancels the given notification ids.
  Future<void> cancelIds(Iterable<int> ids);

  /// Cancels every *scheduled* notification whose id is in [start, end) (see [ReminderIds]).
  Future<void> cancelIdRange(int start, int end);
}

/// Notification id spaces (Android ids are 32-bit). Each reminder kind owns a disjoint range, so
/// one kind can be cancelled or resynced without touching the others.
abstract final class ReminderIds {
  /// 48 h / 24 h packing reminders ([LocalNotificationService.generateNotificationId]). Instant
  /// alerts also hash into this range, but they are never pending, so range cancels skip them.
  static const int tripStart = 0;
  static const int tripEnd = 1000000000;
  static const int documentStart = 1000000000;
  static const int documentEnd = 1100000000;
  static const int activityStart = 1100000000;
  static const int activityEnd = 1200000000;
  static const int budgetStart = 1200000000;
  static const int budgetEnd = 1300000000;

  /// Up to 10 reminders per document; [slot] is the index of the lead time.
  static int document(String docId, int slot) =>
      _id('doc:$docId', documentStart, documentEnd, 10, slot);

  static int activity(String itemId) =>
      _id('act:$itemId', activityStart, activityEnd, 1, 0);

  /// [slot] 0 = 80 % reached, 1 = budget exceeded.
  static int budget(String tripId, int slot) =>
      _id('bud:$tripId', budgetStart, budgetEnd, 10, slot);

  static int _id(String key, int start, int end, int slots, int slot) =>
      start + (_fnv1a(key) % ((end - start) ~/ slots)) * slots + slot;

  /// FNV-1a: stable across runs and platforms, unlike `String.hashCode`.
  static int _fnv1a(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return h;
  }
}

/// Production implementation of [INotificationService] powered by
/// `flutter_local_notifications` and `timezone`.
class LocalNotificationService implements INotificationService {
  final FlutterLocalNotificationsPlugin _plugin;
  final PreferencesService _prefs;
  bool _isInitialized = false;

  LocalNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    PreferencesService? preferencesService,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _prefs = preferencesService ?? PreferencesService.instance;

  /// Android notification channel identifiers
  static const String channelId = 'packbuddy_trip_reminders';
  static const String channelName = 'Trip Packing Reminders';
  static const String channelDescription =
      'Smart notifications and packing reminders before trip departure';

  static const String urgentAlertChannelId = 'packbuddy_urgent_alerts';
  static const String urgentAlertChannelName = 'System & Admin Alerts';
  static const String urgentAlertChannelDescription =
      'Important account, security, and administrative alerts';

  // Channel names/descriptions above are English fallbacks; the user-visible
  // values shown in Android system settings come from the app language.
  static AppLocalizations get _l10n => appL10nFor();

  /// Generates a deterministic, positive 31-bit integer notification ID
  /// from the trip UUID and the reminder offset in hours.
  @visibleForTesting
  int generateNotificationId(String tripId, int hoursBefore) {
    final rawHash = '$tripId:$hoursBefore'.hashCode;
    return rawHash.abs() % 1000000000;
  }

  @override
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // 1. Initialize Timezone database
      tz.initializeTimeZones();
      try {
        final tzInfo = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
      } catch (e) {
        debugPrint('[LocalNotificationService] FlutterTimezone notice: $e');
        try {
          final fallbackName = DateTime.now().timeZoneName;
          tz.setLocalLocation(tz.getLocation(fallbackName));
        } catch (_) {
          // Fallback: tz.local remains initialized to default/UTC
        }
      }

      // 2. Platform initialization settings
      const androidSettings = AndroidInitializationSettings(
        '@drawable/ic_notification',
      );
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          debugPrint(
            '[LocalNotificationService] Notification tapped: ${response.payload}',
          );
          PushNotificationService.handlePayloadRoute(response.payload);
        },
      );

      // 3. Pre-create high-priority notification channels on Android
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        final l10n = _l10n;
        final urgentChannel = AndroidNotificationChannel(
          urgentAlertChannelId,
          l10n.notificationChannelAlertsName,
          description: l10n.notificationChannelAlertsDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          enableLights: true,
        );
        final reminderChannel = AndroidNotificationChannel(
          channelId,
          l10n.notificationChannelRemindersName,
          description: l10n.notificationChannelRemindersDescription,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        );
        try {
          await androidPlugin.createNotificationChannel(urgentChannel);
          await androidPlugin.createNotificationChannel(reminderChannel);
        } catch (e) {
          debugPrint(
            '[LocalNotificationService] Error creating notification channels: $e',
          );
        }
      }

      _isInitialized = true;

      // 4. Gracefully request runtime permissions for Android 13+ and iOS
      await requestPermissions();
    } catch (e) {
      debugPrint(
        '[LocalNotificationService] Initialization error (continuing gracefully): $e',
      );
    }
  }

  @override
  Future<bool> requestPermissions() async {
    try {
      bool granted = false;

      // Android 13+ (API 33+) runtime permissions
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidImpl != null) {
        final androidGranted = await androidImpl
            .requestNotificationsPermission();
        granted = androidGranted ?? false;
      }

      // iOS Darwin permissions
      final iosImpl = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (iosImpl != null) {
        final iosGranted = await iosImpl.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        granted = iosGranted ?? false;
      }

      return granted;
    } catch (e) {
      debugPrint('[LocalNotificationService] requestPermissions error: $e');
      return false;
    }
  }

  @override
  Future<void> scheduleTripReminder(Trip trip) async {
    // 1. Check user preference
    if (!_prefs.isPackingRemindersEnabled()) {
      return;
    }

    if (!_isInitialized) {
      await initialize();
    }

    final now = DateTime.now();

    // 2. Schedule 48-Hour Reminder
    final reminder48 = trip.startDate.subtract(const Duration(hours: 48));
    if (reminder48.isAfter(now)) {
      await _scheduleSingleReminder(
        id: generateNotificationId(trip.id, 48),
        scheduledDate: reminder48,
        title: _get48hTitle(trip),
        body: _get48hBody(trip),
        payload: 'trip:${trip.id}',
      );
    }

    // 3. Schedule 24-Hour Reminder
    final reminder24 = trip.startDate.subtract(const Duration(hours: 24));
    if (reminder24.isAfter(now)) {
      await _scheduleSingleReminder(
        id: generateNotificationId(trip.id, 24),
        scheduledDate: reminder24,
        title: _get24hTitle(trip),
        body: _get24hBody(trip),
        payload: 'trip:${trip.id}',
      );
    }
  }

  @override
  Future<void> cancelReminder(String tripId) async {
    try {
      await _plugin.cancel(id: generateNotificationId(tripId, 48));
      await _plugin.cancel(id: generateNotificationId(tripId, 24));
    } catch (e) {
      debugPrint(
        '[LocalNotificationService] cancelReminder error for $tripId: $e',
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('[LocalNotificationService] cancelAll error: $e');
    }
  }

  @override
  Future<void> syncAllTripReminders(List<Trip> trips) async {
    // Only the packing range: document / activity reminders must survive a trip resync.
    await cancelIdRange(ReminderIds.tripStart, ReminderIds.tripEnd);
    if (!_prefs.isPackingRemindersEnabled()) return;

    for (final trip in trips) {
      if (!trip.isDeleted) {
        await scheduleTripReminder(trip);
      }
    }
  }

  @override
  Future<void> showInstantNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_isInitialized) {
      await initialize();
    }
    final l10n = _l10n;
    final androidDetails = AndroidNotificationDetails(
      urgentAlertChannelId,
      l10n.notificationChannelAlertsName,
      channelDescription: l10n.notificationChannelAlertsDescription,
      importance: Importance.max,
      priority: Priority.max,
      fullScreenIntent: false,
      playSound: true,
      enableVibration: true,
      enableLights: true,
      visibility: NotificationVisibility.public,
      ticker: l10n.notificationDefaultTitle,
      icon: '@drawable/ic_notification',
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    final details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint(
        '[LocalNotificationService] showInstantNotification error: $e',
      );
    }
  }

  @override
  Future<void> scheduleReminder({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!when.isAfter(DateTime.now())) return;
    if (!_isInitialized) await initialize();
    await _scheduleSingleReminder(
      id: id,
      scheduledDate: when,
      title: title,
      body: body,
      payload: payload ?? '',
    );
  }

  @override
  Future<void> cancelIds(Iterable<int> ids) async {
    for (final id in ids) {
      try {
        await _plugin.cancel(id: id);
      } catch (e) {
        debugPrint('[LocalNotificationService] cancel #$id error: $e');
      }
    }
  }

  @override
  Future<void> cancelIdRange(int start, int end) async {
    try {
      final pending = await _plugin.pendingNotificationRequests();
      await cancelIds(
        pending.map((p) => p.id).where((id) => id >= start && id < end),
      );
    } catch (e) {
      debugPrint('[LocalNotificationService] cancelIdRange error: $e');
    }
  }

  Future<void> _scheduleSingleReminder({
    required int id,
    required DateTime scheduledDate,
    required String title,
    required String body,
    required String payload,
  }) async {
    try {
      final l10n = _l10n;
      final androidDetails = AndroidNotificationDetails(
        channelId,
        l10n.notificationChannelRemindersName,
        channelDescription: l10n.notificationChannelRemindersDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@drawable/ic_notification',
      );

      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      final tzDateTime = _convertToTzDateTime(scheduledDate);

      try {
        await _plugin.zonedSchedule(
          id: id,
          scheduledDate: tzDateTime,
          notificationDetails: notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: title,
          body: body,
          payload: payload,
        );
      } catch (scheduleError) {
        debugPrint(
          '[LocalNotificationService] Inexact alarm schedule notice: $scheduleError',
        );
      }
    } catch (e) {
      debugPrint(
        '[LocalNotificationService] Failed to schedule notification #$id: $e',
      );
    }
  }

  tz.TZDateTime _convertToTzDateTime(DateTime dateTime) {
    try {
      return tz.TZDateTime.from(dateTime, tz.local);
    } catch (_) {
      return tz.TZDateTime.from(dateTime.toUtc(), tz.UTC);
    }
  }

  // --- Context-Aware Messaging ---

  AppLocalizations _getL10n() {
    final locale = _prefs.getLocale() ?? const Locale('en');
    try {
      return lookupAppLocalizations(locale);
    } catch (_) {
      return lookupAppLocalizations(const Locale('en'));
    }
  }

  String _get48hTitle(Trip trip) {
    return _getL10n().notification48hTitle(trip.destination);
  }

  String _get48hBody(Trip trip) {
    return _getL10n().notification48hBody(trip.destination);
  }

  String _get24hTitle(Trip trip) {
    return _getL10n().notification24hTitle;
  }

  String _get24hBody(Trip trip) {
    return _getL10n().notification24hBody(trip.destination);
  }
}

/// In-memory mock implementation of [INotificationService] for tests and headless runners.
class FakeNotificationService implements INotificationService {
  final List<String> scheduledTripIds = [];
  final List<String> cancelledTripIds = [];
  bool permissionsGranted = true;
  bool isAllCancelled = false;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermissions() async => permissionsGranted;

  @override
  Future<void> scheduleTripReminder(Trip trip) async {
    scheduledTripIds.add(trip.id);
  }

  @override
  Future<void> cancelReminder(String tripId) async {
    cancelledTripIds.add(tripId);
    scheduledTripIds.remove(tripId);
  }

  @override
  Future<void> cancelAll() async {
    isAllCancelled = true;
    scheduledTripIds.clear();
  }

  @override
  Future<void> syncAllTripReminders(List<Trip> trips) async {
    for (final trip in trips) {
      if (!trip.isDeleted) {
        await scheduleTripReminder(trip);
      }
    }
  }

  /// Instant alerts shown (budget thresholds), in order.
  final List<({int id, String title, String body, String? payload})>
  instantNotifications = [];

  /// Pending reminders by id ([scheduleReminder]).
  final Map<int, ({DateTime when, String title, String body, String? payload})>
  reminders = {};
  final List<(int, int)> cancelledRanges = [];

  @override
  Future<void> showInstantNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    instantNotifications.add((
      id: id,
      title: title,
      body: body,
      payload: payload,
    ));
  }

  @override
  Future<void> scheduleReminder({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    String? payload,
  }) async {
    reminders[id] = (when: when, title: title, body: body, payload: payload);
  }

  @override
  Future<void> cancelIds(Iterable<int> ids) async =>
      ids.forEach(reminders.remove);

  @override
  Future<void> cancelIdRange(int start, int end) async {
    cancelledRanges.add((start, end));
    reminders.removeWhere((id, _) => id >= start && id < end);
    if (start <= ReminderIds.tripStart && end >= ReminderIds.tripEnd) {
      scheduledTripIds.clear();
    }
  }
}

/// Global Riverpod Provider for [INotificationService]
final notificationServiceProvider = Provider<INotificationService>((ref) {
  final service = LocalNotificationService();
  service.initialize();
  return service;
});

/// StateNotifier managing the user's packing reminders toggle preference
class PackingRemindersNotifier extends StateNotifier<bool> {
  final INotificationService _notificationService;
  final PreferencesService _prefs;
  final Ref _ref;

  PackingRemindersNotifier(this._notificationService, this._prefs, this._ref)
    : super(_prefs.isPackingRemindersEnabled());

  Future<void> toggle(bool enabled) async {
    state = enabled;
    await _prefs.setPackingRemindersEnabled(enabled);

    if (enabled) {
      await _notificationService.requestPermissions();
      final trips = _ref.read(tripControllerProvider).trips;
      await _notificationService.syncAllTripReminders(trips);
    } else {
      // Packing reminders only; the other reminder kinds have their own switches.
      await _notificationService.cancelIdRange(
        ReminderIds.tripStart,
        ReminderIds.tripEnd,
      );
    }
  }
}

/// Settings switch of one Phase 5 reminder kind. Turning it off cancels that kind's range,
/// turning it on reschedules it from local data.
class ReminderToggleNotifier extends StateNotifier<bool> {
  final Ref _ref;
  final ReminderKind kind;

  ReminderToggleNotifier(this._ref, this.kind)
    : super(PreferencesService.instance.isReminderEnabled(kind.prefKey));

  Future<void> toggle(bool enabled) async {
    state = enabled;
    await PreferencesService.instance.setReminderEnabled(kind.prefKey, enabled);
    if (enabled) {
      await _ref.read(notificationServiceProvider).requestPermissions();
    }
    switch (kind) {
      case ReminderKind.documentExpiry:
        await _ref.read(vaultControllerProvider.notifier).syncExpiryReminders();
      case ReminderKind.activity:
        await _ref
            .read(tripControllerProvider.notifier)
            .syncActivityReminders();
      case ReminderKind.budget:
        break; // instant alerts only: nothing is scheduled ahead
    }
  }
}

final reminderToggleProvider =
    StateNotifierProvider.family<ReminderToggleNotifier, bool, ReminderKind>(
      (ref, kind) => ReminderToggleNotifier(ref, kind),
    );

/// Riverpod provider for packing reminders preference toggle
final packingRemindersProvider =
    StateNotifierProvider<PackingRemindersNotifier, bool>((ref) {
      final notificationService = ref.watch(notificationServiceProvider);
      return PackingRemindersNotifier(
        notificationService,
        PreferencesService.instance,
        ref,
      );
    });
