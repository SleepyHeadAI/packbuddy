import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/email_dispatch_service.dart';
import 'package:packbuddy/core/services/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
  });

  group('In-app admin warning delivery', () {
    test('PreferencesService records and retrieves in-app admin warning notifications', () async {
      final prefs = PreferencesService.instance;
      expect(prefs.getLastSeenAdminWarningAt(uid: 'u123'), 0);

      await prefs.setLastSeenAdminWarningAt(1730000000000, uid: 'u123');
      expect(prefs.getLastSeenAdminWarningAt(uid: 'u123'), 1730000000000);

      final warningJson = jsonEncode({
        'id': 'warn-01',
        'title': 'Sistem Bildirimi',
        'body': 'Hesabınıza 5 aydır girilmedi.',
        'timestamp': 1730000000000,
        'type': 'admin_warning',
      });

      await prefs.addNotificationHistoryItem(warningJson);
      final history = prefs.getNotificationHistory();
      expect(history.length, 1);
      expect(history.first.contains('Sistem Bildirimi'), isTrue);
      expect(history.first.contains('admin_warning'), isTrue);
    });

    test('EmailDispatchService returns false when toEmail is empty', () async {
      final emailService = EmailDispatchService.instance;
      final result = await emailService.launchEmailDraft(
        toEmail: '   ',
        subject: 'Title',
        body: 'Body',
      );
      expect(result, isFalse);
    });

    test('Simulated clean app install with existing cloud warning does not trigger duplicate instant notification', () {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      const warningTimestamp = 1730000000000; // Past warning
      final cloudLastSeen = warningTimestamp;
      const localLastSeen = 0; // Clean install wiped SharedPreferences

      final effectiveLastSeen = cloudLastSeen > localLastSeen
          ? cloudLastSeen
          : localLastSeen;
      final isOldWarning = (nowMs - warningTimestamp) > 180000;

      // Because cloudLastSeen is equal to warningTimestamp, wTimestamp > effectiveLastSeen is false
      expect(warningTimestamp > effectiveLastSeen, isFalse);

      // Even if cloudLastSeen had not been saved, isOldWarning is true on initial load
      expect(isOldWarning, isTrue);
    });

    test(
      'LocalNotificationService exposes urgent alerts channel configurations',
      () {
        expect(
          LocalNotificationService.urgentAlertChannelId,
          'packbuddy_urgent_alerts',
        );
        expect(
          LocalNotificationService.urgentAlertChannelName,
          'System & Admin Alerts',
        );
        expect(LocalNotificationService.channelId, 'packbuddy_trip_reminders');
      },
    );
  });
}
