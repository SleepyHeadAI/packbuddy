import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a free-text place in the device's maps app: the `geo:` intent first (any Android maps
/// app), then an https Google Maps search as the fallback (browser or Maps).
abstract final class MapLauncher {
  static Uri geoUri(String place) =>
      Uri.parse('geo:0,0?q=${Uri.encodeComponent(place.trim())}');

  /// Fixed https host; the place only ever travels as an encoded query value.
  static Uri webUri(String place) => Uri.https(
    'www.google.com',
    '/maps/search/',
    {'api': '1', 'query': place.trim()},
  );

  @visibleForTesting
  static Future<bool> Function(Uri uri) launch = (uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  /// False when the place is blank or nothing on the device could open it.
  static Future<bool> open(String place) async {
    if (place.trim().isEmpty) return false;
    for (final uri in [geoUri(place), webUri(place)]) {
      try {
        if (await launch(uri)) return true;
      } catch (e) {
        debugPrint('[MapLauncher] $uri not opened: $e');
      }
    }
    return false;
  }
}
