import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../l10n/app_l10n_lookup.dart';
import 'notification_service.dart';
import 'preferences_service.dart';

/// Lifecycle of the per-user admin warnings (`users/{uid}/notifications/{id}`, the newest one
/// mirrored in `users/{uid}.latestAdminWarning`). Two guards keep a warning out of the system
/// tray once it has been handled, also after a reinstall or on a new device:
///  1. server state: a record that carries `deliveredAt`, `dismissedAt` or `read: true`, or was
///     withdrawn by an admin (deleted), never raises a system notification again on any device;
///  2. clean install / first sign-in: with no local "seen" marker, a warning sent more than
///     [freshInstallMaxAge] before this session only goes to the in-app inbox.
class AdminWarningDelivery {
  AdminWarningDelivery._();

  static const freshInstallMaxAge = Duration(hours: 24);
  static const deliveredAt = 'deliveredAt';
  static const dismissedAt = 'dismissedAt';

  /// Withdrawn (null), delivered, dismissed or read: no system notification any more.
  static bool isSettled(Map<String, dynamic>? record) =>
      record == null ||
      record[deliveredAt] != null ||
      record[dismissedAt] != null ||
      record['read'] == true;

  /// Guard 2: nothing seen locally yet and the warning predates this session by over 24 h.
  static bool isStaleOnFreshInstall({
    required int localLastSeen,
    required int sentAtMs,
    required DateTime sessionStart,
  }) =>
      localLastSeen == 0 &&
      sessionStart.millisecondsSinceEpoch - sentAtMs >
          freshInstallMaxAge.inMilliseconds;

  /// Stamps [field] on the record with the server time. `update`, never `set`: a withdrawn record
  /// must not be recreated (that would also fire `userNotificationPush` again).
  static Future<void> stamp(
    FirebaseFirestore firestore,
    String uid,
    String id,
    String field,
  ) async {
    try {
      await firestore
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .doc(id)
          .update({field: FieldValue.serverTimestamp()});
    } catch (e) {
      debugPrint('[AdminWarningDelivery] $field not stamped on $id: $e');
    }
  }

  /// Handles `latestAdminWarning` from the user document snapshot ([cloudLastSeen] is the same
  /// document's `lastSeenAdminWarningAt`). Server writes are not awaited, so an offline device
  /// never blocks the snapshot listener.
  static Future<void> handleLatest({
    required FirebaseFirestore firestore,
    required String uid,
    required Map<dynamic, dynamic> warning,
    required int cloudLastSeen,
    required DateTime sessionStart,
    required INotificationService? Function() notifications,
  }) async {
    final prefs = PreferencesService.instance;
    final realId = warning['id']?.toString() ?? '';
    final sentAt = (warning['timestamp'] as num?)?.toInt() ?? 0;
    final id = realId.isNotEmpty ? realId : 'warn_$sentAt';

    if (prefs.hasDeliveredNotification(id)) {
      // Shown by the FCM handler (or an older app version) without server state: backfill it once.
      if (realId.isNotEmpty && cloudLastSeen < sentAt) {
        unawaited(stamp(firestore, uid, realId, deliveredAt));
        _writeCloudLastSeen(firestore, uid, sentAt);
      }
      return;
    }
    // Marked first: the listener can fire again (own writes) before the awaits below finish.
    await prefs.markNotificationDelivered(id);

    final localLastSeen = prefs.getLastSeenAdminWarningAt(uid: uid);
    final lastSeen = math.max(cloudLastSeen, localLastSeen);
    if (lastSeen != 0 && sentAt <= lastSeen) return; // handled before

    var notify = !isStaleOnFreshInstall(
      localLastSeen: localLastSeen,
      sentAtMs: sentAt,
      sessionStart: sessionStart,
    );
    var inbox = true;
    if (realId.isNotEmpty) {
      try {
        final snap = await firestore
            .collection('users')
            .doc(uid)
            .collection('notifications')
            .doc(realId)
            .get();
        final record = snap.data();
        if (isSettled(record)) notify = false;
        inbox = record != null && record[dismissedAt] == null;
      } catch (e) {
        // Unknown server state: guard 2 already kept old warnings out of the tray.
        debugPrint('[AdminWarningDelivery] state check failed for $realId: $e');
      }
    }

    await prefs.setLastSeenAdminWarningAt(sentAt, uid: uid);
    _writeCloudLastSeen(firestore, uid, sentAt);
    if (!inbox) return;

    final title =
        warning['title']?.toString() ?? appL10nFor().notificationDefaultTitle;
    final body = warning['message']?.toString() ?? '';
    await prefs.addNotificationHistoryItem(
      jsonEncode({
        'id': id,
        'title': title,
        'body': body,
        'timestamp': sentAt > 0
            ? sentAt
            : DateTime.now().millisecondsSinceEpoch,
        'type': 'admin_warning',
      }),
    );
    if (!notify) return;

    try {
      await notifications()?.showInstantNotification(
        id: (id.hashCode % 1000000000).abs(),
        title: title,
        body: body,
        payload: 'admin_warning:$id',
      );
      if (realId.isNotEmpty) {
        unawaited(stamp(firestore, uid, realId, deliveredAt));
      }
    } catch (e) {
      debugPrint('[AdminWarningDelivery] notification error: $e');
    }
  }

  static void _writeCloudLastSeen(
    FirebaseFirestore firestore,
    String uid,
    int sentAt,
  ) {
    firestore
        .collection('users')
        .doc(uid)
        .set({'lastSeenAdminWarningAt': sentAt}, SetOptions(merge: true))
        .catchError((Object e) {
          debugPrint('[AdminWarningDelivery] lastSeen not written: $e');
        });
  }
}
