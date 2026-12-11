import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:packbuddy/shared/widgets/app_skeleton.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/data/sync_engine/sync_engine.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/core/utils/currency_formatter.dart';
import 'package:packbuddy/core/services/currency_service.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/currency_picker_sheet.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/trip_recap_sheet.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/arrival_guide_card.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/live_trip_toggle_card.dart';
import 'package:packbuddy/core/services/trip_companion_service.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:packbuddy/features/budget/domain/country.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/budget_progress_card.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/budget_analytics_card.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/add_trip_sheet.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/add_expense_sheet.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/settle_up_card.dart';
import 'package:packbuddy/features/budget/presentation/screens/trips_screen.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/share_trip_sheet.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/trip_members_sheet.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/emergency_guide_sheet.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/shared/widgets/quick_actions_sheet.dart';
import 'package:packbuddy/features/itinerary/presentation/screens/itinerary_screen.dart';
import 'package:packbuddy/features/itinerary/presentation/controllers/itinerary_controller.dart';
import 'package:packbuddy/shared/widgets/app_card.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/trip_expense_style.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/trip_expense_items.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/trip_overview_hero_card.dart';
import 'package:packbuddy/shared/widgets/app_empty_state.dart';
import 'package:packbuddy/shared/widgets/app_snackbars.dart';

/// Modern, intuitive Trip Management Hub & Budget Screen
class TripDetailScreen extends ConsumerStatefulWidget {
  final Trip trip;

  const TripDetailScreen({super.key, required this.trip});

