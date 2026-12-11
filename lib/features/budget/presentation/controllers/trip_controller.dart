import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/services/notification_service.dart';
import '../../../../core/services/travel_reminders.dart';
import '../../../../core/services/app_widget_service.dart';
import '../../../../core/services/preferences_service.dart';
import '../../../../core/services/telemetry_service.dart';
import '../../../../core/services/pro_entitlement_service.dart';
import '../../../../core/services/server_functions.dart';
import '../../../settings/data/mock_revenuecat_service.dart';
import '../../../../data/local_db/database_helper.dart';
import '../../../../data/sync_engine/sync_engine.dart';
import '../../domain/trip.dart';
import '../../domain/expense.dart';
import '../../domain/settlement.dart';
import 'expense_controller.dart';
import '../../../itinerary/domain/itinerary_item.dart';
import '../../../itinerary/presentation/controllers/itinerary_controller.dart';
import '../../../checklist/domain/packing_item.dart';
import '../../../auth/auth_controller.dart';
import '../../../profile/domain/friendship.dart';

import 'package:packbuddy/core/constants/app_constants.dart';

/// State representation for trips list
class TripState {
  final bool isLoading;
  final List<Trip> trips;
  final String? errorMessage;

  const TripState({
    this.isLoading = false,
    this.trips = const [],
    this.errorMessage,
  });

  TripState copyWith({
    bool? isLoading,
    List<Trip>? trips,
    String? errorMessage,
  }) {
    return TripState(
      isLoading: isLoading ?? this.isLoading,
      trips: trips ?? this.trips,
      errorMessage: errorMessage,
    );
  }
}

/// Controller managing trips persistence, background cloud sync, and smart notifications
class TripController extends StateNotifier<TripState> {
  final Ref _ref;
  final DatabaseHelper _dbHelper;
  final INotificationService? _notificationService;
  final _uuid = const Uuid();

