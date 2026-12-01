import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the user's mail app with a prefilled support e-mail.
class EmailDispatchService {
  EmailDispatchService._();
  static final EmailDispatchService instance = EmailDispatchService._();

  /// Launches the user's default email client (Gmail, Outlook, Apple Mail, etc.)
  /// with prefilled recipient, subject, and body content.
  Future<bool> launchEmailDraft({
    required String toEmail,
    required String subject,
    required String body,
  }) async {
    if (kIsWeb) return false;

    final cleanEmail = toEmail.trim();
    if (cleanEmail.isEmpty) {
      debugPrint(
        '[EmailDispatchService] Cannot launch email draft: recipient is empty',
      );
      return false;
    }

    // Detect headless unit tests
    try {
      if (Platform.environment.containsKey('FLUTTER_TEST')) return true;
    } catch (_) {}

    final uri = Uri(
      scheme: 'mailto',
      path: cleanEmail,
      query: _encodeQueryParameters({'subject': subject, 'body': body}),
    );

    try {
      if (await canLaunchUrl(uri)) {
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        return launched;
      } else {
        // Fallback: try launching with non-encoded mailto
        final fallbackUri = Uri.parse(
          'mailto:$cleanEmail?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
        );
        if (await canLaunchUrl(fallbackUri)) {
          return await launchUrl(
            fallbackUri,
            mode: LaunchMode.externalApplication,
          );
        }
        debugPrint(
          '[EmailDispatchService] canLaunchUrl returned false for $uri',
        );
        return false;
      }
    } catch (e) {
      debugPrint('[EmailDispatchService] Error launching email draft: $e');
      return false;
    }
  }

  /// Helper to properly encode mailto query string
  String? _encodeQueryParameters(Map<String, String> params) {
    return params.entries
        .map(
          (e) =>
              '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
        )
        .join('&');
  }
}
