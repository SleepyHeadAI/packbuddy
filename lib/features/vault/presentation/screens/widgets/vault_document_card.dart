import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/core/utils/date_formatter.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:packbuddy/features/vault/presentation/screens/document_viewer_screen.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/document_expiry_widgets.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/vault_document_actions.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/vault_thumbnail_widget.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';

/// One document tile of the vault grid: swipe right deletes (with undo), swipe left or tap opens
/// the viewer, and the corner actions delete or open the PDF.
class VaultDocumentCard extends StatelessWidget {
  const VaultDocumentCard({
    super.key,
    required this.doc,
    required this.categoryColor,
    required this.categoryIcon,
    required this.categoryLabel,
    required this.attachedTrip,
    required this.onSwipeDelete,
    required this.onDelete,
  });

  final Document doc;
  final Color categoryColor;
  final IconData categoryIcon;
  final String categoryLabel;
  final Trip? attachedTrip;

  /// Deletes through the screen's own ref, so the undo snackbar outlives this tile.
  final VoidCallback onSwipeDelete;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isPdf = doc.isPdf;
    final attachedTrip = this.attachedTrip;
    return RepaintBoundary(
      child: Dismissible(
        key: ValueKey('vault_doc_${doc.id}'),
        direction: DismissDirection.horizontal,
        dragStartBehavior: DragStartBehavior.down,
        background: Container(
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.errorPastel,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: const Icon(
            AppIcons.deleteSweep,
            color: Colors.white,
            size: 24,
          ),
        ),
        secondaryBackground: Container(
          alignment: AlignmentDirectional.centerEnd,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.brandAccent,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: const Icon(AppIcons.eye, color: Colors.white, size: 24),
        ),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.endToStart) {
            Navigator.of(context).push(
              MaterialPageRoute(
                settings: const RouteSettings(name: AppScreens.documentViewer),
                builder: (_) => DocumentViewerScreen(document: doc),
              ),
            );
            return false;
          } else if (direction == DismissDirection.startToEnd) {
            onSwipeDelete();
            return true;
          }
          return false;
        },
        child: AppCard(
          borderRadius: AppRadius.card,
          padding: EdgeInsets.zero,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                settings: const RouteSettings(name: AppScreens.documentViewer),
                builder: (_) => DocumentViewerScreen(document: doc),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Thumbnail / Document Window
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(AppRadius.card),
                      ),
                      child: VaultThumbnailWidget(
                        document: doc,
                        categoryColor: categoryColor,
                        categoryIcon: categoryIcon,
                        fit: BoxFit.cover,
                      ),
                    ),

                    // High-Performance Translucent PDF or Image badge (Zero GPU blur overhead for 120 FPS)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (isPdf ? const Color(0xFFDC2626) : Colors.black)
                                  .withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                            width: 0.5,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPdf ? AppIcons.pdf : AppIcons.photo,
                              size: 10,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isPdf ? l10n.pdfBadge : l10n.imageBadge,
                              style: AppTypography.caption.copyWith(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Expiry flag: only expiring-soon / expired documents
                    PositionedDirectional(
                      start: 8,
                      end: 8,
                      bottom: 8,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: DocumentExpiryBadge(
                          document: doc,
                          showValid: false,
                        ),
                      ),
                    ),

                    // High-Performance Translucent Delete action button (120 FPS fluid scrolling)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: CircleBorder(
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.25),
                            width: 0.5,
                          ),
                        ),
                        child: InkWell(
                          onTap: onDelete,
                          borderRadius: BorderRadius.circular(14),
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(
                              AppIcons.delete,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Document Details Footer
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Category Pill Badge
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: categoryColor.withValues(
                                alpha: isDark ? 0.22 : 0.1,
                              ),
                              borderRadius: BorderRadius.circular(AppRadius.xs),
                              border: Border.all(
                                color: categoryColor.withValues(
                                  alpha: isDark ? 0.35 : 0.2,
                                ),
                                width: 0.5,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  categoryIcon,
                                  size: 10,
                                  color: categoryColor,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    categoryLabel,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: categoryColor,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (isPdf) ...[
                          const SizedBox(width: 4),
                          IconButton(
                            icon: const Icon(AppIcons.arrowForward, size: 15),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: l10n.openPdf,
                            onPressed: () => openVaultPdfSafely(context, doc),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Title
                    Hero(
                      tag: 'doc-title-${doc.id}',
                      child: Material(
                        type: MaterialType.transparency,
                        child: Text(
                          doc.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleSmall.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),

                    // Trip badge or Clean Prose Date (Noto Sans, no monospace leak!)
                    if (attachedTrip != null) ...[
                      Row(
                        children: [
                          const Icon(
                            AppIcons.location,
                            size: 11,
                            color: AppColors.brandAccent,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              attachedTrip.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.brandAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Icon(
                            AppIcons.calendar,
                            size: 10,
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.7),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              AppDateFormatter.formatYMMMd(
                                doc.createdAt,
                                locale: Localizations.localeOf(context)
                                    .languageCode,
                              ),
                              style: AppTypography.caption.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
