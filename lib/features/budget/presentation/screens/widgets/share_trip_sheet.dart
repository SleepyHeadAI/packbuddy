import 'package:flutter/material.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/core/services/share_service.dart';
import 'package:packbuddy/core/services/expense_csv_report.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/budget_analytics_card.dart';
import 'package:packbuddy/core/services/pro_entitlement_service.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/paywall_sheet.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/checklist/presentation/controllers/checklist_controller.dart';
import 'package:packbuddy/features/profile/domain/friendship.dart';
import 'package:packbuddy/features/profile/presentation/controllers/friends_controller.dart';
import 'package:packbuddy/features/profile/presentation/screens/widgets/collaborator_avatar_stack.dart';
import 'package:packbuddy/features/profile/presentation/widgets/user_avatar.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/constants/app_constants.dart';

/// Interactive Sheet for Collaborative Trip Sharing (F-1) & Social Sharing (F-8)
class ShareTripSheet extends ConsumerStatefulWidget {
  final Trip trip;

  const ShareTripSheet({super.key, required this.trip});

  static Future<void> show(BuildContext context, Trip trip) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: ShareTripSheet(trip: trip),
      ),
    );
  }

  @override
  ConsumerState<ShareTripSheet> createState() => _ShareTripSheetState();
}

class _ShareTripSheetState extends ConsumerState<ShareTripSheet> {
  final TextEditingController _collabController = TextEditingController();
  String? _inviteCode;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _inviteCode = widget.trip.inviteCode;
    // The server reuses a live code or issues a new one; a stored code may have expired.
    if (AppConstants.kInviteCodeJoinEnabled) {
      _initInviteCode();
    }
    // Legacy `@handle` collaborators get no access under firestore.rules: rewrite them to
    // uids once the friend list is known (microtask: never mutate providers mid-build).
    ref.listenManual<List<FriendUserSummary>>(
      friendsControllerProvider.select((s) => s.friends),
      (_, friends) => Future.microtask(
        () => ref
            .read(tripControllerProvider.notifier)
            .migrateLegacyCollaboratorHandles(widget.trip.id, friends),
      ),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _collabController.dispose();
    super.dispose();
  }

  Future<void> _initInviteCode() async {
    setState(() => _isLoading = true);
    final code = await ref
        .read(tripControllerProvider.notifier)
        .generateInviteCode(widget.trip.id);
    if (mounted) {
      setState(() {
        _inviteCode = code;
        _isLoading = false;
      });
    }
  }

  Future<void> _addCollaborator() async {
    final text = _collabController.text.trim();
    if (text.isEmpty) return;

    // A typed `@handle` of a friend is stored as their uid so the rules grant access.
    final friends = ref.read(friendsControllerProvider).friends;
    await ref
        .read(tripControllerProvider.notifier)
        .addCollaborator(
          widget.trip.id,
          TripController.friendUidForHandle(text, friends) ?? text,
        );
    _collabController.clear();
    setState(() {});
  }

