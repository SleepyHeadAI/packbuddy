import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:packbuddy/core/services/security_service.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';
import 'package:packbuddy/features/vault/presentation/screens/document_viewer_screen.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/add_document_sheet.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:path_provider/path_provider.dart';

void openVaultPdfSafely(BuildContext context, Document doc) async {
  final file = File(doc.localImagePath);
  if (!file.existsSync()) {
    // If local file is missing, open DocumentViewerScreen which auto-fetches from cloud/chunks
    if (context.mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: AppScreens.documentViewer),
          builder: (_) => DocumentViewerScreen(document: doc),
        ),
      );
    }
    return;
  }
  try {
    final rawBytes = await file.readAsBytes();
    if (SecurityService.instance.isEncrypted(rawBytes)) {
      final decryptedBytes = await SecurityService.instance.decryptBytes(
        rawBytes,
        userId: doc.userId,
      );
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/pb_vault_preview_${doc.id}.pdf');
      await tempFile.writeAsBytes(decryptedBytes);
      await OpenFilex.open(tempFile.path);
    } else {
      await OpenFilex.open(doc.localImagePath);
    }
  } catch (_) {
    if (context.mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: AppScreens.documentViewer),
          builder: (_) => DocumentViewerScreen(document: doc),
        ),
      );
    }
  }
}

void showVaultUndoDeleteSnackBar(
  BuildContext context,
  WidgetRef ref,
  Document doc,
) {
  final l10n = AppLocalizations.of(context)!;
  final deletedMsg = '${doc.title} ${l10n.deleted}';
  final undoLabel = l10n.undo.toUpperCase();

  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const Icon(
            Icons.delete_outline_rounded,
            color: Colors.white,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              deletedMsg,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      action: SnackBarAction(
        label: undoLabel,
        textColor: const Color(0xFFFDE047),
        onPressed: () {
          ref.read(vaultControllerProvider.notifier).restoreDocument(doc);
        },
      ),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      duration: const Duration(seconds: 4),
      persist: false,
    ),
  );
}

void showVaultDeleteDialog(BuildContext context, WidgetRef ref, Document doc) {
  final l10n = AppLocalizations.of(context)!;
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      backgroundColor: isDark
          ? AppColors.surfaceRaisedDark
          : AppColors.surfaceRaisedLight,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.errorPastel.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              AppIcons.delete,
              color: AppColors.errorPastel,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.deleteDocument,
              style: AppTypography.titleLarge.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        l10n.deleteDocumentConfirm,
        style: AppTypography.bodyMedium.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      actions: [
        AppButton.outline(
          label: l10n.cancel,
          size: AppButtonSize.medium,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
        const SizedBox(width: 8),
        AppButton.destructive(
          label: l10n.deleteDocument,
          leadingIcon: AppIcons.deleteSweep,
          size: AppButtonSize.medium,
          onPressed: () {
            ref.read(vaultControllerProvider.notifier).deleteDocument(doc.id);
            Navigator.of(ctx).pop();
            showVaultUndoDeleteSnackBar(context, ref, doc);
          },
        ),
      ],
    ),
  );
}

void showPassportSlotOptions(
  BuildContext context,
  WidgetRef ref,
  Document passportDoc,
) {
  final l10n = AppLocalizations.of(context)!;
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SafeArea(
      top: false,
      child: Material(
        color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        borderRadius: AppRadius.sheetRadius,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Passport Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.brandAccent.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      AppIcons.passport,
                      size: 22,
                      color: AppColors.brandAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.passportSlot,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          passportDoc.title,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(AppIcons.close, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Option 1: View Passport
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.brandAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    AppIcons.eye,
                    color: AppColors.brandAccent,
                    size: 20,
                  ),
                ),
                title: Text(
                  l10n.viewDocument,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(AppIcons.chevronRight, size: 20),
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      settings: const RouteSettings(
                        name: AppScreens.documentViewer,
                      ),
                      builder: (_) =>
                          DocumentViewerScreen(document: passportDoc),
                    ),
                  );
                },
              ),
              const SizedBox(height: 6),

              // Option 2: Replace / Change Passport (LOCKED to Passport category!)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.warningPastel.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    AppIcons.refresh,
                    color: AppColors.warningPastel,
                    size: 20,
                  ),
                ),
                title: Text(
                  '${l10n.passport} ${l10n.change}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  l10n.saveYourPassport,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(AppIcons.chevronRight, size: 20),
                onTap: () {
                  Navigator.of(ctx).pop();
                  AddDocumentSheet.show(
                    context,
                    initialCategory: 'Passport',
                    isCategoryLocked: true,
                    oldDocumentIdToReplace: passportDoc.id,
                  );
                },
              ),
              const SizedBox(height: 6),

              // Option 3: Delete
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.errorPastel.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    AppIcons.delete,
                    color: AppColors.errorPastel,
                    size: 20,
                  ),
                ),
                title: Text(
                  l10n.deleteDocument,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.errorPastel,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  showVaultDeleteDialog(context, ref, passportDoc);
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
