import 'expense.dart';
import 'trip.dart';

/// Share card themes of the Trip Recap (O11). [standard] is free (with a PackBuddy watermark);
/// the others are Pro.
enum TripRecapTheme { standard, sunset, ocean, forest }

/// What a Trip Recap card shows: route, days on the road, countries and (only when the user
/// turns it on) the total spent.
class TripRecap {
  final String title;

  /// Route stops in order, as typed ("Roma ➔ Floransa" → ["Roma", "Floransa"]).
  final List<String> stops;
  final int days;
  final List<String> countryFlags;
  final double totalSpent;
  final String currency;

  const TripRecap({
    required this.title,
    required this.stops,
    required this.days,
    required this.countryFlags,
    required this.totalSpent,
    required this.currency,
  });

  factory TripRecap.of(Trip trip, Iterable<Expense> expenses) => TripRecap(
    title: trip.title.trim().isNotEmpty ? trip.title.trim() : trip.destination,
    stops: trip.destination
        .split(RegExp(r'\s*(?:➔|→|\s-\s)\s*'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(),
    days: trip.totalDays,
    countryFlags: trip.countryFlags,
    totalSpent: Expense.totalIn(
      expenses.where((e) => !e.isDeleted && e.tripId == trip.id),
      trip.defaultCurrency,
    ),
    currency: trip.defaultCurrency,
  );
}
