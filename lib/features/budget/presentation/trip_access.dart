import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../auth/auth_controller.dart';
import 'controllers/trip_controller.dart';

/// Guard for the "add" sheets that can open from anywhere (dashboard quick actions, home-screen
/// widgets): when the signed-in user is only a viewer of [tripId], shows a "Read-only" snackbar
/// and returns true so the caller does not open the editor.
bool blockIfReadOnlyTrip(BuildContext context, String? tripId) {
  if (tripId == null) return false;
  final container = ProviderScope.containerOf(context, listen: false);
  final trip = container
      .read(tripControllerProvider)
      .trips
      .where((t) => t.id == tripId)
      .firstOrNull;
  final me = container.read(authUserProvider);
  if (trip == null || trip.canEditBy(me?.uid, email: me?.email)) return false;
  final message = AppLocalizations.of(context)?.readOnlyBadge;
  if (message != null) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
  return true;
}
