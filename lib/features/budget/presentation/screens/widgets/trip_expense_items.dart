import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/l10n/l10n_formatters.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/core/utils/currency_formatter.dart';
import 'package:packbuddy/core/utils/date_formatter.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/add_expense_sheet.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/budget_analytics_card.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/trip_expense_style.dart';
import 'package:packbuddy/features/profile/presentation/controllers/profile_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

class ExpenseTileItem extends ConsumerWidget {
  const ExpenseTileItem({
    super.key,
    required this.expense,
    required this.currentTrip,
    this.secondaryBadge,
    this.secondaryIcon,
    this.activeCurrency,
  });

  final Expense expense;
  final Trip currentTrip;
  final String? secondaryBadge;
  final IconData? secondaryIcon;
  final String? activeCurrency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final secondaryBadge = this.secondaryBadge;
    final secondaryIcon = this.secondaryIcon;
    final activeCurrency = this.activeCurrency;

    final categoryColor = expenseCategoryColor(expense.category);
    final categoryIcon = expenseCategoryIcon(expense.category);
    final targetCurrency = activeCurrency ?? currentTrip.defaultCurrency;
    final isCollaborative = currentTrip.isCollaborative;
    final authState = ref.watch(authControllerProvider);
    final profileState = ref.watch(profileControllerProvider);
    final currentUserId = authState.user?.uid;
    final currentUserName =
        profileState.profile?.displayName ??
        authState.user?.displayName ??
        (authState.user?.email != null
            ? authState.user!.email!.split('@').first
            : null);
    final isMe =
        (currentUserId != null && expense.userId == currentUserId) ||
        (currentUserName != null &&
            expense.createdByName != null &&
            expense.createdByName!.trim().toLowerCase() ==
                currentUserName.trim().toLowerCase());
    final authorText = _attributionText(
      context,
      expense,
      isMe: isMe,
      currentUserName: currentUserName,
    );
    final canEdit = currentTrip.canEditBy(
      currentUserId,
      email: authState.user?.email,
    );

