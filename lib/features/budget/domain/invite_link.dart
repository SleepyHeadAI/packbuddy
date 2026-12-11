import '../../profile/domain/buddy_link.dart';

/// U8-A trip invite links, on the same verified App Links host as buddy links:
/// - `https://packbuddy.sleepyheadai.co/invite/PB-XXXX-XXXX`: shared in WhatsApp / Telegram,
///   opens the app directly once `assetlinks.json` is live (docs/deployment/app-links.md);
/// - `packbuddy://invite/PB-XXXX-XXXX`: what the web fallback page hands to the app.
class InviteLink {
  InviteLink._();

  /// Same alphabet as the server's codes (functions/src/trips/invites.ts): no 0/O/1/I.
  static final RegExp _code = RegExp(
    r'^PB-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$',
  );

  static String webUrlFor(String code) =>
      'https://${BuddyLink.webHost}/invite/${code.trim().toUpperCase()}';

  /// The invite code in [raw], upper-cased, or null when it is not an invite link.
  static String? parseCode(String? raw) {
    final uri = Uri.tryParse(raw?.trim() ?? '');
    if (uri == null) return null;
    final List<String> segments;
    if (uri.scheme == 'https' && uri.host == BuddyLink.webHost) {
      segments = uri.pathSegments;
    } else if (uri.scheme == BuddyLink.appScheme && uri.host == 'invite') {
      segments = ['invite', ...uri.pathSegments];
    } else {
      return null;
    }
    final parts = segments.where((s) => s.isNotEmpty).toList();
    if (parts.length != 2 || parts.first != 'invite') return null;
    final code = parts.last.toUpperCase();
    return _code.hasMatch(code) ? code : null;
  }
}
