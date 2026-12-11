import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/services/share_service.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/core/utils/currency_formatter.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/settle_up.dart';
import 'package:packbuddy/features/budget/domain/settlement.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/budget/presentation/trip_member_directory.dart';
import 'package:packbuddy/features/profile/presentation/controllers/friends_controller.dart';
import 'package:packbuddy/features/profile/presentation/controllers/profile_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';

/// "Who owes whom" for a shared trip: the fewest transfers that settle every balance, in the
/// trip currency. A party of a transfer (or the trip owner) marks it paid in one tap, with undo.
class SettleUpCard extends ConsumerWidget {
  final Trip trip;
  final List<Expense> expenses;
  final List<Settlement> settlements;

  const SettleUpCard({
    super.key,
    required this.trip,
    required this.expenses,
    required this.settlements,
  });

  Future<void> _markPaid(
    BuildContext context,
    WidgetRef ref,
    DebtTransfer transfer,
  ) async {
    AppHaptics.medium();
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(expenseControllerProvider(trip.id).notifier);
    final settlement = await notifier.recordSettlement(
      fromId: transfer.fromId,
      toId: transfer.toId,
      amountMinor: transfer.cents,
      currency: trip.defaultCurrency,
    );
    if (settlement == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.settleUpRecorded),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () => notifier.undoSettlement(settlement.id),
          ),
        ),
      );
  }

  /// O6: plain-text "who owes whom" for a group chat, one localized line per transfer.
  static String shareText({
    required AppLocalizations l10n,
    required String tripTitle,
    required List<DebtTransfer> transfers,
    required String Function(String memberId) labelOf,
    required String currency,
  }) => [
    '${l10n.settleUpTitle} · $tripTitle',
    for (final t in transfers)
      '• ${l10n.settleUpTransferSemantics(labelOf(t.fromId), labelOf(t.toId), CurrencyFormatter.format(t.amountIn(currency), currency: currency, locale: l10n.localeName))}',
    '',
    l10n.shareFooterShort,
  ].join('\n');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final me = ref.watch(authUserProvider);
    final myName = ExpenseController.displayNameFor(
      ref.watch(profileControllerProvider).profile?.displayName,
      me,
    );
    final directory = TripMemberDirectory.build(
      trip: trip,
      expenses: expenses,
      friends: ref.watch(friendsControllerProvider).friends,
      youLabel: appL10nFor(lang).collabYou,
      memberLabel: appL10nFor(lang).collabCollaborator,
      myUid: me?.uid,
      myEmail: me?.email,
      myName: myName,
    );
    final currency = trip.defaultCurrency;
    final transfers = SettleUp.simplify(
      SettleUp.balances(
        members: directory.memberIds,
        expenses: expenses,
        settlements: settlements,
        currency: currency,
        idByName: directory.idByName,
      ),
    );
    final role = trip.roleOf(me?.uid, email: me?.email);
    bool canMark(DebtTransfer t) =>
        role == TripRole.owner ||
        (role == TripRole.editor &&
            (directory.isMe(t.fromId) || directory.isMe(t.toId)));

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.handshake_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.settleUpTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      l10n.settleUpSubtitle(currency),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (transfers.isNotEmpty)
                IconButton(
                  key: const Key('settle_up_share'),
                  tooltip: l10n.settleUpShare,
                  icon: const Icon(Icons.ios_share_rounded),
                  // Shared outside the app: "You" becomes my name.
                  onPressed: () => ShareService.shareText(
                    text: shareText(
                      l10n: l10n,
                      tripTitle: trip.title,
                      transfers: transfers,
                      labelOf: (id) => directory.isMe(id) && myName != null
                          ? myName
                          : directory.labelOf(id),
                      currency: currency,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (transfers.isEmpty)
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: Color(0xFF10B981),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.settleUpAllSettled,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            )
          else
            for (final t in transfers)
              _TransferRow(
                key: ValueKey('settle-${t.fromId}-${t.toId}'),
                from: directory.labelOf(t.fromId),
                to: directory.labelOf(t.toId),
                amount: CurrencyFormatter.format(
                  t.amountIn(currency),
                  currency: currency,
                ),
                onMarkPaid: canMark(t)
                    ? () => _markPaid(context, ref, t)
                    : null,
              ),
        ],
      ),
    );
  }
}

class _TransferRow extends StatelessWidget {
  final String from;
  final String to;
  final String amount;
  final VoidCallback? onMarkPaid;

  const _TransferRow({
    super.key,
    required this.from,
    required this.to,
    required this.amount,
    this.onMarkPaid,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final nameStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Expanded(
              child: Semantics(
                label: l10n.settleUpTransferSemantics(from, to, amount),
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            from,
                            style: nameStyle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          // arrow_forward mirrors itself in RTL locales
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            to,
                            style: nameStyle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      amount,
                      style: AppTypography.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                        tabularFigures: true,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
            if (onMarkPaid != null) ...[
              const SizedBox(width: 8),
              // Up to 60 % of the row: the action label stays whole, the names beside it ellipsize first.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.6,
                ),
                child: AppButton.secondary(
                  label: l10n.settleUpMarkPaid,
                  leadingIcon: Icons.check_rounded,
                  size: AppButtonSize.small,
                  onPressed: onMarkPaid,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
