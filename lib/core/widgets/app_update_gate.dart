import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../services/app_update_service.dart';

/// Wraps the whole app (MaterialApp.builder): a blocking "update required" screen for builds below
/// the minimum, and a non-blocking "restart to update" banner once a flexible update downloaded.
class AppUpdateGate extends ConsumerWidget {
  const AppUpdateGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(appUpdateControllerProvider);
    final l10n = AppLocalizations.of(context);
    if (l10n == null || status == AppUpdateStatus.idle) return child;
    final controller = ref.read(appUpdateControllerProvider.notifier);
    return Stack(
      children: [
        child,
        if (status == AppUpdateStatus.ready)
          PositionedDirectional(
            start: 12,
            end: 12,
            bottom: 12 + MediaQuery.paddingOf(context).bottom,
            child: _UpdateReadyBanner(
              l10n: l10n,
              onRestart: controller.restartToUpdate,
            ),
          ),
        if (status == AppUpdateStatus.required)
          Positioned.fill(
            child: _UpdateRequiredView(
              l10n: l10n,
              onUpdate: controller.updateNow,
            ),
          ),
      ],
    );
  }
}

class _UpdateRequiredView extends StatelessWidget {
  const _UpdateRequiredView({required this.l10n, required this.onUpdate});

  final AppLocalizations l10n;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 48,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.system_update_rounded,
                    size: 64,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.updateRequiredTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.updateRequiredBody,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onUpdate,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(
                        l10n.updateNowButton,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UpdateReadyBanner extends StatelessWidget {
  const _UpdateReadyBanner({required this.l10n, required this.onRestart});

  final AppLocalizations l10n;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(16),
      color: theme.colorScheme.inverseSurface,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 4),
        // Message above, action below: fits 320 px wide screens in every language.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              children: [
                Icon(
                  Icons.system_update_rounded,
                  color: theme.colorScheme.onInverseSurface,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.updateReadyMessage,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onInverseSurface,
                    ),
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: onRestart,
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.inversePrimary,
              ),
              child: Text(l10n.updateRestartButton),
            ),
          ],
        ),
      ),
    );
  }
}
