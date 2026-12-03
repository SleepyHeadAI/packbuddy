import 'package:packbuddy/features/profile/data/profile_service.dart';

/// Buddy invite links. The QR code carries the web form so any camera can open it;
/// the in-app scanner and OS deep links accept both forms:
/// - `https://packbuddy.sleepyheadai.co/buddy/@handle` (App Links verification: Phase 3)
/// - `packbuddy://buddy/@handle`
class BuddyLink {
  BuddyLink._();

  static const String webHost = 'packbuddy.sleepyheadai.co';
  static const String appScheme = 'packbuddy';

  static String webUrlFor(String username) =>
      'https://$webHost/buddy/@${username.toLowerCase()}';

  /// The username in a buddy link, lowercased, or null when [raw] is not a valid buddy link.
  static String? parseHandle(String? raw) {
    final uri = Uri.tryParse(raw?.trim() ?? '');
    if (uri == null) return null;

    final List<String> segments;
    if (uri.scheme == 'https' && uri.host == webHost) {
      segments = uri.pathSegments;
    } else if (uri.scheme == appScheme && uri.host == 'buddy') {
      segments = ['buddy', ...uri.pathSegments];
    } else {
      return null;
    }

    final parts = segments.where((s) => s.isNotEmpty).toList();
    if (parts.length != 2 ||
        parts.first != 'buddy' ||
        !parts.last.startsWith('@')) {
      return null;
    }
    final handle = parts.last.substring(1).toLowerCase();
    return ProfileService.isValidUsername(handle) ? handle : null;
  }
}
