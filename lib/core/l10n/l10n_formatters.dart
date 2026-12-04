import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';

/// Phrases that pick between several ARB messages (logic an ARB message cannot express).
extension L10nFormatters on AppLocalizations {
  /// Home widget countdown: "5 days left", "Today", or the started-trip label for past days.
  String daysUntil(int days) =>
      days < 0 ? widgetDaysUntilPast : widgetFormatDaysUntil(days);

  /// Dashboard greeting for the hour of the day.
  String timeGreeting(int hour) {
    if (hour >= 5 && hour < 12) return dashGreetingMorning;
    if (hour >= 12 && hour < 18) return dashGreetingAfternoon;
    if (hour >= 18 && hour < 23) return dashGreetingEvening;
    return dashGreetingNight;
  }

  /// "By Alex"; a blank name reads as the generic collaborator label.
  String addedBy(String name) =>
      collabAddedBy(name.trim().isNotEmpty ? name.trim() : collabCollaborator);

  /// Attribution of a shared record: "You", "By Alex", or the generic collaborator label.
  String attribution(String? createdByName, {required bool isMe}) {
    if (isMe) return collabYou;
    final name = createdByName?.trim() ?? '';
    return name.isNotEmpty ? collabAddedBy(name) : collabCollaborator;
  }

  String removeFriendConfirm(String? name) {
    final friend = name?.trim() ?? '';
    return friend.isNotEmpty
        ? friendRemoveFriendConfirm(friend)
        : friendRemoveFriendConfirmGeneric;
  }

  String selectTripToInvite(String? name) {
    final friend = name?.trim() ?? '';
    return friend.isNotEmpty
        ? friendSelectTripToInvite(friend)
        : friendSelectTripToInviteGeneric;
  }

  /// [value] (0-100) as a percentage in this locale's form: "12.5%" (en), "%12,5" (tr), "12,5 %" (de).
  String formatPercent(double value, {int decimals = 1}) =>
      NumberFormat.decimalPercentPattern(
        locale: localeName,
        decimalDigits: decimals,
      ).format(value / 100);

  /// Story card header with the explored share of the world, one decimal ("12.3%").
  String atlasArchiveHeader(double percent) =>
      storyAtlasArchiveHeader(percent.toStringAsFixed(1));

  /// A friend's presence from their last activity ("Active 5m ago", "Offline", ...).
  String presence(DateTime? lastActiveAt) {
    if (lastActiveAt == null) return presenceOffline;
    final diff = DateTime.now().difference(lastActiveAt);
    if (diff.inMinutes < 5) return presenceActiveNow;
    if (diff.inMinutes < 60) return presenceMinutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return presenceHoursAgo(diff.inHours);
    if (diff.inDays == 1) return presenceYesterday;
    if (diff.inDays < 7) return presenceDaysAgo(diff.inDays);
    return presenceWeeksAgo((diff.inDays / 7).floor());
  }
}

/// Dashboard header icon for the hour of the day (not localized).
String timeOfDayIcon(int hour) {
  if (hour >= 5 && hour < 12) return '☀️';
  if (hour >= 12 && hour < 18) return '✈️';
  return '🌙';
}