    return Dismissible(
      key: Key('exp-tile-${expense.id}'),
      direction: canEdit ? DismissDirection.endToStart : DismissDirection.none,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: 20),
        color: AppColors.errorPastel,
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) {
        AppHaptics.medium();
        ref
            .read(expenseControllerProvider(currentTrip.id).notifier)
            .deleteExpense(expense.id);
      },
      child: InkWell(
        onTap: !canEdit
            ? null
            : () {
                AddExpenseSheet.show(
                  context,
                  tripId: currentTrip.id,
                  defaultCurrency: currentTrip.defaultCurrency,
                  expenseToEdit: expense,
                );
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(categoryIcon, color: categoryColor, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      runSpacing: 2,
                      children: [
                        if (secondaryBadge != null &&
                            secondaryBadge.isNotEmpty) ...[
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (secondaryIcon != null) ...[
                                Icon(
                                  secondaryIcon,
                                  size: 11,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 3),
                              ],
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 100,
                                ),
                                child: Text(
                                  secondaryBadge,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '•',
                            style: TextStyle(
                              fontSize: 10,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        Text(
                          AppDateFormatter.formatMMMd(
                            expense.date,
                            locale: Localizations.localeOf(context)
                                .languageCode,
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        // Author badge (ONLY when currentTrip.isCollaborative is true)
                        if (isCollaborative) ...[
                          Text(
                            '•',
                            style: TextStyle(
                              fontSize: 10,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: isMe
                                  ? const Color(0xFF6366F1)
                                        .withValues(alpha: 0.12)
                                  : const Color(0xFF0EA5E9)
                                        .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isMe
                                      ? Icons.person_rounded
                                      : Icons.person_outline_rounded,
                                  size: 10,
                                  color: isMe
                                      ? const Color(0xFF6366F1)
                                      : const Color(0xFF0EA5E9),
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    authorText,
                                    style: TextStyle(
                                      fontSize: 10,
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
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    CurrencyFormatter.format(
                      expense.amount,
                      currency: expense.currency,
                    ),
                    style: AppTypography.mono(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: theme.colorScheme.onSurface,
                      tabularFigures: true,
                    ),
                  ),
                  if (expense.currency.toUpperCase() !=
                      targetCurrency.toUpperCase()) ...[
                    const SizedBox(height: 2),
                    _convertedAmountLine(
                      context,
                      expense,
                      targetCurrency,
                      theme,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ExpenseListItem extends ConsumerWidget {
  const ExpenseListItem({
    super.key,
    required this.expense,
    required this.currentTrip,
    this.activeCurrency,
  });

  final Expense expense;
  final Trip currentTrip;
  final String? activeCurrency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final activeCurrency = this.activeCurrency;

    final categoryColor = expenseCategoryColor(expense.category);
    final categoryIcon = expenseCategoryIcon(expense.category);
    final paymentIcon = paymentMethodIcon(expense.paymentMethod);
    final targetCurrency = activeCurrency ?? currentTrip.defaultCurrency;
    final isCollaborative = currentTrip.isCollaborative;
    final authState = ref.watch(authControllerProvider);
    final profileState = ref.watch(profileControllerProvider);
    final currentUserId = authState.user?.uid;
    final currentUserName =
        profileState.profile?.displayName ??
        authState.user?.displayName ??
        (authState.user?.email != null
            ? authState.user!.email!.split('@').first
            : null);
    final isMe =
        (currentUserId != null && expense.userId == currentUserId) ||
        (currentUserName != null &&
            expense.createdByName != null &&
            expense.createdByName!.trim().toLowerCase() ==
                currentUserName.trim().toLowerCase());
    final authorText = _attributionText(
      context,
      expense,
      isMe: isMe,
      currentUserName: currentUserName,
    );
    final canEdit = currentTrip.canEditBy(
      currentUserId,
      email: authState.user?.email,
    );

    return Dismissible(
      key: Key(expense.id),
      direction: canEdit ? DismissDirection.endToStart : DismissDirection.none,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: 20),
        decoration: BoxDecoration(
          color: AppColors.errorPastel,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) {
        AppHaptics.medium();
        ref
            .read(expenseControllerProvider(currentTrip.id).notifier)
            .deleteExpense(expense.id);
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: theme.brightness == Brightness.dark
              ? AppColors.surfaceDark
              : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: theme.brightness == Brightness.dark
                    ? AppColors.outlineDark
                    : AppColors.outlineLight,
                width: 1,
              ),
            ),
            child: ListTile(
              onTap: !canEdit
                  ? null
                  : () {
                      AddExpenseSheet.show(
                        context,
                        tripId: currentTrip.id,
                        defaultCurrency: currentTrip.defaultCurrency,
                        expenseToEdit: expense,
                      );
                    },
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(categoryIcon, color: categoryColor, size: 20),
              ),
              title: Text(
                expense.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 2,
                children: [
                  if (expense.paymentMethod != null &&
                      expense.paymentMethod!.isNotEmpty) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          paymentIcon,
                          size: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 110),
                          child: Text(
                            formatPaymentMethod(expense.paymentMethod, l10n),
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '•',
                      style: TextStyle(
                        fontSize: 10,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  Text(
                    AppDateFormatter.formatMMMd(
                      expense.date,
                      locale: Localizations.localeOf(context).languageCode,
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  // Author attribution (ONLY when currentTrip.isCollaborative is true)
                  if (isCollaborative) ...[
                    Text(
                      '•',
                      style: TextStyle(
                        fontSize: 10,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: isMe
                            ? const Color(0xFF6366F1).withValues(alpha: 0.12)
                            : const Color(0xFF0EA5E9).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isMe
                                ? Icons.person_rounded
                                : Icons.person_outline_rounded,
                            size: 10,
                            color: isMe
                                ? const Color(0xFF6366F1)
                                : const Color(0xFF0EA5E9),
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              authorText,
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
                    ),
                  ],
                ],
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    CurrencyFormatter.format(
                      expense.amount,
                      currency: expense.currency,
                    ),
                    style: AppTypography.mono(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: theme.colorScheme.onSurface,
                      tabularFigures: true,
                    ),
                  ),
                  if (expense.currency.toUpperCase() !=
                      targetCurrency.toUpperCase()) ...[
                    const SizedBox(height: 2),
                    _convertedAmountLine(
                      context,
                      expense,
                      targetCurrency,
                      theme,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Spec 5.4: "Paid by X", or "Paid by X • Added by Y" when someone else recorded it.
/// Legacy rows without any name keep the previous "added by" badge.
String _attributionText(
  BuildContext context,
  Expense expense, {
  required bool isMe,
  required String? currentUserName,
}) {
  final lang = Localizations.localeOf(context).languageCode;
  final payer = expense.effectivePayer;
  if (payer.isEmpty) {
    return appL10nFor(lang).attribution(expense.createdByName, isMe: isMe);
  }
  final l10n = AppLocalizations.of(context)!;
  final you = appL10nFor(lang).collabYou;
  final creator = expense.createdByName?.trim() ?? '';
  final payerIsCreator =
      creator.isEmpty || creator.toLowerCase() == payer.toLowerCase();
  final payerIsMe =
      payer.toLowerCase() == currentUserName?.trim().toLowerCase() ||
      (isMe && payerIsCreator);
  final payerLabel = payerIsMe ? you : payer;
  return payerIsCreator
      ? l10n.paidByName(payerLabel)
      : l10n.paidByAndAddedBy(payerLabel, isMe ? you : creator);
}

/// "≈ converted" line; a lock (with the rate as tooltip) marks the rate frozen at entry.
Widget _convertedAmountLine(
  BuildContext context,
  Expense expense,
  String targetCurrency,
  ThemeData theme,
) {
  final text = Text(
    '≈ ${CurrencyFormatter.format(expense.amountIn(targetCurrency), currency: targetCurrency)}',
    style: AppTypography.mono(
      fontSize: 10,
      fontWeight: FontWeight.w500,
      color: theme.colorScheme.onSurfaceVariant,
      tabularFigures: true,
    ),
  );
  if (!expense.hasLockedRate) return text;
  final rate = expense.exchangeRateToTrip!;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Tooltip(
        message: AppLocalizations.of(context)!.lockedExchangeRate(
          expense.currency,
          rate.toStringAsFixed(rate >= 1 ? 2 : 4),
          expense.tripCurrencySnapshot!,
        ),
        child: Icon(
          Icons.lock_outline_rounded,
          size: 10,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(width: 2),
      text,
    ],
  );
}

class CategoryGroupCard extends StatelessWidget {
  const CategoryGroupCard({
    super.key,
    required this.categoryKey,
    required this.expenses,
    required this.totalSpent,
    required this.currentTrip,
    this.activeCurrency,
    required this.isExpanded,
    required this.onToggle,
  });

  final bool isExpanded;
  final VoidCallback onToggle;
  final String categoryKey;
  final List<Expense> expenses;
  final double totalSpent;
  final Trip currentTrip;
  final String? activeCurrency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final activeCurrency = this.activeCurrency;

    final isDark = theme.brightness == Brightness.dark;
    final categoryColor = expenseCategoryColor(categoryKey);
    final categoryIcon = expenseCategoryIcon(categoryKey);
    final categoryName = BudgetAnalyticsCard.getCategoryDisplayName(
      categoryKey,
      l10n,
    );
    final targetCurrency = activeCurrency ?? currentTrip.defaultCurrency;

    final categoryTotal = expenses.fold<double>(
      0.0,
      (sum, e) => sum + e.amountIn(targetCurrency),
    );

    final percentage = totalSpent > 0
        ? ((categoryTotal / totalSpent) * 100).toStringAsFixed(0)
        : '0';

    return Container(
      key: Key('category_group_$categoryKey'),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Category Summary Header
          InkWell(
            key: Key('category_header_$categoryKey'),
            onTap: onToggle,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: categoryColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(categoryIcon, color: categoryColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          categoryName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                formatExpenseCountLabel(
                                  expenses.length,
                                  context,
                                ),
                                style: AppTypography.mono(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.primary,
                                  tabularFigures: true,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: categoryColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '%$percentage',
                                style: AppTypography.mono(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: categoryColor,
                                  tabularFigures: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        CurrencyFormatter.format(
                          categoryTotal,
                          currency: targetCurrency,
                        ),
                        style: AppTypography.mono(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: theme.colorScheme.onSurface,
                          tabularFigures: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),

          // Expenses List for this Category
          if (isExpanded) ...[
            Divider(
              height: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
            ),
            ...expenses.map(
              (expense) => ExpenseTileItem(
                expense: expense,
                currentTrip: currentTrip,
                secondaryBadge: formatPaymentMethod(
                  expense.paymentMethod,
                  l10n,
                ),
                secondaryIcon: paymentMethodIcon(expense.paymentMethod),
                activeCurrency: activeCurrency,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PaymentMethodGroupCard extends StatelessWidget {
  const PaymentMethodGroupCard({
    super.key,
    required this.methodKey,
    required this.expenses,
    required this.totalSpent,
    required this.currentTrip,
    this.activeCurrency,
    required this.isExpanded,
    required this.onToggle,
  });

  final bool isExpanded;
  final VoidCallback onToggle;
  final String methodKey;
  final List<Expense> expenses;
  final double totalSpent;
  final Trip currentTrip;
  final String? activeCurrency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final activeCurrency = this.activeCurrency;

    final isDark = theme.brightness == Brightness.dark;
    final methodColor = paymentMethodColor(methodKey);
    final methodIcon = paymentMethodIcon(methodKey);
    final methodName = formatPaymentMethod(methodKey, l10n);
    final targetCurrency = activeCurrency ?? currentTrip.defaultCurrency;

    final methodTotal = expenses.fold<double>(
      0.0,
      (sum, e) => sum + e.amountIn(targetCurrency),
    );

    final percentage = totalSpent > 0
        ? ((methodTotal / totalSpent) * 100).toStringAsFixed(0)
        : '0';

    return Container(
      key: Key('payment_group_$methodKey'),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Payment Method Summary Header
          InkWell(
            key: Key('payment_header_$methodKey'),
            onTap: onToggle,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: methodColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(methodIcon, color: methodColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          methodName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                formatExpenseCountLabel(
                                  expenses.length,
                                  context,
                                ),
                                style: AppTypography.mono(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.primary,
                                  tabularFigures: true,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: methodColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '%$percentage',
                                style: AppTypography.mono(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: methodColor,
                                  tabularFigures: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        CurrencyFormatter.format(
                          methodTotal,
                          currency: targetCurrency,
                        ),
                        style: AppTypography.mono(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: theme.colorScheme.onSurface,
                          tabularFigures: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),

          // Expenses Breakdown List for this Payment Method
          if (isExpanded) ...[
            Divider(
              height: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
            ),
            ...expenses.map(
              (expense) => ExpenseTileItem(
                expense: expense,
                currentTrip: currentTrip,
                secondaryBadge: BudgetAnalyticsCard.getCategoryDisplayName(
                  expense.category,
                  l10n,
                ),
                secondaryIcon: expenseCategoryIcon(expense.category),
                activeCurrency: activeCurrency,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
