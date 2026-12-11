import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/services/notification_service.dart';
import '../../../../../core/services/trip_companion_service.dart';
import '../../../../../core/theme/app_radius.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_snackbars.dart';
import '../../../domain/trip.dart';

/// U5-B: turns the Android live progress notification (packing % + trip stage)
/// on or off for [trip]. The notification's own "Turn off" action can switch it
/// off too, so the state is re-read whenever the app comes back.
class LiveTripToggleCard extends ConsumerStatefulWidget {
  const LiveTripToggleCard({super.key, required this.trip});

  final Trip trip;

  @override
  ConsumerState<LiveTripToggleCard> createState() => _LiveTripToggleCardState();
}

class _LiveTripToggleCardState extends ConsumerState<LiveTripToggleCard>
    with WidgetsBindingObserver {
  bool _on = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final id = await TripCompanionService.instance.liveTripId();
    if (mounted) setState(() => _on = id == widget.trip.id);
  }

  Future<void> _toggle(bool value) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _busy = true);
    try {
      if (value) {
        final granted = await ref
            .read(notificationServiceProvider)
            .requestPermissions();
        if (!granted) {
          if (mounted) {
            showAppErrorSnackBar(context, l10n.liveTripNeedsPermission);
          }
          return;
        }
        await TripCompanionService.instance.enableLive(widget.trip);
      } else {
        await TripCompanionService.instance.disableLive();
      }
    } catch (_) {
      // Native side unavailable: the switch below shows the real state.
    } finally {
      await _load();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AppCard(
      borderRadius: AppRadius.lg,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      // ListTile ink needs a Material above it; AppCard paints a DecoratedBox.
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          key: const Key('live_trip_switch'),
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.notifications_active_outlined),
          title: Text(l10n.liveTripTitle),
          subtitle: Text(l10n.liveTripSubtitle),
          value: _on,
          onChanged: _busy ? null : _toggle,
        ),
      ),
    );
  }
}
