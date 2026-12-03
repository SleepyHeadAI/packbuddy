import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

/// Whether a document title names a passport, in any of the 20 app languages.
bool isPassportTitle(String title, AppLocalizations l10n) {
  final t = title.toLowerCase().trim();
  if (t.isEmpty) return false;
  final keywords = [
    'passport',
    'pasaport',
    'passaporte',
    'passeport',
    'passaporto',
    'reisepass',
    'paspoort',
    'paszport',
    'паспорт',
    '여권',
    'パスポート',
    '护照',
    '護照',
    'جواز',
    'पासपोर्ट',
    'paspor',
    'διαβατήριο',
    'หนังสือเดินทาง',
    'hộ chiếu',
    'pass',
    l10n.myPassport.toLowerCase(),
    l10n.passport.toLowerCase(),
    l10n.idAndPassport.toLowerCase(),
  ];
  for (final kw in keywords) {
    if (t.contains(kw)) return true;
  }
  return false;
}

/// Left hero card: gateway to the PIN-protected private photos ("Özel Resimler") filter.
class PrivateSafeGatewayCard extends StatelessWidget {
  const PrivateSafeGatewayCard({
    super.key,
    required this.isSelected,
    required this.isUnlocked,
    required this.privateDocsCount,
    required this.onTap,
  });

  /// The private photos filter is the active category.
  final bool isSelected;
  final bool isUnlocked;
  final int privateDocsCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('private_photos_chip'),
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.errorPastel.withValues(alpha: isDark ? 0.2 : 0.08)
                : (isDark
                      ? AppColors.surfaceRaisedDark
                      : AppColors.surfaceLight),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected
                  ? AppColors.errorPastel
                  : (isUnlocked
                        ? AppColors.errorPastel.withValues(alpha: 0.5)
                        : (isDark
                              ? AppColors.outlineDark
                              : AppColors.outlineLight)),
              width: isSelected ? 1.0 : 0.5,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.errorPastel.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.errorPastel.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isUnlocked ? AppIcons.lockOpen : AppIcons.lock,
                      size: 15,
                      color: AppColors.errorPastel,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isUnlocked
                              ? AppColors.successPastel.withValues(alpha: 0.2)
                              : AppColors.errorPastel.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isUnlocked ? l10n.unlockedBadge : l10n.lockedBadge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: isUnlocked
                                ? AppColors.successPastel
                                : AppColors.errorPastel,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l10n.privateVault,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isSelected
                      ? AppColors.errorPastel
                      : theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Icon(
                    isUnlocked ? AppIcons.photo : AppIcons.shield,
                    size: 11,
                    color: isSelected
                        ? AppColors.errorPastel
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      isUnlocked
                          ? '$privateDocsCount ${l10n.privatePhotos}'
                          : l10n.tapToView,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: isSelected
                            ? AppColors.errorPastel
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Right hero card: the latest passport pinned for quick access, or an add-passport prompt.
class PinnedPassportCard extends StatelessWidget {
  const PinnedPassportCard({
    super.key,
    required this.passportDoc,
    required this.dateFormat,
    required this.onTap,
  });

  final Document? passportDoc;
  final DateFormat dateFormat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final passportDoc = this.passportDoc;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: passportDoc != null
                ? (isDark
                      ? Color.alphaBlend(
                          AppColors.brandAccent.withValues(alpha: 0.08),
                          AppColors.surfaceRaisedDark,
                        )
                      : Color.alphaBlend(
                          AppColors.brandAccent.withValues(alpha: 0.05),
                          AppColors.surfaceLight,
                        ))
                : (isDark
                      ? AppColors.surfaceRaisedDark
                      : AppColors.surfaceLight),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: passportDoc != null
                  ? AppColors.brandAccent.withValues(
                      alpha: isDark ? 0.45 : 0.35,
                    )
                  : (isDark ? AppColors.outlineDark : AppColors.outlineLight),
              width: 0.5,
            ),
            boxShadow: passportDoc != null
                ? [
                    BoxShadow(
                      color: AppColors.brandAccent.withValues(
                        alpha: isDark ? 0.12 : 0.06,
                      ),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.brandAccent.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      AppIcons.passport,
                      size: 15,
                      color: AppColors.brandAccent,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: passportDoc != null
                              ? AppColors.successPastel.withValues(
                                  alpha: isDark ? 0.25 : 0.15,
                                )
                              : AppColors.brandAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          passportDoc != null
                              ? l10n.readyBadge
                              : l10n.pinnedBadge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: passportDoc != null
                                ? AppColors.successPastel
                                : AppColors.brandAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                passportDoc != null
                    ? (isPassportTitle(passportDoc.title, l10n)
                          ? passportDoc.title
                          : l10n.passportSlot)
                    : l10n.passportSlot,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Icon(
                    passportDoc != null ? AppIcons.eye : AppIcons.add,
                    size: 11,
                    color: AppColors.brandAccent,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      passportDoc != null
                          ? (isPassportTitle(passportDoc.title, l10n)
                                ? dateFormat.format(passportDoc.createdAt)
                                : '${passportDoc.title} • ${dateFormat.format(passportDoc.createdAt)}')
                          : l10n.saveYourPassport,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: passportDoc != null
                            ? theme.colorScheme.onSurfaceVariant
                            : AppColors.brandAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
