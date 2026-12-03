import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import 'app_animations.dart';

/// Shared "nothing here yet" state: tinted icon badge, title, optional message and actions.
/// One icon size, colour role and 8dp spacing rhythm for every empty list in the app.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actions = const [],
    this.accent,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? message;

  /// Calls to action, primary first. Wrapped, so long translations stack instead of overflowing.
  final List<Widget> actions;

  /// Badge colour for a context with its own semantic colour (e.g. private photos);
  /// defaults to the theme primary.
  final Color? accent;

  /// Smaller, static badge for inline results (search / filter matched nothing).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = this.accent;
    final message = this.message;
    final badge = Container(
      padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xl),
      decoration: BoxDecoration(
        color: accent == null
            ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5)
            : accent.withValues(alpha: 0.15),
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        size: compact ? 32 : 44,
        color: accent ?? theme.colorScheme.primary,
      ),
    );
    // No width cap (ConstrainedBox): SliverFillRemaining sizes this from intrinsic height, which
    // ConstrainedBox computes at the unclamped width and so underestimates wrapped text.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        compact ? badge : AppFloatingIllustration(child: badge),
        SizedBox(height: compact ? AppSpacing.md : AppSpacing.xl),
        Text(
          title,
          textAlign: TextAlign.center,
          style:
              (compact ? AppTypography.titleMedium : AppTypography.titleLarge)
                  .copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: compact ? null : -0.4,
                    color: theme.colorScheme.onSurface,
                  ),
        ),
        if (message != null && message.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xxl),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: actions,
          ),
        ],
      ],
    );
  }
}