  Future<void> _removeCollaborator(String email) async {
    await ref
        .read(tripControllerProvider.notifier)
        .removeCollaborator(widget.trip.id, email);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    // Watch updated trip from provider
    final trips = ref.watch(tripControllerProvider).trips;
    final currentTrip = trips.firstWhere(
      (t) => t.id == widget.trip.id,
      orElse: () => widget.trip,
    );
    final code = _inviteCode ?? currentTrip.inviteCode ?? '...';
    final collabFriends = ref.watch(friendsControllerProvider).friends;
    final isOwner = currentTrip.isOwnedBy(ref.watch(authUserProvider)?.uid);

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: AppRadius.sheetRadius,
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.5,
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Title Header
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.share_rounded,
                        color: theme.colorScheme.primary,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n?.shareTrip ?? 'Share & Collaborate',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        Text(
                          currentTrip.title.isNotEmpty
                              ? currentTrip.title
                              : currentTrip.destination,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Membership (invite code, friends, collaborators) is owner-only (firestore.rules);
              // other members still get the read-only sharing options below.
              if (isOwner) ...[
                // Feature F-1: Invite Code Card (hidden in v1.0: invite-code join is disabled)
                if (AppConstants.kInviteCodeJoinEnabled) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.25,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n?.inviteCode ?? 'Collaborator Invite Code',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            if (_isLoading)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                code,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                            IconButton.filledTonal(
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              tooltip: l10n?.copyCode ?? 'Copy Code',
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: code));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      l10n?.codeCopied ??
                                          'Invite code copied to clipboard',
                                    ),
                                    duration: const Duration(seconds: 2),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 6),
                            IconButton.filled(
                              icon: const Icon(Icons.send_rounded, size: 18),
                              tooltip: l10n?.shareTripInvite ?? 'Send Invite',
                              onPressed: () {
                                ShareService.shareInviteCode(
                                  trip: currentTrip,
                                  inviteCode: code,
                                  l10n: l10n,
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Feature: Quick Add from Friends
                Builder(
                  builder: (context) {
                    final friends = ref
                        .watch(friendsControllerProvider)
                        .friends;
                    if (friends.isEmpty) return const SizedBox.shrink();
                    final lang = Localizations.localeOf(context).languageCode;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                appL10nFor(lang).friendAddFromFriends,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Text(
                              '${friends.length}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          // Two text lines per chip: grow with the user's text scale.
                          height: MediaQuery.textScalerOf(context).scale(52),
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            itemCount: friends.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final friend = friends[index];
                              // Shown to the user; the stored collaborator entry is the uid.
                              final handle =
                                  friend.username != null &&
                                      friend.username!.isNotEmpty
                                  ? '@${friend.username}'
                                  : (friend.displayName ?? '');
                              // Matches the uid and legacy `@handle` / name entries.
                              final matches = currentTrip.collaborators
                                  .where(
                                    (c) =>
                                        CollaboratorAvatarStack.matchFriend(c, [
                                          friend,
                                        ]) !=
                                        null,
                                  )
                                  .toList();
                              final isAdded = matches.isNotEmpty;

                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () async {
                                  AppHaptics.light();
                                  if (isAdded) {
                                    for (final entry in matches) {
                                      await _removeCollaborator(entry);
                                    }
                                  } else {
                                    await ref
                                        .read(tripControllerProvider.notifier)
                                        .addCollaborator(
                                          widget.trip.id,
                                          friend.uid,
                                        );
                                    if (mounted) setState(() {});
                                  }
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isAdded
                                        ? theme.colorScheme.primaryContainer
                                              .withValues(alpha: 0.5)
                                        : theme
                                              .colorScheme
                                              .surfaceContainerHighest
                                              .withValues(alpha: 0.4),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isAdded
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.outlineVariant
                                                .withValues(alpha: 0.4),
                                      width: isAdded ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      UserAvatar(
                                        photoUrl: friend.photoUrl,
                                        displayName: friend.displayName,
                                        size: 28,
                                      ),
                                      const SizedBox(width: 8),
                                      Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            friend.displayName?.isNotEmpty ==
                                                    true
                                                ? friend.displayName!
                                                : (friend.username ?? 'Friend'),
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            handle,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              color: isAdded
                                                  ? theme.colorScheme.primary
                                                  : theme
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                              fontWeight: isAdded
                                                  ? FontWeight.w700
                                                  : FontWeight.normal,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        isAdded
                                            ? Icons.check_circle_rounded
                                            : Icons.add_circle_outline_rounded,
                                        size: 16,
                                        color: isAdded
                                            ? theme.colorScheme.primary
                                            : theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                    );
                  },
                ),

                // Collaborators List
                Text(
                  '${l10n?.collaborators ?? 'Collaborators'} (${currentTrip.collaborators.length})',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),

                // Collaborator input
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _collabController,
                        decoration: InputDecoration(
                          hintText:
                              l10n?.collaboratorEmailOrNameHint ??
                              'alex@example.com / Name',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onSubmitted: (_) => _addCollaborator(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: _addCollaborator,
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      child: const Icon(Icons.person_add_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Collaborator chips
                if (currentTrip.collaborators.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: currentTrip.collaborators.map((entry) {
                      // Entries are uids (or legacy handles / e-mails): show `@username` or a name.
                      final friend = CollaboratorAvatarStack.matchFriend(
                        entry,
                        collabFriends,
                      );
                      final label = friend?.username?.isNotEmpty == true
                          ? '@${friend!.username}'
                          : (friend == null &&
                                CollaboratorAvatarStack.looksLikeUid(entry))
                          ? appL10nFor(
                              Localizations.localeOf(context).languageCode,
                            ).collabCollaborator
                          : CollaboratorAvatarStack.labelFor(
                              entry,
                              collabFriends,
                            );
                      return Chip(
                        avatar: CircleAvatar(
                          backgroundColor: theme.colorScheme.primary.withValues(
                            alpha: 0.2,
                          ),
                          child: Text(
                            label.replaceFirst('@', '').isNotEmpty
                                ? label.replaceFirst('@', '')[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        label: Text(
                          label,
                          style: const TextStyle(fontSize: 11),
                        ),
                        deleteIcon: const Icon(Icons.close_rounded, size: 14),
                        onDeleted: () => _removeCollaborator(entry),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 18),
              ],

              // Social Sharing Options (F-8)
              Divider(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
              ),
              const SizedBox(height: 12),
              Text(
                l10n?.shareTrip ?? 'Share Itinerary & Checklist',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.text_snippet_rounded, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: Text(
                          l10n?.shareTrip ?? 'Itinerary',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        alignment: Alignment.center,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        if (!_canExport('share_trip_summary')) return;
                        final expenses = ref
                            .read(expenseControllerProvider(currentTrip.id))
                            .expenses;
                        final items = ref
                            .read(checklistControllerProvider)
                            .items;
                        ShareService.shareTripSummary(
                          trip: currentTrip,
                          expenses: expenses
                              .where((e) => e.tripId == currentTrip.id)
                              .toList(),
                          items: items
                              .where((i) => i.tripId == currentTrip.id)
                              .toList(),
                          l10n: l10n,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.checklist_rounded, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: Text(
                          l10n?.shareChecklist ?? 'Checklist',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        alignment: Alignment.center,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        final items = ref
                            .read(checklistControllerProvider)
                            .items;
                        ShareService.shareChecklist(
                          tripTitle: currentTrip.title.isNotEmpty
                              ? currentTrip.title
                              : currentTrip.destination,
                          items: items
                              .where((i) => i.tripId == currentTrip.id)
                              .toList(),
                          l10n: l10n,
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey('share_expense_csv'),
                  icon: const Icon(Icons.table_chart_rounded, size: 18),
                  label: Text(
                    (l10n ?? appL10nFor()).csvExportButton,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    if (!_canExport('share_trip_csv')) return;
                    final t = l10n ?? appL10nFor();
                    final messenger = ScaffoldMessenger.of(context);
                    final expenses = ref
                        .read(expenseControllerProvider(currentTrip.id))
                        .expenses;
                    try {
                      await ExpenseCsvReport.share(
                        trip: currentTrip,
                        expenses: expenses
                            .where((e) => e.tripId == currentTrip.id)
                            .toList(),
                        l10n: t,
                        categoryLabel: (c) =>
                            BudgetAnalyticsCard.getCategoryDisplayName(c, t),
                      );
                    } catch (_) {
                      messenger.showSnackBar(
                        SnackBar(content: Text(t.csvExportFailed)),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pro gate shared by the text summary and the CSV report; non-Pro users see the paywall.
  bool _canExport(String gateContext) {
    if (ProFeatureGate.canExportBudget(
      isPro: ref.read(proSubscriptionProvider).isPro,
    )) {
      return true;
    }
    TelemetryService.instance.logProGateHit(
      featureKey: 'export_locked',
      context: gateContext,
    );
    PaywallSheet.show(
      context,
      triggerSource: 'export_locked',
      highlightFeature: 'export_locked',
    );
    return false;
  }
}

/// Dialog for joining a trip with 6-digit invite code (F-1)
class JoinTripDialog extends StatefulWidget {
  const JoinTripDialog({super.key});

  static Future<Trip?> show(BuildContext context) {
    return showDialog<Trip>(
      context: context,
      builder: (ctx) => const JoinTripDialog(),
    );
  }

  @override
  State<JoinTripDialog> createState() => _JoinTripDialogState();
}

class _JoinTripDialogState extends State<JoinTripDialog> {
  final TextEditingController _codeController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    return Consumer(
      builder: (context, ref, child) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          title: Row(
            children: [
              Icon(Icons.group_add_rounded, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n?.joinSharedTrip ?? 'Join Shared Trip',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n?.enterInviteCode ??
                    'Enter the 6-character code shared by the trip organizer:',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: l10n?.tripCodePlaceholder ?? 'e.g. PB-A1B2C',
                  errorText: _error,
                  prefixIcon: const Icon(Icons.vpn_key_rounded, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n?.cancel ?? 'Cancel'),
            ),
            FilledButton(
              onPressed: _isLoading
                  ? null
                  : () async {
                      final code = _codeController.text.trim();
                      if (code.isEmpty) return;

                      setState(() {
                        _isLoading = true;
                        _error = null;
                      });

                      final nav = Navigator.of(context);
                      final messenger = ScaffoldMessenger.of(context);

                      final joined = await ref
                          .read(tripControllerProvider.notifier)
                          .joinTripByInviteCode(code);

                      if (!mounted) return;

                      if (joined != null) {
                        nav.pop(joined);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n?.joinSuccess ?? 'Successfully joined trip!',
                            ),
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: AppColors.successPastel,
                          ),
                        );
                      } else {
                        setState(() {
                          _isLoading = false;
                          _error =
                              l10n?.invalidInviteCode ??
                              'Invalid or expired invite code';
                        });
                      }
                    },
              child: _isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n?.confirm ?? 'Join'),
            ),
          ],
        );
      },
    );
  }
}
