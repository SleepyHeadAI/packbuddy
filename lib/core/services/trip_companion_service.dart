import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../data/local_db/database_helper.dart';
import '../../features/budget/domain/trip.dart';
import '../../features/checklist/domain/packing_item.dart';
import '../../features/vault/domain/document.dart';
import '../../l10n/app_localizations.dart';
import '../l10n/app_l10n_lookup.dart';
import 'app_widget_service.dart';

/// U5-B: the Android live progress notification (packing % + trip stage) and the
/// Wear OS trip summary.
///
/// Native side: `TripCompanion.kt` (notification, midnight / boot refresh, Data Layer)
/// and the `:wear` module. Only short, already localized text leaves Flutter: no
/// document images, file or storage paths, and nothing from the vault PIN.
class TripCompanionService {
  TripCompanionService._();
  static final TripCompanionService instance = TripCompanionService._();

  static const MethodChannel _channel = MethodChannel(
    'com.sleepyhead.packbuddy/trip_companion',
  );

  /// Ticket notes sent to the watch, and their length cap.
  static const int maxTickets = 3;
  static const int maxTicketLength = 140;

  /// Placeholder the native side swaps for the day count (it recounts at midnight).
  static const String daysToken = '{n}';

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Trip the live notification is on for; null when it is off (also after the
  /// notification's own "Turn off" action) or without the native side.
  Future<String?> liveTripId() async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<String>('liveTripId');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Shows (or moves) the live notification to [trip]. One trip at a time.
  Future<void> enableLive(Trip trip) async {
    if (!isSupported) return;
    final items = await DatabaseHelper.instance.getChecklistItems(
      tripId: trip.id,
    );
    await _channel.invokeMethod<void>(
      'showLive',
      livePayload(trip, packingPercent(trip, items), appL10nFor()),
    );
  }

  Future<void> disableLive() async {
    if (!isSupported) return;
    await _channel.invokeMethod<void>('cancelLive');
  }

  /// Runs after every home widget refresh (trip, checklist or language change):
  /// updates the watch summary for [upcomingTrip] and the live notification.
  Future<void> refresh({Trip? upcomingTrip, List<PackingItem>? items}) async {
    if (!isSupported) return;
    try {
      final String? liveId;
      try {
        liveId = await _channel.invokeMethod<String>('liveTripId');
      } on MissingPluginException {
        return; // no native side (tests, other embedders)
      }
      final l10n = appL10nFor();

      final docs = upcomingTrip == null
          ? const <Document>[]
          : await DatabaseHelper.instance.getDocuments(tripId: upcomingTrip.id);
      await _channel.invokeMethod<void>(
        'pushWear',
        wearSummary(
          trip: upcomingTrip,
          percent: upcomingTrip == null
              ? 0
              : packingPercent(upcomingTrip, items ?? const []),
          tickets: ticketLines(docs),
          l10n: l10n,
        ),
      );

      if (liveId == null) return;
      final trip = liveId == upcomingTrip?.id
          ? upcomingTrip
          : await DatabaseHelper.instance.getTripById(liveId);
      if (trip == null || trip.isDeleted || trip.isPast) {
        await disableLive();
        return;
      }
      final liveItems = identical(trip, upcomingTrip) && items != null
          ? items
          : await DatabaseHelper.instance.getChecklistItems(tripId: trip.id);
      await _channel.invokeMethod<void>(
        'showLive',
        livePayload(trip, packingPercent(trip, liveItems), l10n),
      );
    } catch (e) {
      debugPrint('[TripCompanion] refresh skipped: $e');
    }
  }

  /// Sign-out / account deletion: removes the notification and the watch copy.
  Future<void> clear() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('clear');
    } catch (_) {}
  }

  /// Packed share of [trip]'s list; same rule as the home widget (trip + general items).
  static int packingPercent(Trip trip, List<PackingItem> items) {
    final mine = items
        .where((i) => (i.tripId == trip.id || i.tripId == null) && !i.isDeleted)
        .toList();
    if (mine.isEmpty) return 0;
    return mine.where((i) => i.isPacked).length * 100 ~/ mine.length;
  }

  /// Ticket title + note (PNR, seat…) as plain text. Private documents never go out.
  static List<String> ticketLines(List<Document> docs) => docs
      .where((d) => !d.isDeleted && !d.isPrivate && _isTicket(d))
      .take(maxTickets)
      .map((d) {
        final note = (d.notes ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
        final title = d.title.trim();
        final line = note.isEmpty ? title : '$title · $note';
        final runes = line.runes;
        return runes.length <= maxTicketLength
            ? line
            : '${String.fromCharCodes(runes.take(maxTicketLength - 1))}…';
      })
      .toList();

  static bool _isTicket(Document d) {
    final cat = d.category.toLowerCase();
    return cat.contains('bilet') ||
        cat.contains('ticket') ||
        cat.contains('transit') ||
        cat.contains('boarding');
  }

  static Map<String, Object?> _labels(AppLocalizations l10n, int percent) => {
    'daysLeft': l10n.liveTripDaysLeft(daysToken),
    'packedText': l10n.liveTripPacked(percent),
    'stageToday': l10n.liveTripStageToday,
    'stageDuring': l10n.liveTripStageDuring,
    'stageAfter': l10n.liveTripStageAfter,
  };

  static String _title(Trip trip) =>
      trip.title.trim().isNotEmpty ? trip.title.trim() : trip.destination;

  static Map<String, Object?> livePayload(
    Trip trip,
    int percent,
    AppLocalizations l10n,
  ) => {
    'tripId': trip.id,
    'title': _title(trip),
    'startEpochDay': AppWidgetService.epochDay(trip.startDate),
    'endEpochDay': AppWidgetService.epochDay(trip.endDate),
    'percent': percent,
    ..._labels(l10n, percent),
    'turnOff': l10n.liveTripTurnOff,
    'channelName': l10n.liveTripChannelName,
  };

  static Map<String, Object?> wearSummary({
    required Trip? trip,
    required int percent,
    required List<String> tickets,
    required AppLocalizations l10n,
  }) {
    if (trip == null) return {'hasTrip': false, 'noTrip': l10n.liveTripNoTrip};
    return {
      'hasTrip': true,
      'title': _title(trip),
      'startEpochDay': AppWidgetService.epochDay(trip.startDate),
      'endEpochDay': AppWidgetService.epochDay(trip.endDate),
      'percent': percent,
      ..._labels(l10n, percent),
      'ticketsTitle': l10n.liveTripTickets,
      'tickets': tickets,
    };
  }
}
