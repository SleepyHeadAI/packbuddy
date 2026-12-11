part of 'sync_engine.dart';

/// Admin notices: the live users/{uid} listener (remote Pro grants, restrictions, bans, admin
/// warnings) and broadcast announcements, each delivered at most once per device.
extension _NoticeSyncHandler on SyncEngine {
  void _attachUserDocListener(String uid) {
    _userDocSubscription?.cancel();
    bool isFirebaseReady = false;
    try {
      isFirebaseReady = Firebase.apps.isNotEmpty;
    } catch (_) {}
    if (!isFirebaseReady && _firestoreInstance == null) return;
    final firestore = _firestoreInstance ?? FirebaseFirestore.instance;
    final sessionStart = DateTime.now();

    _userDocSubscription = firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen(
          (snapshot) async {
            if (snapshot.exists && snapshot.data() != null) {
              final data = snapshot.data()!;
              _latestUserDocData = Map<String, dynamic>.from(data);
              _latestUserDocUid = uid;
              // A1: only react when a Pro entitlement field is actually present; a false remote
              // flag never revokes a store (Google Play) purchase.
              if (ProEntitlementService.hasRemoteProKey(data)) {
                final isPro = await ProEntitlementService.instance
                    .applyRemoteEntitlement(
                      remoteIsPro: ProEntitlementService.remoteProValue(data),
                      expiresAt: ProEntitlementService.remoteExpiresAt(data),
                      source: data['adminGrantedPro'] == true
                          ? 'admin_live_grant'
                          : 'firestore_live_sync',
                      uid: uid,
                    );
                onProStatusSynced?.call(isPro);
                final r = ref;
                if (r != null) {
                  r
                      .read(proSubscriptionProvider.notifier)
                      .setResolvedProStatus(isPro);
                }
              }
              if (data.containsKey('restrictedFeatures')) {
                final feats =
                    (data['restrictedFeatures'] as List<dynamic>?)
                        ?.map((e) => e.toString())
                        .toList() ??
                    <String>[];
                PreferencesService.instance.setRestrictedFeatures(
                  feats,
                  uid: uid,
                );
              }
              if (data.containsKey('banStatus')) {
                PreferencesService.instance.setBanStatus(
                  (data['banStatus'] as String?) ?? 'none',
                  uid: uid,
                );
                PreferencesService.instance.setBanExpiresAt(
                  data['banExpiresAt'] as String?,
                  uid: uid,
                );
                PreferencesService.instance.setBanReason(
                  data['banReason'] as String?,
                  uid: uid,
                );
              }
              final warningMap = data['latestAdminWarning'];
              if (warningMap is Map) {
                await AdminWarningDelivery.handleLatest(
                  firestore: firestore,
                  uid: uid,
                  warning: warningMap,
                  cloudLastSeen:
                      (data['lastSeenAdminWarningAt'] as num?)?.toInt() ?? 0,
                  sessionStart: sessionStart,
                  notifications: () => ref?.read(notificationServiceProvider),
                );
              }
            }
          },
          onError: (err) {
            debugPrint('[SyncEngine] userDoc subscription error: $err');
          },
        );

    // Also start real-time listener for active broadcast announcements & marketing campaigns
    _listenToBroadcastAnnouncements(uid, firestore);
  }

  /// Start date of the user's next trip starting today or later (local DB), else null.
  Future<DateTime?> _nextTripStart(String uid) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final starts =
          (await _dbHelper.getTrips(userId: uid))
              .where((t) => !t.isDeleted)
              .map(
                (t) => DateTime(
                  t.startDate.year,
                  t.startDate.month,
                  t.startDate.day,
                ),
              )
              .where((d) => !d.isBefore(today))
              .toList()
            ..sort();
      return starts.firstOrNull;
    } catch (_) {
      return null;
    }
  }

  /// Listens to active broadcast campaigns & announcements with deduplication
  void _listenToBroadcastAnnouncements(
    String uid,
    FirebaseFirestore firestore,
  ) {
    _broadcastSubscription?.cancel();
    try {
      _broadcastSubscription = firestore
          .collection('broadcast_announcements')
          .where('active', isEqualTo: true)
          .snapshots()
          .listen(
            (snapshot) async {
              DateTime? nextTrip;
              var nextTripLoaded = false;
              for (final doc in snapshot.docs) {
                final data = doc.data();
                final bId = doc.id;
                final prefs = PreferencesService.instance;
                if (data['targetUpcomingTrip'] == true && !nextTripLoaded) {
                  nextTripLoaded = true;
                  nextTrip = await _nextTripStart(uid);
                }

                // Target audience segmentation filter (plan; O10 extended filters)
                if (!BroadcastAudience.matches(
                  data,
                  isPro: prefs.isProUser(uid: uid),
                  analyticsConsent: prefs.isAnalyticsConsentGiven(uid: uid),
                  language: appL10nFor().localeName.split('_').first,
                  now: DateTime.now(),
                  nextTripStart: nextTrip,
                  lastProGateAt: prefs.getProGateAt(),
                )) {
                  continue;
                }

                // Deduplication: Only alert if not already delivered to this device
                if (!PreferencesService.instance.hasDeliveredNotification(
                  bId,
                )) {
                  await PreferencesService.instance.markNotificationDelivered(
                    bId,
                  );

                  final title =
                      data['title']?.toString() ??
                      appL10nFor().broadcastDefaultTitle;
                  final body =
                      data['message']?.toString() ??
                      data['body']?.toString() ??
                      '';
                  final type = data['type']?.toString() ?? 'broadcast_discount';
                  final targetAction =
                      data['targetAction']?.toString() ?? 'paywall';
                  final discount = (data['discountPercent'] as num?)?.toInt();
                  final ts =
                      (data['timestamp'] as num?)?.toInt() ??
                      DateTime.now().millisecondsSinceEpoch;

                  final recordJson = jsonEncode({
                    'id': bId,
                    'title': title,
                    'body': body,
                    'timestamp': ts,
                    'type': type,
                    'targetAction': targetAction,
                    'discountPercent': ?discount,
                  });
                  await PreferencesService.instance.addNotificationHistoryItem(
                    recordJson,
                  );

                  // ETK/KVKK, same rule as the broadcastPush Cloud Function: only a plain announcement
                  // that doesn't open the paywall may alert without marketing consent.
                  final isMarketing =
                      data['type'] != 'announcement' ||
                      targetAction == 'paywall';
                  if (isMarketing &&
                      !PreferencesService.instance
                          .isMarketingNotificationsOptIn()) {
                    continue;
                  }

                  try {
                    final notifService = ref?.read(notificationServiceProvider);
                    await notifService?.showInstantNotification(
                      id: (bId.hashCode % 1000000000).abs(),
                      title: title,
                      body: body,
                      payload: 'broadcast:$targetAction:$bId',
                    );
                  } catch (e) {
                    debugPrint('[SyncEngine] Broadcast notification error: $e');
                  }
                }
              }
            },
            onError: (err) {
              debugPrint('[SyncEngine] Broadcast listener notice: $err');
            },
          );
    } catch (e) {
      debugPrint('[SyncEngine] Error attaching broadcast listener: $e');
    }
  }
}