  TripController(
    this._ref, {
    DatabaseHelper? dbHelper,
    INotificationService? notificationService,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance,
       // ignore: prefer_initializing_formals
       _notificationService = notificationService,
       super(const TripState()) {
    loadTrips();
  }

  INotificationService get _notifications =>
      _notificationService ?? _ref.read(notificationServiceProvider);

  /// Full resync of activity-start reminders over every trip this device shows. Also clears
  /// reminders of deleted / left trips, whose activities are no longer listed.
  Future<void> syncActivityReminders() async {
    try {
      final items = <ItineraryItem>[];
      for (final trip in state.trips) {
        final rows = await _dbHelper.getItineraryItemsByTrip(trip.id);
        items.addAll(rows.map(ItineraryItem.fromMap));
      }
      await TravelReminders(_notifications).resyncActivities(items);
    } catch (e) {
      debugPrint('[TripController] activity reminder sync notice: $e');
    }
  }

  /// O1: (re)schedules [trip]'s reminder chain with its current packing progress and the
  /// trip's ticket from the vault (opened by the trip-day reminder).
  Future<void> syncTripChain(Trip trip) async {
    try {
      final reminders = TravelReminders(_notifications);
      if (TravelReminders.tripChainSchedule(trip, DateTime.now()).isEmpty) {
        await reminders.cancelTripChain(trip.id);
        return;
      }
      final items = await _dbHelper.getChecklistItems(tripId: trip.id);
      final docs = await _dbHelper.getDocuments(tripId: trip.id);
      final ticket = docs
          .where((d) => d.category.toLowerCase() == 'ticket')
          .firstOrNull;
      await reminders.syncTripChain(
        trip,
        packed: items.where((i) => i.isPacked).length,
        total: items.length,
        vaultDocId: ticket?.id,
      );
    } catch (e) {
      debugPrint('[TripController] trip chain notice: $e');
    }
  }

  /// Every trip's chain; also clears chains of trips no longer on this device.
  Future<void> syncTripChains() async {
    try {
      await _notifications.cancelIdRange(
        ReminderIds.tripChainStart,
        ReminderIds.tripChainEnd,
      );
    } catch (_) {}
    for (final trip in state.trips) {
      await syncTripChain(trip);
    }
  }

  /// Resets controller state on logout or account switch
  void resetState() {
    state = const TripState();
  }

  /// Loads non-deleted trips from SQLite
  Future<void> loadTrips({String? userId}) async {
    state = state.copyWith(isLoading: true);
    try {
      final trips = await _dbHelper.getTrips(
        userId: userId,
        includeDeleted: false,
      );
      if (!mounted) return;
      state = state.copyWith(isLoading: false, trips: trips);

      // Sync active reminders for upcoming trips
      try {
        _notifications.syncAllTripReminders(trips);
      } catch (_) {}
      syncActivityReminders();
      syncTripChains();

      // Live listeners for shared trips in the 7-day window (K7); older ones use delta sync
      for (final t in trips) {
        if (t.isCollaborative) {
          try {
            _ref.read(syncEngineProvider.notifier).listenIfLive(t);
          } catch (_) {}
        }
      }

      AppWidgetService.syncCurrentState();
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  /// Adds a new trip, persists to SQLite and triggers background sync
  Future<Trip?> addTrip({
    required String title,
    required String destination,
    required DateTime startDate,
    required DateTime endDate,
    required String defaultCurrency,
    double? budgetLimit,
    String? countryCode,
    String? transportMode,
    String? notes,
  }) async {
    // Feature restriction guard (Phase 3)
    if (PreferencesService.instance.getRestrictedFeatures().contains(
      'trip_create',
    )) {
      state = state.copyWith(errorMessage: 'restricted_trip_create');
      return null;
    }

    // Pro Feature Gate check (Strict 1 Active / 2 Total trips for Free tier)
    final isPro = _ref.read(proSubscriptionProvider).isPro;
    final totalTrips = state.trips.where((t) => !t.isDeleted).length;
    final now = DateTime.now();
    final activeTrips = state.trips
        .where(
          (t) =>
              !t.isDeleted &&
              t.endDate.isAfter(now.subtract(const Duration(days: 1))),
        )
        .length;

    if (!ProFeatureGate.canCreateTrip(
      isPro: isPro,
      totalTrips: totalTrips,
      activeTrips: activeTrips,
    )) {
      TelemetryService.instance.logProGateHit(
        featureKey: 'trip_limit',
        context: 'total_$totalTrips-active_$activeTrips',
      );
      state = state.copyWith(errorMessage: 'pro_trip_limit_reached');
      return null;
    }

    try {
      final now = DateTime.now();
      final currentUid = _ref.read(authUserProvider)?.uid ?? '';
      final newTrip = Trip(
        id: _uuid.v4(),
        userId: currentUid,
        title: title,
        destination: destination,
        startDate: startDate,
        endDate: endDate,
        defaultCurrency: defaultCurrency,
        budgetLimit: budgetLimit,
        countryCode: countryCode,
        transportMode: transportMode,
        notes: notes,
        createdAt: now,
        updatedAt: now,
        isDeleted: false,
      );

      await _dbHelper.insertTrip(newTrip);

      // Update state locally first (Offline-First immediate feedback)
      state = state.copyWith(trips: [newTrip, ...state.trips]);

      // Log telemetry event
      TelemetryService.instance.logTripCreated(
        destination: destination,
        transportMode: transportMode ?? 'unspecified',
        budget: budgetLimit ?? 0.0,
        currency: defaultCurrency,
      );

      // Reminder chain: packing 7 / 3 / 1 days before, trip day, recap (O1)
      try {
        await _notifications.scheduleTripReminder(newTrip);
      } catch (_) {}
      await syncTripChain(newTrip);

      // Trigger background two-way sync safely
      try {
        _ref.read(syncEngineProvider.notifier).performSync();
      } catch (_) {}

      AppWidgetService.syncCurrentState();

      return newTrip;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return null;
    }
  }

  /// Updates an existing trip, persists to SQLite and triggers background sync
  Future<Trip?> updateTrip(Trip updated) async {
    try {
      final tripToSave = updated.copyWith(updatedAt: DateTime.now());
      await _dbHelper.updateTrip(tripToSave);

      final index = state.trips.indexWhere((t) => t.id == updated.id);
      final updatedList = List<Trip>.from(state.trips);
      if (index != -1) {
        updatedList[index] = tripToSave;
      } else {
        updatedList.insert(0, tripToSave);
      }

      state = state.copyWith(trips: updatedList);

      // Start real-time live listener if this trip is collaborative
      if (tripToSave.isCollaborative) {
        try {
          _ref.read(syncEngineProvider.notifier).listenIfLive(tripToSave);
        } catch (_) {}
      }

      // Reschedule packing reminders with updated departure dates
      try {
        await _notifications.cancelReminder(tripToSave.id);
        await _notifications.scheduleTripReminder(tripToSave);
      } catch (_) {}
      await syncTripChain(tripToSave);

      // Trigger background two-way sync safely
      try {
        _ref.read(syncEngineProvider.notifier).performSync();
      } catch (_) {}

      AppWidgetService.syncCurrentState();

      return tripToSave;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return null;
    }
  }

  /// Soft deletes a trip, updates state and triggers background sync
  Future<bool> deleteTrip(String tripId) async {
    try {
      await _dbHelper.deleteTrip(tripId);

      // Remove from active list in memory
      state = state.copyWith(
        trips: state.trips.where((t) => t.id != tripId).toList(),
      );

      // Cancel associated packing and activity reminders
      try {
        await _notifications.cancelReminder(tripId);
        await TravelReminders(_notifications).cancelTripChain(tripId);
      } catch (_) {}
      await syncActivityReminders();

      // Trigger background two-way sync safely (soft-deleted trip will cascade to cloud)
      try {
        _ref.read(syncEngineProvider.notifier).performSync();
      } catch (_) {}

      AppWidgetService.syncCurrentState();

      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  /// Gets the trip's collaboration invite code (Feature F-1). With the backend on, the
  /// `createTripInvite` Cloud Function issues it (owner only, 7-day TTL, 10 uses); the trip must
  /// already be synced to Firestore.
  Future<String?> generateInviteCode(String tripId) async {
    final index = state.trips.indexWhere((t) => t.id == tripId);
    if (index == -1) return null;

    final trip = state.trips[index];
    if (AppConstants.kServerFunctionsEnabled) {
      try {
        final res = await ServerFunctions.call('createTripInvite', {
          'tripId': tripId,
        });
        final code = res['code'] as String?;
        if (code == null) return null;
        if (code != trip.inviteCode) {
          await updateTrip(
            trip.copyWith(
              isShared: true,
              inviteCode: code,
              sharedRole: 'owner',
            ),
          );
        }
        return code;
      } catch (e) {
        debugPrint(
          '[TripController] createTripInvite failed: ${ServerFunctions.reasonOf(e)}',
        );
        return null;
      }
    }
    if (trip.inviteCode != null && trip.inviteCode!.isNotEmpty) {
      return trip.inviteCode;
    }

    final code =
        'PB-${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase().padRight(5, '0').substring(0, 5)}';
    final updated = trip.copyWith(
      isShared: true,
      inviteCode: code,
      sharedRole: 'owner',
    );
    await updateTrip(updated);
    return code;
  }

  /// Joins a shared trip by invite code (Feature F-1) through the `joinTripByInvite` Cloud
  /// Function: it checks the code (expiry, uses left, ban) and adds this uid to `collaborators`,
  /// which the rules let only the owner change. Null = invalid/expired code or backend unreachable.
  Future<Trip?> joinTripByInviteCode(String rawCode) async {
    if (!AppConstants.kInviteCodeJoinEnabled || Firebase.apps.isEmpty) {
      return null;
    }
    final code = rawCode.trim();
    if (code.isEmpty) return null;

    final Trip joinedTrip;
    try {
      final res = await ServerFunctions.call('joinTripByInvite', {
        'code': code,
      });
      final tripId = res['tripId'] as String?;
      if (tripId == null) return null;
      final doc = await FirebaseFirestore.instance
          .collection('trips')
          .doc(tripId)
          .get();
      final data = doc.data();
      if (data == null) return null;
      joinedTrip = Trip.fromJson({...data, 'id': doc.id});
    } catch (e) {
      debugPrint(
        '[TripController] joinTripByInvite failed: ${ServerFunctions.reasonOf(e)}',
      );
      return null;
    }

    // Save joined trip to local SQLite
    await _dbHelper.insertTrip(joinedTrip);

    // Pull the shared trip's records (readable now that the server added us as collaborator)
    if (Firebase.apps.isNotEmpty) {
      try {
        final firestore = FirebaseFirestore.instance;

        // Pull expenses for this shared trip into local SQLite
        final expSnap = await firestore
            .collection('expenses')
            .where('trip_id', isEqualTo: joinedTrip.id)
            .get();
        for (final d in expSnap.docs) {
          try {
            await _dbHelper.insertExpense(Expense.fromJson(d.data()));
          } catch (_) {}
        }

        // Pull packing checklist items for this shared trip into local SQLite
        final itemSnap = await firestore
            .collection('checklist_items')
            .where('trip_id', isEqualTo: joinedTrip.id)
            .get();
        for (final d in itemSnap.docs) {
          try {
            await _dbHelper.insertChecklistItem(PackingItem.fromJson(d.data()));
          } catch (_) {}
        }

        // Pull itinerary activities for this shared trip into local SQLite
        final itinSnap = await firestore
            .collection('itinerary_items')
            .where('trip_id', isEqualTo: joinedTrip.id)
            .get();
        for (final d in itinSnap.docs) {
          try {
            final data = Map<String, dynamic>.from(d.data());
            data['id'] = d.id;
            await _dbHelper.insertItineraryItem(
              ItineraryItem.fromMap(data).toMap(),
            );
          } catch (_) {}
        }

        // Pull "mark as paid" settlements so the debt summary matches everyone else's
        final settlementSnap = await firestore
            .collection('settlements')
            .where('trip_id', isEqualTo: joinedTrip.id)
            .get();
        for (final d in settlementSnap.docs) {
          try {
            final settlement = Settlement.fromMap({...d.data(), 'id': d.id});
            if (!settlement.isDeleted) {
              await _dbHelper.upsertSettlement(settlement);
            }
          } catch (_) {}
        }
      } catch (_) {}
    }

    // Update in-memory state
    final updatedList = List<Trip>.from(state.trips);
    final existingIdx = updatedList.indexWhere((t) => t.id == joinedTrip.id);
    if (existingIdx >= 0) {
      updatedList[existingIdx] = joinedTrip;
    } else {
      updatedList.insert(0, joinedTrip);
    }
    state = state.copyWith(trips: updatedList);

    // Refresh sub-controllers so newly joined trip details show immediately
    try {
      _ref
          .read(expenseControllerProvider(joinedTrip.id).notifier)
          .loadExpenses();
      _ref
          .read(itineraryControllerFamily(joinedTrip.id).notifier)
          .loadItinerary();
    } catch (_) {}

    // Start real-time live listener for this newly joined shared trip
    try {
      _ref.read(syncEngineProvider.notifier).listenIfLive(joinedTrip);
    } catch (_) {}

    return joinedTrip;
  }

  /// Adds a collaborator email or name to the trip (Feature F-1)
  Future<bool> addCollaborator(String tripId, String collaborator) async {
    final index = state.trips.indexWhere((t) => t.id == tripId);
    if (index == -1) return false;

    final trip = state.trips[index];
    final updatedList = List<String>.from(trip.collaborators);
    if (!updatedList.contains(collaborator.trim())) {
      updatedList.add(collaborator.trim());
      final updated = trip.copyWith(isShared: true, collaborators: updatedList);
      await updateTrip(updated);
      try {
        await _ref.read(syncEngineProvider.notifier).pushTrip(updated);
        _ref.read(syncEngineProvider.notifier).listenIfLive(updated);
      } catch (_) {}
      return true;
    }
    return false;
  }

  /// Lets a collaborator leave a trip someone else owns: removes their rule identities from the
  /// cloud member list, then drops the local copy. The owner can never leave (delete instead).
  Future<bool> leaveTrip(String tripId) async {
    final user = _ref.read(authUserProvider);
    final trip = state.trips.where((t) => t.id == tripId).firstOrNull;
    if (user == null || trip == null || trip.isOwnedBy(user.uid)) return false;

    try {
      final left = await _ref
          .read(syncEngineProvider.notifier)
          .leaveSharedTrip(tripId, await _ruleIdentities(user));
      if (!left) return false;
    } catch (e) {
      if (mounted) state = state.copyWith(errorMessage: e.toString());
      return false;
    }

    if (mounted) {
      state = state.copyWith(
        trips: state.trips.where((t) => t.id != tripId).toList(),
      );
    }
    try {
      await _notifications.cancelReminder(tripId);
      await TravelReminders(_notifications).cancelTripChain(tripId);
    } catch (_) {}
    await syncActivityReminders();
    AppWidgetService.syncCurrentState();
    return true;
  }

  /// Reads e-mail + verification from a freshly refreshed ID token (the one Firestore sends),
  /// so the identities match what the rules see; falls back to the cached user fields.
  Future<List<String>> _ruleIdentities(User user) async {
    var email = user.email;
    var verified = user.emailVerified;
    try {
      final claims = (await user.getIdTokenResult(true)).claims;
      if (claims != null) {
        email = claims['email'] as String? ?? email;
        verified = claims['email_verified'] == true;
      }
    } catch (_) {}
    return leaveIdentities(
      uid: user.uid,
      email: email,
      emailVerified: verified,
    );
  }

  /// Exactly the identities `isTripCollaborator()` grants access by: the uid, plus the token
  /// e-mail (and its lowercase form) only when verified. An unverified e-mail is left out, since
  /// `isSelfLeave()` would reject the whole write if it were removed.
  @visibleForTesting
  static List<String> leaveIdentities({
    required String uid,
    String? email,
    required bool emailVerified,
  }) {
    final hasEmail = emailVerified && email != null && email.isNotEmpty;
    return {
      uid,
      if (hasEmail) ...[email, email.toLowerCase()],
    }.toList();
  }

  /// Removes a collaborator from the trip (Feature F-1)
  Future<bool> removeCollaborator(String tripId, String collaborator) async {
    final index = state.trips.indexWhere((t) => t.id == tripId);
    if (index == -1) return false;

    final trip = state.trips[index];
    final updatedList = List<String>.from(trip.collaborators);
    if (updatedList.remove(collaborator.trim())) {
      final updated = trip.copyWith(
        collaborators: updatedList,
        memberRoles: Map.of(trip.memberRoles)..remove(collaborator.trim()),
      );
      await updateTrip(updated);
      try {
        await _ref.read(syncEngineProvider.notifier).pushTrip(updated);
      } catch (_) {}
      return true;
    }
    return false;
  }

  /// Owner-only: makes a collaborator an editor or a viewer (enforced by firestore.rules).
  Future<bool> setMemberRole(
    String tripId,
    String collaborator,
    TripRole role,
  ) async {
    final trip = state.trips.where((t) => t.id == tripId).firstOrNull;
    if (trip == null ||
        role == TripRole.owner ||
        !trip.collaborators.contains(collaborator)) {
      return false;
    }
    if (!trip.isOwnedBy(_ref.read(authUserProvider)?.uid)) return false;
    final updated = trip.copyWith(
      memberRoles: {...trip.memberRoles, collaborator: role.name},
    );
    await updateTrip(updated);
    try {
      await _ref.read(syncEngineProvider.notifier).pushTrip(updated);
    } catch (_) {}
    return true;
  }

  /// The friend's uid for a `@username` entry, else null. Only `@handle` entries resolve:
  /// display names are not unique, so mapping them could grant access to the wrong person.
  static String? friendUidForHandle(
    String entry,
    List<FriendUserSummary> friends,
  ) {
    final clean = entry.trim();
    if (clean.length < 2 || !clean.startsWith('@')) return null;
    final handle = clean.substring(1).toLowerCase();
    return friends
        .where((f) => f.username?.toLowerCase() == handle)
        .firstOrNull
        ?.uid;
  }

  /// firestore.rules `isTripCollaborator` matches uid (or verified e-mail). Older share sheets
  /// stored `@username`; this maps those entries to the friend's uid, keeping order, deduped.
  static List<String> collaboratorsWithFriendUids(
    List<String> collaborators,
    List<FriendUserSummary> friends,
  ) {
    final result = <String>[];
    for (final c in collaborators) {
      final entry = friendUidForHandle(c, friends) ?? c;
      if (!result.contains(entry)) result.add(entry);
    }
    return result;
  }

  /// Owner-only, idempotent rewrite of legacy `@handle` collaborators to uids (see above).
  Future<void> migrateLegacyCollaboratorHandles(
    String tripId,
    List<FriendUserSummary> friends,
  ) async {
    final trip = state.trips.where((t) => t.id == tripId).firstOrNull;
    if (trip == null ||
        friends.isEmpty ||
        !trip.isOwnedBy(_ref.read(authUserProvider)?.uid)) {
      return;
    }
    final migrated = collaboratorsWithFriendUids(trip.collaborators, friends);
    if (listEquals(migrated, trip.collaborators)) return;
    // A role follows its entry from the `@handle` to the uid.
    final roles = <String, String>{
      for (final e in trip.memberRoles.entries)
        (friendUidForHandle(e.key, friends) ?? e.key): e.value,
    };
    final updated = trip.copyWith(collaborators: migrated, memberRoles: roles);
    await updateTrip(updated);
    try {
      await _ref.read(syncEngineProvider.notifier).pushTrip(updated);
    } catch (_) {}
  }
}

/// Global provider for TripController
/// U8-A: invite code from a deep link, waiting for the signed-in shell to offer the join.
final pendingInviteCodeProvider = StateProvider<String?>((ref) => null);

final tripControllerProvider = StateNotifierProvider<TripController, TripState>(
  (ref) {
    return TripController(ref);
  },
);
