import 'package:flutter/material.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:packbuddy/core/services/share_service.dart';
import 'package:packbuddy/features/profile/domain/buddy_link.dart';
import 'package:packbuddy/features/profile/domain/user_profile.dart';
import 'package:packbuddy/features/profile/presentation/widgets/user_avatar.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';

/// Interactive modal sheet displaying a traveler's personal QR code and shareable invite link
class MyBuddyQrSheet extends StatelessWidget {
  final UserProfile profile;
  final String languageCode;

  const MyBuddyQrSheet({
    super.key,
    required this.profile,
    required this.languageCode,
  });

  static Future<void> show(
    BuildContext context, {
    required UserProfile profile,
    required String languageCode,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          MyBuddyQrSheet(profile: profile, languageCode: languageCode),
    );
  }

  /// Friends are found by username only, so without one there is nothing scannable to share.
  bool get _hasUsername => profile.username?.trim().isNotEmpty == true;

  String get _inviteUrl => BuddyLink.webUrlFor(profile.username!.trim());

  void _copyLink(BuildContext context) {
    Clipboard.setData(ClipboardData(text: _inviteUrl));
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(appL10nFor(languageCode).friendCopiedToClipboard),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _shareLink(BuildContext context) {
    final name =
        profile.displayName ?? AppLocalizations.of(context)!.emailDefaultName;
    ShareService.shareText(
      text: appL10nFor(languageCode).friendShareInviteText(name, _inviteUrl),
      subject: appL10nFor(languageCode).friendShareInviteSubject,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: AppRadius.sheetRadius,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.3,
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),

            // Sheet Title
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Text(
                appL10nFor(languageCode).friendMyQrCode,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 20),

            // User Info
            UserAvatar(
              photoUrl: profile.photoUrl,
              displayName: profile.displayName,
              size: 64,
            ),
            const SizedBox(height: 10),
            Text(
              profile.displayName?.isNotEmpty == true
                  ? profile.displayName!
                  : AppLocalizations.of(context)!.emailDefaultName,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            if (profile.username != null && profile.username!.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                '@${profile.username!}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
            const SizedBox(height: 20),

            if (!_hasUsername)
              Text(
                AppLocalizations.of(context)!.buddyQrNoUsername,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              // Standard, camera-scannable QR (dark modules on white for contrast in both themes)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.3 : 0.08,
                      ),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: QrImageView(
                  key: const Key('buddy_qr_code'),
                  data: _inviteUrl,
                  size: 192,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  semanticsLabel: appL10nFor(languageCode).friendMyQrCode,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Color(0xFF0F172A),
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Share & Copy Actions
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _copyLink(context),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: Text(
                          appL10nFor(languageCode).friendCopy,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _shareLink(context),
                      icon: const Icon(Icons.share_rounded, size: 16),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: Text(
                          appL10nFor(languageCode).friendShare,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