  @override
  ConsumerState<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends ConsumerState<TripDetailScreen> {
  final GlobalKey _fabKey = GlobalKey();
  int _viewMode = 0; // 0: All, 1: Category, 2: Payment Method
  String? _selectedCategoryFilter;
  String? _selectedPaymentMethodFilter;
  String? _selectedBudgetCurrency;
  final Set<String> _collapsedCategories = <String>{};
  final Set<String> _collapsedPaymentMethods = <String>{};

  /// K7: an open shared trip stays live even outside the 7-day listener window.
  SyncEngine? _syncEngine;

  @override
  void initState() {
    super.initState();
    _loadPersistedBudgetCurrency();
    if (widget.trip.isCollaborative) {
      try {
        final engine = ref.read(syncEngineProvider.notifier);
        engine.openTrip(widget.trip);
        _syncEngine = engine;
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _syncEngine?.closeTrip(widget.trip);
    super.dispose();
  }

  void _loadPersistedBudgetCurrency() {
    final saved = PreferencesService.instance.getTripBudgetCurrency(
      widget.trip.id,
    );
    if (saved != null && saved.isNotEmpty) {
      _selectedBudgetCurrency = saved;
    }
  }

  Future<void> _handleCurrencyChanged(
    String newCurrency,
    Trip currentTrip,
  ) async {
    final code = newCurrency.toUpperCase().trim();
    if (code == currentTrip.defaultCurrency.toUpperCase()) {
      setState(() {
        _selectedBudgetCurrency = null;
      });
      await PreferencesService.instance.setTripBudgetCurrency(
        currentTrip.id,
        null,
      );
    } else {
      setState(() {
        _selectedBudgetCurrency = code;
      });
      await PreferencesService.instance.setTripBudgetCurrency(
        currentTrip.id,
        code,
      );
      await PreferencesService.instance.setDefaultCurrency(code);
    }
  }

  Future<void> _handleSetAsBaseCurrency(
    String newBaseCurrency,
    Trip currentTrip,
  ) async {
    final code = newBaseCurrency.toUpperCase().trim();
    final updatedTrip = currentTrip.copyWith(
      defaultCurrency: code,
      updatedAt: DateTime.now(),
    );
    await ref.read(tripControllerProvider.notifier).updateTrip(updatedTrip);
    await PreferencesService.instance.setTripBudgetCurrency(
      currentTrip.id,
      null,
    );
    await PreferencesService.instance.setDefaultCurrency(code);
    if (mounted) {
      setState(() {
        _selectedBudgetCurrency = null;
      });
      final lang = Localizations.localeOf(context).languageCode;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          backgroundColor: AppColors.successPastel,
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  appL10nFor(lang).budgetTripCurrencyUpdated(
                    '$code (${CurrencyFormatter.getSymbol(code)})',
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _pickCurrencyForBudget(
    BuildContext context,
    Trip currentTrip,
    String activeCurrency,
  ) async {
    final picked = await CurrencyPickerSheet.show(
      context,
      selectedCurrency: activeCurrency,
      defaultCurrency: currentTrip.defaultCurrency,
    );
    if (picked != null && picked != activeCurrency) {
      await _handleCurrencyChanged(picked, currentTrip);
    }
  }

  void _showDeleteDialog(BuildContext context, Trip tripToDelete) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        backgroundColor: isDark
            ? AppColors.surfaceDark
            : AppColors.surfaceLight,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.errorPastel.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.errorPastel,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.deleteTrip,
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.deleteTripConfirm,
                style: AppTypography.body(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: AppButton.outline(
                      label: l10n.cancel,
                      size: AppButtonSize.medium,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton.destructive(
                      label: l10n.deleteTrip,
                      size: AppButtonSize.medium,
                      onPressed: () {
                        ref
                            .read(tripControllerProvider.notifier)
                            .deleteTrip(tripToDelete.id);
                        Navigator.of(ctx).pop();
                        Navigator.of(context).pop();
                      },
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

  Widget _buildItineraryCard(Trip currentTrip, ThemeData theme, String lang) {
    final itineraryState = ref.watch(itineraryControllerFamily(currentTrip.id));
    final count = itineraryState.totalCount;
    final completed = itineraryState.completedCount;
    final isDark = theme.brightness == Brightness.dark;

    return AppCard(
      borderRadius: AppRadius.lg,
      padding: const EdgeInsets.all(16),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: AppScreens.itinerary),
            builder: (_) => ItineraryScreen(trip: currentTrip),
          ),
        );
      },
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFF0284C7)
                  .withValues(alpha: isDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Center(
              child: Icon(
                Icons.event_note_rounded,
                size: 22,
                color: Color(0xFF0284C7),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appL10nFor(lang).itinItineraryTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  appL10nFor(lang).itinItinerarySubtitle(count, completed),
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
          ),
        ],
      ),
    );
  }

  Widget _buildViewModeSelector(ThemeData theme, AppLocalizations l10n) {
    final isDark = theme.brightness == Brightness.dark;
    final modes = [
      {
        'mode': 0,
        'label': l10n.allFilter,
        'icon': Icons.format_list_bulleted_rounded,
      },
      {'mode': 1, 'label': l10n.category, 'icon': Icons.category_outlined},
      {
        'mode': 2,
        'label': l10n.paymentMethod,
        'icon': Icons.account_balance_wallet_outlined,
      },
    ];

    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: isDark ? 0.6 : 0.4,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
          width: 1,
        ),
      ),
      child: Row(
        children: modes.map((m) {
          final modeIndex = m['mode'] as int;
          final isSelected = _viewMode == modeIndex;

          return Expanded(
            child: InkWell(
              key: Key('expense_view_mode_$modeIndex'),
              onTap: () {
                setState(() {
                  _viewMode = modeIndex;
                });
              },
              borderRadius: BorderRadius.circular(11),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeInOut,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark ? AppColors.surfaceDark : Colors.white)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      m['icon'] as IconData,
                      size: 14,
                      color: isSelected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        m['label'] as String,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCategoryFilterChips(
    List<MapEntry<String, List<Expense>>> entries,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    final totalCount = entries.fold<int>(0, (sum, e) => sum + e.value.length);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FilterChip(
              key: const Key('category_filter_all'),
              selected: _selectedCategoryFilter == null,
              showCheckmark: false,
              label: Text('${l10n.allFilter} ($totalCount)'),
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: _selectedCategoryFilter == null
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: _selectedCategoryFilter == null
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurface,
              ),
              selectedColor: theme.colorScheme.primary,
              onSelected: (_) {
                AppHaptics.selection();
                setState(() {
                  _selectedCategoryFilter = null;
                });
              },
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: _selectedCategoryFilter == null
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
          ),
          ...entries.map((entry) {
            final isSelected = _selectedCategoryFilter == entry.key;
            final catName = BudgetAnalyticsCard.getCategoryDisplayName(
              entry.key,
              l10n,
            );
            final color = expenseCategoryColor(entry.key);
            final icon = expenseCategoryIcon(entry.key);

            return Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: FilterChip(
                key: Key('category_filter_${entry.key}'),
                selected: isSelected,
                showCheckmark: false,
                avatar: Icon(
                  icon,
                  size: 14,
                  color: isSelected ? Colors.white : color,
                ),
                label: Text('$catName (${entry.value.length})'),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : theme.colorScheme.onSurface,
                ),
                selectedColor: color,
                onSelected: (_) {
                  AppHaptics.selection();
                  setState(() {
                    _selectedCategoryFilter = isSelected ? null : entry.key;
                  });
                },
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isSelected
                        ? color
                        : theme.colorScheme.outlineVariant.withValues(
                            alpha: 0.5,
                          ),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodFilterChips(
    List<MapEntry<String, List<Expense>>> entries,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    final totalCount = entries.fold<int>(0, (sum, e) => sum + e.value.length);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FilterChip(
              key: const Key('payment_filter_all'),
              selected: _selectedPaymentMethodFilter == null,
              showCheckmark: false,
              label: Text('${l10n.allFilter} ($totalCount)'),
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: _selectedPaymentMethodFilter == null
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: _selectedPaymentMethodFilter == null
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurface,
              ),
              selectedColor: theme.colorScheme.primary,
              onSelected: (_) {
                AppHaptics.selection();
                setState(() {
                  _selectedPaymentMethodFilter = null;
                });
              },
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: _selectedPaymentMethodFilter == null
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
          ),
          ...entries.map((entry) {
            final isSelected = _selectedPaymentMethodFilter == entry.key;
            final methodName = formatPaymentMethod(entry.key, l10n);
            final color = paymentMethodColor(entry.key);
            final icon = paymentMethodIcon(entry.key);

            return Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: FilterChip(
                key: Key('payment_filter_${entry.key}'),
                selected: isSelected,
                showCheckmark: false,
                avatar: Icon(
                  icon,
                  size: 14,
                  color: isSelected ? Colors.white : color,
                ),
                label: Text('$methodName (${entry.value.length})'),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : theme.colorScheme.onSurface,
                ),
                selectedColor: color,
                onSelected: (_) {
                  AppHaptics.selection();
                  setState(() {
                    _selectedPaymentMethodFilter = isSelected
                        ? null
                        : entry.key;
                  });
                },
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isSelected
                        ? color
                        : theme.colorScheme.outlineVariant.withValues(
                            alpha: 0.5,
                          ),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              ),
            );
          }),
        ],
      ),
    );
  }

  /// Opens the crew sheet; when the user left the trip, closes this screen and confirms it.
  Future<void> _openTripCrew(Trip trip) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final leftMessage = AppLocalizations.of(context)!.leftTripSuccess;
    AppHaptics.light();
    final left = await TripMembersSheet.show(context, trip);
    if (left != true) return;
    await navigator.maybePop();
    messenger.showSnackBar(
      SnackBar(content: Text(leftMessage), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final trips = ref.watch(tripControllerProvider).trips;
    final currentTrip = trips.firstWhere(
      (t) => t.id == widget.trip.id,
      orElse: () => widget.trip,
    );
    if (_selectedBudgetCurrency != null &&
        _selectedBudgetCurrency!.toUpperCase() ==
            currentTrip.defaultCurrency.toUpperCase()) {
      _selectedBudgetCurrency = null;
      PreferencesService.instance.setTripBudgetCurrency(currentTrip.id, null);
    }
    final expenseState = ref.watch(expenseControllerProvider(currentTrip.id));
    final me = ref.watch(authUserProvider);
    final role = currentTrip.roleOf(me?.uid, email: me?.email);
    final canEdit = role != TripRole.viewer;
    final country = Country.findByCode(currentTrip.countryCode);
    final transportIcon = TripsScreen.getTransportIcon(
      currentTrip.transportMode,
    );

    final activeBudgetCurrency =
        _selectedBudgetCurrency ?? currentTrip.defaultCurrency;
    final isCustomBudgetCurrency =
        activeBudgetCurrency.toUpperCase() !=
        currentTrip.defaultCurrency.toUpperCase();
    final displayTotalSpent = isCustomBudgetCurrency
        ? CurrencyService.convert(
            amount: expenseState.totalSpent,
            fromCurrency: currentTrip.defaultCurrency,
            toCurrency: activeBudgetCurrency,
          )
        : expenseState.totalSpent;
    final displayBudgetLimit =
        (isCustomBudgetCurrency && currentTrip.budgetLimit != null)
        ? CurrencyService.convert(
            amount: currentTrip.budgetLimit!,
            fromCurrency: currentTrip.defaultCurrency,
            toCurrency: activeBudgetCurrency,
          )
        : currentTrip.budgetLimit;

    // Grouping by Category
    final Map<String, List<Expense>> categoryGroups = {};
    for (final exp in expenseState.expenses) {
      final key = canonicalExpenseCategoryKey(exp.category);
      categoryGroups.putIfAbsent(key, () => []).add(exp);
    }
    final sortedCategoryEntries = categoryGroups.entries.toList()
      ..sort((a, b) {
        final totalA = Expense.totalIn(a.value, currentTrip.defaultCurrency);
        final totalB = Expense.totalIn(b.value, currentTrip.defaultCurrency);
        return totalB.compareTo(totalA);
      });

    // Grouping by Payment Method
    final Map<String, List<Expense>> paymentGroups = {};
    for (final exp in expenseState.expenses) {
      final key = canonicalPaymentMethodKey(exp.paymentMethod);
      paymentGroups.putIfAbsent(key, () => []).add(exp);
    }
    final sortedPaymentEntries = paymentGroups.entries.toList()
      ..sort((a, b) {
        final totalA = Expense.totalIn(a.value, currentTrip.defaultCurrency);
        final totalB = Expense.totalIn(b.value, currentTrip.defaultCurrency);
        return totalB.compareTo(totalA);
      });

    final filteredCategoryEntries = _selectedCategoryFilter == null
        ? sortedCategoryEntries
        : sortedCategoryEntries
              .where((e) => e.key == _selectedCategoryFilter)
              .toList();

    final filteredPaymentEntries = _selectedPaymentMethodFilter == null
        ? sortedPaymentEntries
        : sortedPaymentEntries
              .where((e) => e.key == _selectedPaymentMethodFilter)
              .toList();

    // Listen for database errors and notify user cleanly
    ref.listen<ExpenseState>(expenseControllerProvider(currentTrip.id), (
      previous,
      next,
    ) {
      if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage) {
        final loadFailed = previous?.isLoading == true && !next.isLoading;
        showAppErrorSnackBar(
          context,
          localizeUserError(l10n, next.errorMessage),
          onRetry: loadFailed
              ? () => ref
                    .read(expenseControllerProvider(currentTrip.id).notifier)
                    .loadExpenses()
              : null,
        );
      }
    });

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Hero(
            tag: 'trip-title-${currentTrip.id}',
            child: Material(
              type: MaterialType.transparency,
              child: Text(
                currentTrip.title,
                style:
                    theme.appBarTheme.titleTextStyle ??
                    theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            },
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.event_note_rounded),
              tooltip: appL10nFor(lang).itinItineraryTitle,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: AppScreens.itinerary),
                    builder: (_) => ItineraryScreen(trip: currentTrip),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.sos_rounded, color: AppColors.errorPastel),
              tooltip: l10n.emergencyGuideTitle,
              onPressed: () => EmergencyGuideSheet.show(context, currentTrip),
            ),
            IconButton(
              icon: const Icon(Icons.share_rounded),
              tooltip: l10n.shareTrip,
              onPressed: () => ShareTripSheet.show(context, currentTrip),
            ),
            if (canEdit)
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: l10n.editTrip,
                onPressed: () {
                  AddTripSheet.show(context, tripToEdit: currentTrip);
                },
              ),
            // Only the owner may delete a trip (firestore.rules); members leave from the crew sheet.
            if (role == TripRole.owner)
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                tooltip: l10n.deleteTrip,
                onPressed: () => _showDeleteDialog(context, currentTrip),
              ),
          ],
        ),
        floatingActionButton: !canEdit
            ? null
            : FloatingActionButton(
                key: _fabKey,
                heroTag: null,
                onPressed: () => QuickActionsSheet.showForTripDetail(
                  context,
                  trip: currentTrip,
                  fabKey: _fabKey,
                ),
                elevation: 3,
                child: const Icon(Icons.add_rounded, size: 26),
              ),
        body: RefreshIndicator(
          onRefresh: () async {
            await CurrencyService.syncRates(force: true);
            await ref
                .read(expenseControllerProvider(widget.trip.id).notifier)
                .loadExpenses();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            scrollCacheExtent: const ScrollCacheExtent.pixels(600.0),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. HERO OVERVIEW CARD
                      TripOverviewHeroCard(
                        currentTrip: currentTrip,
                        country: country,
                        transportIcon: transportIcon,
                        onOpenCrew: () => _openTripCrew(currentTrip),
                      ),
                      const SizedBox(height: 16),

                      // 1.2. TRIP RECAP (O11): finished trips get a shareable card
                      if (currentTrip.isPast) ...[
                        OutlinedButton.icon(
                          key: const Key('trip_recap_button'),
                          onPressed: () =>
                              TripRecapSheet.show(context, currentTrip),
                          icon: const Icon(Icons.auto_awesome_rounded),
                          label: Text(
                            l10n.tripRecapShare,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // 1.5. ITINERARY / DAY-BY-DAY PLANNER CARD
                      _buildItineraryCard(currentTrip, theme, lang),
                      const SizedBox(height: 16),

                      // 1.55. LIVE PROGRESS NOTIFICATION (U5-B, Android)
                      if (!currentTrip.isPast &&
                          TripCompanionService.instance.isSupported) ...[
                        LiveTripToggleCard(trip: currentTrip),
                        const SizedBox(height: 16),
                      ],

                      // 1.6. ARRIVAL GUIDE (O5): offline local basics before / during the trip
                      if (!currentTrip.isPast)
                        ArrivalGuideCard(trip: currentTrip),

                      // 2. BUDGET & ANALYTICS SECTION
                      BudgetProgressCard(
                        budgetLimit: displayBudgetLimit,
                        totalSpent: displayTotalSpent,
                        currency: activeBudgetCurrency,
                        originalCurrency: isCustomBudgetCurrency
                            ? currentTrip.defaultCurrency
                            : null,
                        originalTotalSpent: isCustomBudgetCurrency
                            ? expenseState.totalSpent
                            : null,
                        onCurrencyTap: () => _pickCurrencyForBudget(
                          context,
                          currentTrip,
                          activeBudgetCurrency,
                        ),
                      ),
                      if (expenseState.expenses.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        BudgetAnalyticsCard(
                          expenses: expenseState.expenses,
                          tripCurrency: currentTrip.defaultCurrency,
                          selectedCurrency: activeBudgetCurrency,
                          onCurrencyChanged: (newCurrency) =>
                              _handleCurrencyChanged(newCurrency, currentTrip),
                          onSetAsBaseCurrency: isCustomBudgetCurrency
                              ? () => _handleSetAsBaseCurrency(
                                  activeBudgetCurrency,
                                  currentTrip,
                                )
                              : null,
                          totalSpent: expenseState.totalSpent,
                          trip: currentTrip,
                        ),
                      ],
                      if (currentTrip.isCollaborative &&
                          expenseState.expenses.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        SettleUpCard(
                          trip: currentTrip,
                          expenses: expenseState.expenses,
                          settlements: expenseState.settlements,
                        ),
                      ],
                      if (expenseState.expenses.any(
                        (e) =>
                            e.currency.toUpperCase() !=
                            currentTrip.defaultCurrency.toUpperCase(),
                      )) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer
                                .withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.2,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.currency_exchange_rounded,
                                size: 16,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  CurrencyService.isUsingLiveRates
                                      ? '${l10n.currencySynced} (${CurrencyService.lastUpdatedAt!.day}.${CurrencyService.lastUpdatedAt!.month})'
                                      : l10n.offlineRatesActive,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),

                      // Section Header: Harcamalar & Total Count
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              _getExpensesSectionTitle(context),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (expenseState.expenses.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${expenseState.expenses.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (expenseState.expenses.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _buildViewModeSelector(theme, l10n),
                        if (_viewMode == 1 &&
                            sortedCategoryEntries.length > 1) ...[
                          const SizedBox(height: 10),
                          _buildCategoryFilterChips(
                            sortedCategoryEntries,
                            theme,
                            l10n,
                          ),
                        ],
                        if (_viewMode == 2 &&
                            sortedPaymentEntries.length > 1) ...[
                          const SizedBox(height: 10),
                          _buildPaymentMethodFilterChips(
                            sortedPaymentEntries,
                            theme,
                            l10n,
                          ),
                        ],
                      ],
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),

              // 4. EXPENSES LIST & CATEGORY / PAYMENT BREAKDOWNS
              if (expenseState.isLoading)
                const SliverFillRemaining(
                  child: AppSkeletonList(showHeader: false, itemCount: 4),
                )
              else if (expenseState.expenses.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: AppEmptyState(
                        icon: Icons.receipt_long_rounded,
                        title: l10n.noExpensesYet,
                        message: l10n.noExpensesSubtitle,
                        actions: [
                          if (canEdit)
                            AppButton.primary(
                              label: l10n.addExpense,
                              leadingIcon: Icons.add_rounded,
                              onPressed: () {
                                AddExpenseSheet.show(
                                  context,
                                  tripId: currentTrip.id,
                                  defaultCurrency: currentTrip.defaultCurrency,
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                )
              else if (_viewMode == 0)
                // Mode 0: All Expenses (Flat chronological list)
                SliverPadding(
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    bottom: math.max(
                      120.0,
                      MediaQuery.paddingOf(context).bottom + 100.0,
                    ),
                  ),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final expense = expenseState.expenses[index];
                      return ExpenseListItem(
                        expense: expense,
                        currentTrip: currentTrip,
                        activeCurrency: activeBudgetCurrency,
                      );
                    }, childCount: expenseState.expenses.length),
                  ),
                )
              else if (_viewMode == 1)
                // Mode 1: By Category (Grouped with summary cards & expense lists)
                if (filteredCategoryEntries.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: AppEmptyState(
                          compact: true,
                          icon: Icons.receipt_long_rounded,
                          title: l10n.noExpensesYet,
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.only(
                      left: 20,
                      right: 20,
                      bottom: math.max(
                        120.0,
                        MediaQuery.paddingOf(context).bottom + 100.0,
                      ),
                    ),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final entry = filteredCategoryEntries[index];
                        return CategoryGroupCard(
                          isExpanded: !_collapsedCategories.contains(entry.key),
                          onToggle: () => setState(() {
                            if (_collapsedCategories.contains(entry.key)) {
                              _collapsedCategories.remove(entry.key);
                            } else {
                              _collapsedCategories.add(entry.key);
                            }
                          }),
                          categoryKey: entry.key,
                          expenses: entry.value,
                          totalSpent: expenseState.totalSpent,
                          currentTrip: currentTrip,
                          activeCurrency: activeBudgetCurrency,
                        );
                      }, childCount: filteredCategoryEntries.length),
                    ),
                  )
              else
              // Mode 2: By Payment Method (Grouped with summary cards & breakdown lists)
              if (filteredPaymentEntries.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: AppEmptyState(
                        compact: true,
                        icon: Icons.receipt_long_rounded,
                        title: l10n.noExpensesYet,
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    bottom: math.max(
                      120.0,
                      MediaQuery.paddingOf(context).bottom + 100.0,
                    ),
                  ),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final entry = filteredPaymentEntries[index];
                      return PaymentMethodGroupCard(
                        isExpanded: !_collapsedPaymentMethods.contains(
                          entry.key,
                        ),
                        onToggle: () => setState(() {
                          if (_collapsedPaymentMethods.contains(entry.key)) {
                            _collapsedPaymentMethods.remove(entry.key);
                          } else {
                            _collapsedPaymentMethods.add(entry.key);
                          }
                        }),
                        methodKey: entry.key,
                        expenses: entry.value,
                        totalSpent: expenseState.totalSpent,
                        currentTrip: currentTrip,
                        activeCurrency: activeBudgetCurrency,
                      );
                    }, childCount: filteredPaymentEntries.length),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _getExpensesSectionTitle(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    switch (lang) {
      case 'tr':
        return 'Harcamalar';
      case 'de':
        return 'Ausgaben';
      case 'fr':
        return 'Dépenses';
      case 'es':
        return 'Gastos';
      case 'it':
        return 'Spese';
      case 'pt':
        return 'Despesas';
      case 'ru':
        return 'Расходы';
      case 'nl':
        return 'Uitgaven';
      case 'sv':
        return 'Utgifter';
      case 'pl':
        return 'Wydatki';
      case 'id':
        return 'Pengeluaran';
      case 'vi':
        return 'Chi tiêu';
      case 'el':
        return 'Έξοδα';
      case 'ar':
        return 'المصروفات';
      case 'zh':
        return '支出明细';
      case 'ja':
        return '支出履歴';
      case 'ko':
        return '지출 내역';
      case 'hi':
        return 'खर्च';
      case 'th':
        return 'รายการค่าใช้จ่าย';
      case 'en':
      default:
        return 'Expenses';
    }
  }
}
