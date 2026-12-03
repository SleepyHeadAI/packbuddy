import 'package:flutter/material.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/services/map_launcher.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/features/itinerary/domain/itinerary_item.dart';
import 'package:packbuddy/shared/widgets/app_animations.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';
import 'package:packbuddy/core/l10n/l10n_formatters.dart';

/// Serene Voyage vertical timeline card for an itinerary activity
class DayTimelineCard extends StatelessWidget {
  final ItineraryItem item;
  final String languageCode;
  final bool isCollaborative;
  final String? currentUserId;
  final String? currentUserName;

  /// Null = read-only (viewer of a shared trip): the state is shown but cannot change.
  final VoidCallback? onToggleCompleted;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final Widget? dragHandle;

  const DayTimelineCard({
    super.key,
    required this.item,
    required this.languageCode,
    this.isCollaborative = false,
    this.currentUserId,
    this.currentUserName,
    this.onToggleCompleted,
    this.onEdit,
    this.onDelete,
    this.dragHandle,
  });

  Future<void> _openInMaps(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (await MapLauncher.open(item.location ?? '')) return;
    messenger?.showSnackBar(
      SnackBar(
        content: Text(appL10nFor(languageCode).itineraryMapOpenFailed),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final categoryColor = item.color;
    final displayTime = item.formattedTimeRange ?? item.time;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Timeline indicator (Icon node with smooth animated state transition)
          Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: item.isCompleted
                      ? const Color(0xFF10B981)
                      : categoryColor.withValues(alpha: isDark ? 0.25 : 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: item.isCompleted
                        ? const Color(0xFF10B981)
                        : categoryColor,
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: Icon(
                      item.isCompleted ? Icons.check_rounded : item.icon,
                      key: ValueKey(
                        'itinerary_icon_${item.id}_${item.isCompleted}',
                      ),
                      size: 18,
                      color: item.isCompleted ? Colors.white : categoryColor,
                    ),
                  ),
                ),
              ),
              Container(
                width: 2,
                height: 48,
                color: theme.colorScheme.outline.withValues(alpha: 0.18),
              ),
            ],
          ),
          const SizedBox(width: 12),

          // 2. Activity Content Card
          Expanded(
            child: AppCard(
              borderRadius: AppRadius.lg,
              padding: const EdgeInsets.all(12),
              onTap: onEdit,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Badges (Time, Category) & Actions (Complete, Edit, Delete)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Badges on left: Time and Category
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final maxTextWidth = (constraints.maxWidth - 36)
                                .clamp(35.0, 140.0);
                            return Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (displayTime != null &&
                                    displayTime.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.primary
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.access_time_rounded,
                                          size: 12,
                                          color: theme.colorScheme.primary,
                                        ),
                                        const SizedBox(width: 4),
                                        ConstrainedBox(
                                          constraints: BoxConstraints(
                                            maxWidth: maxTextWidth,
                                          ),
                                          child: Text(
                                            displayTime,
                                            style: AppTypography.mono(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: theme.colorScheme.primary,
                                              tabularFigures: true,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                // Category Pill
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: categoryColor.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: maxTextWidth,
                                    ),
                                    child: Text(
                                      appL10nFor(languageCode)
                                          .itinCategoryLabel(item.category),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: categoryColor,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),

                                // Author Pill (ONLY rendered when isCollaborative is true)
                                if (isCollaborative) ...[
                                  Builder(
                                    builder: (context) {
                                      final isMe =
                                          (currentUserId != null &&
                                              item.userId.isNotEmpty &&
                                              item.userId == currentUserId) ||
                                          (currentUserName != null &&
                                              item.createdByName != null &&
                                              item.createdByName!
                                                      .trim()
                                                      .toLowerCase() ==
                                                  currentUserName!
                                                      .trim()
                                                      .toLowerCase());
                                      final label = appL10nFor(languageCode)
                                          .attribution(
                                            item.createdByName,
                                            isMe: isMe,
                                          );
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isMe
                                              ? const Color(0xFF6366F1)
                                                    .withValues(alpha: 0.12)
                                              : const Color(0xFF0EA5E9)
                                                    .withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          border: Border.all(
                                            color: isMe
                                                ? const Color(0xFF6366F1)
                                                      .withValues(alpha: 0.25)
                                                : const Color(0xFF0EA5E9)
                                                      .withValues(alpha: 0.25),
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              isMe
                                                  ? Icons.person_rounded
                                                  : Icons
                                                        .person_outline_rounded,
                                              size: 11,
                                              color: isMe
                                                  ? const Color(0xFF6366F1)
                                                  : const Color(0xFF0EA5E9),
                                            ),
                                            const SizedBox(width: 3.5),
                                            ConstrainedBox(
                                              constraints: BoxConstraints(
                                                maxWidth: maxTextWidth,
                                              ),
                                              child: Text(
                                                label,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: isMe
                                                      ? const Color(0xFF6366F1)
                                                      : const Color(0xFF0EA5E9),
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 6),

                      // Action buttons on right (aligned to trailing edge)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Checkbox Button
                          InkWell(
                            onTap: onToggleCompleted,
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                item.isCompleted
                                    ? Icons.check_box_rounded
                                    : Icons.check_box_outline_blank_rounded,
                                size: 20,
                                color: item.isCompleted
                                    ? const Color(0xFF10B981)
                                    : theme.colorScheme.onSurfaceVariant
                                          .withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                          if (onEdit != null) ...[
                            const SizedBox(width: 2),
                            // Edit Button
                            InkWell(
                              onTap: onEdit,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: theme.colorScheme.primary.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (onDelete != null) ...[
                            const SizedBox(width: 2),
                            // Delete Button
                            InkWell(
                              onTap: onDelete,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: theme.colorScheme.error.withValues(
                                    alpha: 0.75,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (dragHandle != null) ...[
                            const SizedBox(width: 2),
                            dragHandle!,
                          ],
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Title with smooth animated strikethrough
                  AnimatedStrikethroughText(
                    text: item.title,
                    isCrossed: item.isCompleted,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: theme.colorScheme.onSurface,
                    ),
                    strikethroughColor: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF64748B),
                    strokeWidth: 1.8,
                  ),

                  // Location + one-tap "Open in Maps" (read-only action: viewers get it too)
                  if (item.location != null &&
                      item.location!.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    InkWell(
                      key: ValueKey('open_in_maps_${item.id}'),
                      onTap: () => _openInMaps(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              item.location!,
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Tooltip(
                            message: appL10nFor(languageCode)
                                .itineraryOpenInMaps,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                Icons.map_outlined,
                                size: 16,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Description / Notes
                  if (item.description != null &&
                      item.description!.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      item.description!,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.85,
                        ),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  // Cost tag if present
                  if (item.cost != null && item.cost! > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '${item.cost!.toStringAsFixed(2)} ${item.currency ?? "USD"}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
