import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:packbuddy/core/services/share_service.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/core/services/widget_card_renderer.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/domain/trip_recap.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/paywall_sheet.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:packbuddy/shared/widgets/app_sheet_handle.dart';

/// O11: share sheet of the Trip Recap card. Spending is off by default (privacy); the standard
/// theme is free with a watermark, the other themes are Pro.
class TripRecapSheet extends ConsumerStatefulWidget {
  final Trip trip;

  const TripRecapSheet({super.key, required this.trip});

  static Future<void> show(BuildContext context, Trip trip) =>
      showModalBottomSheet<void>(
        context: context,
        routeSettings: const RouteSettings(name: AppScreens.tripRecap),
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => TripRecapSheet(trip: trip),
      );

  @override
  ConsumerState<TripRecapSheet> createState() => _TripRecapSheetState();
}

class _TripRecapSheetState extends ConsumerState<TripRecapSheet> {
  final _cardKey = GlobalKey();
  bool _showSpending = false;
  TripRecapTheme _theme = TripRecapTheme.standard;
  bool _sharing = false;

  Future<void> _share(AppLocalizations l10n) async {
    setState(() => _sharing = true);
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      final image = await boundary?.toImage(pixelRatio: 3);
      final bytes = await image?.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      await ShareService.sharePng(
        bytes.buffer.asUint8List(),
        fileName: 'packbuddy_recap_${widget.trip.id}',
        text: '${l10n.tripRecapTitle} · ${widget.trip.title}',
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isPro = ref.watch(proSubscriptionProvider).isPro;
    final expenses = ref
        .watch(expenseControllerProvider(widget.trip.id))
        .expenses;
    final recap = TripRecap.of(widget.trip, expenses);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: AppSheetHandle()),
          const SizedBox(height: 12),
          Text(
            l10n.tripRecapTitle,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: SizedBox(
              height: 360,
              child: FittedBox(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: RepaintBoundary(
                    key: _cardKey,
                    child: WidgetCardRenderer.buildTripRecapCard(
                      recap: recap,
                      l10n: l10n,
                      theme: _theme,
                      showSpending: _showSpending,
                      watermark: !isPro,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            children: [
              for (final (i, t) in TripRecapTheme.values.indexed)
                _ThemeDot(
                  key: Key('recap_theme_${t.name}'),
                  colors: WidgetCardRenderer.tripRecapGradients[t]!,
                  selected: t == _theme,
                  locked: !isPro && t != TripRecapTheme.standard,
                  label: l10n.tripRecapTheme(i + 1),
                  onTap: () {
                    if (!isPro && t != TripRecapTheme.standard) {
                      PaywallSheet.show(
                        context,
                        triggerSource: 'recap_theme_locked',
                        highlightFeature: 'theme_locked',
                      );
                      return;
                    }
                    setState(() => _theme = t);
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('recap_show_spending'),
            contentPadding: EdgeInsets.zero,
            value: _showSpending,
            onChanged: (v) => setState(() => _showSpending = v),
            title: Text(l10n.tripRecapShowSpending),
            subtitle: Text(l10n.tripRecapShowSpendingHint),
          ),
          const SizedBox(height: 12),
          AppButton.primary(
            onPressed: _sharing ? null : () => _share(l10n),
            isLoading: _sharing,
            label: l10n.tripRecapShare,
            isExpanded: true,
            size: AppButtonSize.large,
          ),
        ],
      ),
    );
  }
}

class _ThemeDot extends StatelessWidget {
  final List<Color> colors;
  final bool selected;
  final bool locked;
  final String label;
  final VoidCallback onTap;

  const _ThemeDot({
    super.key,
    required this.colors,
    required this.selected,
    required this.locked,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: colors),
                border: Border.all(
                  color: selected
                      ? Theme.of(context).colorScheme.primary
                      : Colors.transparent,
                  width: 3,
                ),
              ),
              child: locked
                  ? const Icon(
                      Icons.lock_rounded,
                      size: 16,
                      color: Colors.white,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
