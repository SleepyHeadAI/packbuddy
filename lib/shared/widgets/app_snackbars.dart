import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// Error snackbar shared by the list screens. [message] must already be localized;
/// [onRetry] adds a one-tap "Retry" action (use it when a load failed, not a single write).
void showAppErrorSnackBar(
  BuildContext context,
  String message, {
  VoidCallback? onRetry,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
      backgroundColor: AppColors.errorPastel,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      action: onRetry == null
          ? null
          : SnackBarAction(
              label: AppLocalizations.of(context)!.connRetry,
              textColor: Colors.white,
              onPressed: onRetry,
            ),
    ),
  );
}
