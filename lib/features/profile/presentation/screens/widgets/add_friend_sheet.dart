import 'package:flutter/material.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/profile/domain/friendship.dart';
import 'package:packbuddy/features/profile/domain/user_profile.dart';
import 'package:packbuddy/features/profile/presentation/controllers/friends_controller.dart';
import 'package:packbuddy/features/profile/presentation/screens/buddy_qr_scanner_screen.dart';
import 'package:packbuddy/features/profile/presentation/screens/widgets/my_buddy_qr_sheet.dart';
import 'package:packbuddy/features/profile/presentation/widgets/user_avatar.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';

/// Interactive modal sheet allowing users to search by @username and dispatch friend requests
class AddFriendSheet extends ConsumerStatefulWidget {
  final UserProfile currentProfile;
  final String languageCode;

  /// Username from a scanned QR / buddy deep link: searched right away.
  final String? initialHandle;

  const AddFriendSheet({
    super.key,
    required this.currentProfile,
    required this.languageCode,
    this.initialHandle,
  });

  static Future<void> show(
    BuildContext context, {
    required UserProfile currentProfile,
    required String languageCode,
    String? initialHandle,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddFriendSheet(
        currentProfile: currentProfile,
        languageCode: languageCode,
        initialHandle: initialHandle,
      ),
    );
  }

  @override
  ConsumerState<AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends ConsumerState<AddFriendSheet> {
  late final TextEditingController _searchController;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    final handle = widget.initialHandle;
    if (handle != null && handle.isNotEmpty) {
      _searchController.text = handle;
      // After the first frame: providers must not change while the tree builds.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onSearchChanged(handle);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    ref.read(friendsControllerProvider.notifier).searchByUsername(val);
  }

  Future<void> _scanQr() async {
    final handle = await BuddyQrScannerScreen.open(context);
    if (handle == null || !mounted) return;
    setState(() => _searchController.text = handle);
    _onSearchChanged(handle);
  }

  Future<void> _sendRequest(String targetUid) async {
    setState(() => _isSending = true);
    final success = await ref
        .read(friendsControllerProvider.notifier)
        .sendRequest(targetUid);
    if (mounted) {
      setState(() => _isSending = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(appL10nFor(widget.languageCode).friendRequestSent),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final friendsState = ref.watch(friendsControllerProvider);
    final currentUid =
        ref.watch(authUserProvider)?.uid ?? widget.currentProfile.uid;
    final lang = widget.languageCode;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: AppRadius.sheetRadius,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  appL10nFor(lang).friendAddFriend,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Search by username
            TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: appL10nFor(lang).friendSearchHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 22),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          ref
                              .read(friendsControllerProvider.notifier)
                              .clearSearch();
                        },
                      )
                    : null,
                filled: true,
                fillColor: isDark
                    ? theme.colorScheme.surfaceContainer
                    : theme.colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.35,
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Search Loading
            if (friendsState.isSearching)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              )
            // Search Result Card
            else if (friendsState.searchResult != null)
              _buildSearchResultCard(
                context,
                friendsState.searchResult!,
                currentUid,
                friendsState,
              )
            // No result found message
            else if (_searchController.text.trim().isNotEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.person_search_rounded,
                        size: 40,
                        color: theme.colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        appL10nFor(lang).friendUserNotFound,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),

            // In-app camera scanner for a buddy's QR code
            _buildShortcutTile(
              key: const Key('scan_buddy_qr_tile'),
              theme: theme,
              icon: Icons.qr_code_scanner_rounded,
              title: AppLocalizations.of(context)!.buddyQrScanTitle,
              subtitle: AppLocalizations.of(context)!.buddyQrScanSubtitle,
              onTap: _scanQr,
            ),
            const SizedBox(height: 10),

            // Shortcut to personal QR Code
            _buildShortcutTile(
              theme: theme,
              icon: Icons.qr_code_2_rounded,
              title: appL10nFor(lang).friendMyQrCode,
              subtitle: appL10nFor(lang).friendShareInviteLink,
              onTap: () {
                Navigator.of(context).pop();
                MyBuddyQrSheet.show(
                  context,
                  profile: widget.currentProfile,
                  languageCode: lang,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShortcutTile({
    Key? key,
    required ThemeData theme,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.colorScheme.primary.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResultCard(
    BuildContext context,
    FriendUserSummary target,
    String currentUid,
    FriendsState state,
  ) {
    final theme = Theme.of(context);
    final lang = widget.languageCode;

    final isSelf = target.uid == currentUid;
    final isAlreadyFriend = state.friends.any((f) => f.uid == target.uid);
    final isPendingOutgoing = state.outgoingRequests.any(
      (r) => r.user.uid == target.uid,
    );
    final isPendingIncoming = state.incomingRequests.any(
      (r) => r.user.uid == target.uid,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: [
          UserAvatar(
            photoUrl: target.photoUrl,
            displayName: target.displayName,
            size: 52,
            fallbackToDeviceUserAvatar: false,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  target.displayName?.isNotEmpty == true
                      ? target.displayName!
                      : 'Traveler',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (target.username != null && target.username!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    '@${target.username!}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
                if (target.travelStatus != null &&
                    target.travelStatus!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    target.travelStatus!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Action Button depending on friendship state
          if (isSelf)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Text(
                  appL10nFor(lang).friendYou,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else if (isAlreadyFriend)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: Color(0xFF10B981),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: Text(
                        appL10nFor(lang).friendBuddy,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (isPendingOutgoing)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Text(
                  '${appL10nFor(lang).friendRequestSent} ⏳',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFF59E0B),
                  ),
                ),
              ),
            )
          else if (isPendingIncoming)
            FilledButton.tonal(
              onPressed: () {
                final req = state.incomingRequests.firstWhere(
                  (r) => r.user.uid == target.uid,
                );
                ref
                    .read(friendsControllerProvider.notifier)
                    .acceptRequest(req.friendshipId);
              },
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Text(appL10nFor(lang).friendAccept),
              ),
            )
          else
            FilledButton.icon(
              onPressed: _isSending ? null : () => _sendRequest(target.uid),
              icon: _isSending
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.person_add_rounded, size: 15),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Text(
                  appL10nFor(lang).friendSendRequest,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
