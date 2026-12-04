import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/services/admin_warning_delivery.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notification_dedup_test.dart' show MockNotificationServiceForBroadcast;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const uid = 'u1';
  final sessionStart = DateTime(2026, 12, 4, 12);
  late FakeFirebaseFirestore firestore;
  late MockNotificationServiceForBroadcast tray;

  /// Reinstall / new device: the local "seen" cache starts empty.
  Future<void> freshInstall() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
  }

  DocumentReference<Map<String, dynamic>> record(String id) =>
      firestore.doc('users/$uid/notifications/$id');

  /// adminSendUserNotice: notifications doc + the `latestAdminWarning` mirror.
  Future<Map<String, dynamic>> send(String id, Duration age) async {
    final warning = {
      'id': id,
      'title': 'Title $id',
      'message': 'Message $id',
      'type': 'general',
      'timestamp': sessionStart.subtract(age).millisecondsSinceEpoch,
    };
    await record(id).set({...warning, 'read': false});
    return warning;
  }

  Future<void> deliver(
    Map<String, dynamic> warning, {
    int cloudLastSeen = 0,
  }) async {
    await AdminWarningDelivery.handleLatest(
      firestore: firestore,
      uid: uid,
      warning: warning,
      cloudLastSeen: cloudLastSeen,
      sessionStart: sessionStart,
      notifications: () => tray,
    );
    await Future<void>.delayed(Duration.zero); // un-awaited server stamps
  }

  List<String> inbox() => PreferencesService.instance.getNotificationHistory();

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    tray = MockNotificationServiceForBroadcast();
    await freshInstall();
  });

  test('a shown warning is stamped deliveredAt and never notifies again after the local cache is wiped', () async {
    final warning = await send('w1', const Duration(hours: 1));

    await deliver(warning);
    expect(tray.displayedNotifications, hasLength(1));
    expect(
      (await record('w1').get()).data()![AdminWarningDelivery.deliveredAt],
      isNotNull,
    );

    await freshInstall();
    await deliver(warning); // no cloud lastSeen marker either
    await deliver(warning);
    expect(tray.displayedNotifications, hasLength(1));
    expect(inbox().single, contains('w1')); // still in the in-app inbox
  });

  test(
    'clean install: a warning older than 24 h only goes to the inbox',
    () async {
      final warning = await send('old', const Duration(hours: 25));

      await deliver(warning);
      expect(tray.displayedNotifications, isEmpty);
      expect(inbox().single, contains('old'));
      expect(
        (await record('old').get()).data()![AdminWarningDelivery.deliveredAt],
        isNull,
      );
    },
  );

  test('dismissed, read and withdrawn warnings never notify', () async {
    // Sent in this order, each one newer than the last (as latestAdminWarning moves on).
    final dismissed = await send('dismissed', const Duration(hours: 3));
    await record('dismissed')
        .update({AdminWarningDelivery.dismissedAt: Timestamp.now()});
    final read = await send('read', const Duration(hours: 2));
    await record('read').update({'read': true});
    final withdrawn = await send('withdrawn', const Duration(hours: 1));
    await record('withdrawn').delete();

    await deliver(dismissed);
    await deliver(read);
    await deliver(withdrawn);
    expect(tray.displayedNotifications, isEmpty);
    expect(inbox().single, contains('read'));
    expect((await record('withdrawn').get()).exists, isFalse);
  });

  test(
    'a warning shown by the push handler gets its server state backfilled',
    () async {
      final warning = await send('p1', const Duration(minutes: 5));
      await PreferencesService.instance.markNotificationDelivered('p1');

      await deliver(warning);
      expect(tray.displayedNotifications, isEmpty);
      expect(
        (await record('p1').get()).data()![AdminWarningDelivery.deliveredAt],
        isNotNull,
      );
      expect(
        (await firestore.doc('users/$uid').get())
            .data()!['lastSeenAdminWarningAt'],
        warning['timestamp'],
      );
    },
  );
}
