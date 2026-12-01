import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/notification_service.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';

class MockNotificationServiceForBroadcast implements INotificationService {
  final List<Map<String, dynamic>> displayedNotifications = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> scheduleTripReminder(Trip trip) async {}

  @override
  Future<void> cancelReminder(String tripId) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> scheduleReminder({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    String? payload,
  }) async {}

  @override
  Future<void> cancelIds(Iterable<int> ids) async {}

  @override
  Future<void> cancelIdRange(int start, int end) async {}

  @override
  Future<void> syncAllTripReminders(List<Trip> trips) async {}

  @override
  Future<void> showInstantNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    displayedNotifications.add({
      'id': id,
      'title': title,
      'body': body,
      'payload': payload,
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
  });

  group('Anti-Repeat Notification Deduplication Engine Tests', () {
    test('PreferencesService correctly tracks and prevents duplicate notifications', () async {
      final prefs = PreferencesService.instance;
      const notifId = 'warning_1715000000';

      expect(prefs.hasDeliveredNotification(notifId), isFalse);

      await prefs.markNotificationDelivered(notifId);
      expect(prefs.hasDeliveredNotification(notifId), isTrue);

      // Re-marking the same ID should not cause errors or duplicate entries
      await prefs.markNotificationDelivered(notifId);
      expect(prefs.hasDeliveredNotification(notifId), isTrue);
      expect(
        prefs.getDeliveredNotificationIds().where((id) => id == notifId).length,
        equals(1),
      );
    });

    test(
      'Simulated rapid successive delivery attempts only trigger 1 alert',
      () async {
        final prefs = PreferencesService.instance;
        final mockNotif = MockNotificationServiceForBroadcast();
        const testId = 'warning_fast_burst_99';

        int alertCount = 0;
        void onReceiveAlert() {
          if (!prefs.hasDeliveredNotification(testId)) {
            prefs.markNotificationDelivered(testId);
            mockNotif.showInstantNotification(
              id: 1234,
              title: 'Test Warning',
              body: 'Policy update',
            );
            alertCount++;
          }
        }

        // 5 rapid snapshot callbacks from Firestore / FCM
        onReceiveAlert();
        onReceiveAlert();
        onReceiveAlert();
        onReceiveAlert();
        onReceiveAlert();

        expect(alertCount, equals(1));
        expect(mockNotif.displayedNotifications.length, equals(1));
      },
    );

    test('Warning sent while app was closed is delivered upon start and never repeated', () async {
      final prefs = PreferencesService.instance;
      final mockNotif = MockNotificationServiceForBroadcast();
      const warningId = 'cloud_warning_sent_10_minutes_ago';

      // Verify not yet seen
      expect(prefs.hasDeliveredNotification(warningId), isFalse);

      // App cold start sync delivers it
      if (!prefs.hasDeliveredNotification(warningId)) {
        await prefs.markNotificationDelivered(warningId);
        await mockNotif.showInstantNotification(
          id: 555,
          title: 'Önemli Güvenlik Bildirimi',
          body: 'Hesap durumunuz güncellendi.',
          payload: 'admin_warning:$warningId',
        );
      }

      expect(mockNotif.displayedNotifications.length, equals(1));
      expect(
        mockNotif.displayedNotifications.first['title'],
        equals('Önemli Güvenlik Bildirimi'),
      );

      // Next app sync or app resume should NOT alert again
      if (!prefs.hasDeliveredNotification(warningId)) {
        await mockNotif.showInstantNotification(
          id: 555,
          title: 'Önemli Güvenlik Bildirimi',
          body: 'Hesap durumunuz güncellendi.',
        );
      }

      expect(mockNotif.displayedNotifications.length, equals(1));
    });
  });
}
