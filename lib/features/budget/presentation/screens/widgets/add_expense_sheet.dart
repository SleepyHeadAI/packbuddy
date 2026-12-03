import 'package:flutter/material.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:packbuddy/features/budget/presentation/trip_access.dart';
import 'package:packbuddy/core/utils/date_formatter.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/core/utils/currency_formatter.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/currency_service.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/core/services/app_widget_service.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/settle_up.dart';
import 'package:packbuddy/features/budget/presentation/trip_member_directory.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/profile/presentation/controllers/friends_controller.dart';
import 'package:packbuddy/features/profile/presentation/controllers/profile_controller.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';

import 'currency_picker_sheet.dart';

import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';

/// Modal bottom sheet to add or edit an expense with multi-currency, payment method, dynamic category, and notes
class AddExpenseSheet extends ConsumerStatefulWidget {
  final String tripId;
  final String defaultCurrency;
  final Expense? expenseToEdit;

  const AddExpenseSheet({
    super.key,
    required this.tripId,
    required this.defaultCurrency,
    this.expenseToEdit,
  });

  static Future<void> show(
    BuildContext context, {
    required String tripId,
    required String defaultCurrency,
    Expense? expenseToEdit,
  }) {
    if (expenseToEdit == null &&
        PreferencesService.instance.getRestrictedFeatures().contains(
          'expense_add',
        )) {
      final l10n = AppLocalizations.of(context);
      final msg = l10n != null
          ? l10n.adminFeatureRestrictedNotice
          : 'This feature has been restricted by an administrator.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: AppColors.errorPastel,
          content: Text(
            msg,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
      return Future.value();
    }
    if (blockIfReadOnlyTrip(context, tripId)) return Future.value();
    return showModalBottomSheet(
      context: context,
      routeSettings: const RouteSettings(name: AppScreens.budget),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        reverseDuration: Duration(milliseconds: 200),
        reverseCurve: Curves.easeInCubic,
      ),
      builder: (_) => RepaintBoundary(
        child: AddExpenseSheet(
          tripId: tripId,
          defaultCurrency: defaultCurrency,
          expenseToEdit: expenseToEdit,
        ),
      ),
    );
  }

  @override
  ConsumerState<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends ConsumerState<AddExpenseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _titleController = TextEditingController();
  final _customCategoryController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String _selectedCategory = 'Food';
  String _selectedPaymentMethod = 'CreditCard';
  late String _selectedCurrency;

  /// Payer member id picked by the trip owner on shared trips (set on the first build).
  String? _selectedPayer;

  /// Set on build: whether the owner-only payer picker is shown, the user's own name and the
  /// member directory of a shared trip (null on solo trips: no payer / split UI at all).
  bool _payerPickerVisible = false;
  String? _myName;
  TripMemberDirectory? _directory;

  /// Split of a shared-trip expense: the members sharing it and, in custom mode, their shares.
  Set<String>? _splitIds;
  bool _customSplit = false;
  final Map<String, TextEditingController> _shareControllers = {};
  String? _splitError;

  static const List<Map<String, dynamic>> _paymentMethods = [
    {'key': 'CreditCard', 'icon': Icons.credit_card_rounded},
    {'key': 'Online', 'icon': Icons.language_rounded},
    {'key': 'Cash', 'icon': Icons.payments_outlined},
    {'key': 'DebitCard', 'icon': Icons.account_balance_wallet_outlined},
    {'key': 'DigitalWallet', 'icon': Icons.contactless_outlined},
  ];

  String _getPaymentLabel(String key, AppLocalizations l10n) {
    switch (key) {
      case 'CreditCard':
        return l10n.creditCard;
      case 'Online':
        return l10n.onlinePayment;
      case 'Cash':
        return l10n.cash;
      case 'DebitCard':
        return l10n.debitCard;
      case 'DigitalWallet':
        return l10n.digitalWallet;
      default:
        return key;
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.expenseToEdit != null) {
      final exp = widget.expenseToEdit!;
      _selectedCurrency = exp.currency;
      _amountController.text = exp.amount.toString();
      _titleController.text = exp.title;
      _selectedDate = exp.date;
      if (exp.notes != null) {
        _notesController.text = exp.notes!;
      }
      if (exp.paymentMethod != null &&
          _paymentMethods.any((m) => m['key'] == exp.paymentMethod)) {
        _selectedPaymentMethod = exp.paymentMethod!;
      }
      const standardCategories = [
        'Food',
        'Transport',
        'Accommodation',
        'Entertainment',
        'Other',
      ];
      if (standardCategories.contains(exp.category)) {
        _selectedCategory = exp.category;
      } else {
        _selectedCategory = 'Other';
        _customCategoryController.text = exp.category;
      }
    } else {
      _selectedCurrency = widget.defaultCurrency;
    }
    _amountController.addListener(_onAmountChanged);
  }

  void _onAmountChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _amountController.removeListener(_onAmountChanged);
    _amountController.dispose();
    _titleController.dispose();
    _customCategoryController.dispose();
    _notesController.dispose();
    for (final c in _shareControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _showCurrencyPicker() async {
    final picked = await CurrencyPickerSheet.show(
      context,
      selectedCurrency: _selectedCurrency,
      defaultCurrency: widget.defaultCurrency,
    );
    if (picked != null && picked != _selectedCurrency) {
      setState(() => _selectedCurrency = picked);
    }
  }

  Future<void> _pickDate() async {
    final theme = Theme.of(context);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: theme.copyWith(colorScheme: theme.colorScheme),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() ?? false) {
      final amount = double.parse(_amountController.text.trim());
      final notes = _notesController.text.trim().isNotEmpty
          ? _notesController.text.trim()
          : null;

      final categoryToSave =
          (_selectedCategory == 'Other' &&
              _customCategoryController.text.trim().isNotEmpty)
          ? _customCategoryController.text.trim()
          : _selectedCategory;

      final split = _resolveSplit(amount);
      if (split == null) return;

      // Only the owner assigns payers; everyone else keeps the default / existing payer.
      // The name is a display snapshot (CSV, legacy UI); the id drives the debt summary.
      final payerId = _payerPickerVisible ? _selectedPayer : null;
      final payerIsMe = payerId != null && (_directory?.isMe(payerId) ?? false);
      final pickedPayer = payerId == null
          ? null
          : (payerIsMe ? _myName : _directory!.labelOf(payerId));

      if (widget.expenseToEdit != null) {
        final updated = widget.expenseToEdit!.copyWith(
          title: _titleController.text.trim(),
          amount: amount,
          currency: _selectedCurrency,
          category: categoryToSave,
          date: _selectedDate,
          paymentMethod: _selectedPaymentMethod,
          notes: notes,
          updatedAt: DateTime.now(),
          paidByName: pickedPayer,
          paidByUid: payerId,
          splitAmong: split.among,
          splitAmounts: split.amounts,
          clearSplitAmounts: split.among != null && split.amounts == null,
        );
        await ref
            .read(expenseControllerProvider(widget.tripId).notifier)
            .updateExpense(updated);
        AppHaptics.light();
        ref.read(tripControllerProvider.notifier).loadTrips();
        AppWidgetService.syncCurrentState().catchError((_) {});
        if (mounted) {
          Navigator.of(context).pop();
        }
        return;
      }

      await ref
          .read(expenseControllerProvider(widget.tripId).notifier)
          .addExpense(
            title: _titleController.text.trim(),
            amount: amount,
            currency: _selectedCurrency,
            category: categoryToSave,
            date: _selectedDate,
            paymentMethod: _selectedPaymentMethod,
            notes: notes,
            // "me" on a new expense = creator, which effectivePayer already falls back to
            paidByName: payerIsMe ? null : pickedPayer,
            paidByUid: payerId,
            splitAmong: split.among,
            splitAmounts: split.amounts,
          );

      AppHaptics.light();
      ref.read(tripControllerProvider.notifier).loadTrips();
      AppWidgetService.syncCurrentState().catchError((_) {});

      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  static double? _parseAmount(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  /// Members shown in the split section: the trip's members plus any former member the edited
  /// expense is still split with.
  List<String> get _splitMembers => [
    ..._directory!.memberIds,
    ...?_splitIds?.where((id) => !_directory!.memberIds.contains(id)),
  ];

  /// Split to save, or null (with [_splitError] shown) when the input is invalid.
  /// Solo trips have no split: every field stays as it is.
  ({List<String>? among, Map<String, double>? amounts})? _resolveSplit(
    double amount,
  ) {
    if (_directory == null) return (among: null, amounts: null);
    final l10n = AppLocalizations.of(context)!;
    String? error;
    ({List<String>? among, Map<String, double>? amounts})? result;
    if (!_customSplit) {
      final ids = _splitMembers.where(_splitIds!.contains).toList();
      if (ids.isEmpty) {
        error = l10n.splitSelectAtLeastOne;
      } else {
        result = (among: ids, amounts: null);
      }
    } else {
      final shares = <String, double>{
        for (final id in _splitMembers)
          if ((_parseAmount(_shareControllers[id]?.text ?? '') ?? 0) > 0)
            id: _parseAmount(_shareControllers[id]!.text)!,
      };
      final sum = shares.values.fold<double>(0, (a, b) => a + b);
      if (shares.isEmpty) {
        error = l10n.splitSelectAtLeastOne;
      } else if ((sum - amount).abs() >= 0.005) {
        error = l10n.splitMustTotal(
          CurrencyFormatter.format(amount, currency: _selectedCurrency),
        );
      } else {
        result = (among: shares.keys.toList(), amounts: shares);
      }
    }
    setState(() => _splitError = error);
    return result;
  }

  /// Custom mode starts from the equal split of the current amount (cent-exact).
  void _setCustomSplit(bool custom) {
    AppHaptics.selection();
    setState(() {
      _customSplit = custom;
      _splitError = null;
      if (!custom) return;
      final amount = _parseAmount(_amountController.text) ?? 0;
      final ids = _splitMembers.where(_splitIds!.contains).toList();
      final cents = SettleUp.allocate((amount * 100).round(), {
        for (final id in ids) id: 1.0,
      });
      for (final id in _splitMembers) {
        final share = cents[id];
        _shareControllers.putIfAbsent(id, TextEditingController.new).text =
            share == null ? '' : (share / 100).toStringAsFixed(2);
      }
    });
  }

  /// First build of a shared trip: payer and split defaults (edit = the expense's own values;
  /// a legacy row without ids resolves its payer exactly like the debt summary does).
  void _initSharedDefaults(TripMemberDirectory directory) {
    final exp = widget.expenseToEdit;
    _selectedPayer ??= exp == null
        ? (directory.myId ?? '')
        : SettleUp.payerOf(
            exp,
            members: directory.memberIds,
            idByName: directory.idByName,
          );
    if (_splitIds != null) return;
    _splitIds = {
      ...(exp?.splitAmounts?.keys ?? exp?.splitAmong ?? directory.memberIds),
    };
    final custom = exp?.splitAmounts;
    if (custom != null) {
      _customSplit = true;
      for (final e in custom.entries) {
        _shareControllers[e.key] = TextEditingController(
          text: e.value.toStringAsFixed(2),
        );
      }
    }
  }

  /// Owner-only payer picker for shared trips: every member, "You (Owner)" first.
  Widget? _buildPayerPicker(ThemeData theme, AppLocalizations l10n) {
    final trip = ref
        .watch(tripControllerProvider)
        .trips
        .where((t) => t.id == widget.tripId)
        .firstOrNull;
    final authUser = ref.watch(authUserProvider);
    _myName = ExpenseController.displayNameFor(
      ref.watch(profileControllerProvider).profile?.displayName,
      authUser,
    );
    final lang = Localizations.localeOf(context).languageCode;
    if (trip == null || !trip.isCollaborative) {
      _directory = null;
      _payerPickerVisible = false;
      return null;
    }
    final directory = TripMemberDirectory.build(
      trip: trip,
      expenses: ref.watch(expenseControllerProvider(widget.tripId)).expenses,
      friends: ref.watch(friendsControllerProvider).friends,
      youLabel: appL10nFor(lang).collabYou,
      memberLabel: appL10nFor(lang).collabCollaborator,
      myUid: authUser?.uid,
      myEmail: authUser?.email,
      myName: _myName,
    );
    _directory = directory;
    _initSharedDefaults(directory);
    _payerPickerVisible = trip.isOwnedBy(authUser?.uid);
    if (!_payerPickerVisible) return null;

    final options = [
      ...directory.memberIds,
      if (!directory.memberIds.contains(_selectedPayer))
        _selectedPayer!, // former member when editing
    ];

    return DropdownButtonFormField<String>(
      initialValue: _selectedPayer,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: l10n.paidByLabel,
        prefixIcon: const Icon(Icons.account_balance_wallet_outlined, size: 20),
      ),
      items: [
        for (final id in options)
          DropdownMenuItem(
            value: id,
            child: Row(
              children: [
                Icon(
                  directory.isMe(id)
                      ? Icons.person_rounded
                      : Icons.person_outline_rounded,
                  size: 18,
                  color: directory.isMe(id)
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    directory.isMe(id)
                        ? '${appL10nFor(lang).collabYou} (${appL10nFor(lang).collabOwner})'
                        : directory.labelOf(id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
      onChanged: (value) {
        AppHaptics.selection();
        setState(() => _selectedPayer = value ?? _selectedPayer);
      },
    );
  }

  /// "Split between" for shared trips: everyone equally by default (zero taps), or custom
  /// amounts per person that must add up to the expense amount.
  Widget? _buildSplitSection(ThemeData theme, AppLocalizations l10n) {
    final directory = _directory;
    if (directory == null) return null;
    final members = _splitMembers;
    final amount = _parseAmount(_amountController.text) ?? 0;
    final assigned = members.fold<double>(
      0,
      (sum, id) => sum + (_parseAmount(_shareControllers[id]?.text ?? '') ?? 0),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.call_split_rounded,
              size: 18,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.splitBetween,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: false,
              label: Text(
                l10n.splitEqually,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment(
              value: true,
              label: Text(
                l10n.splitCustom,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          selected: {_customSplit},
          onSelectionChanged: (selection) => _setCustomSplit(selection.first),
        ),
        const SizedBox(height: 8),
        if (!_customSplit)
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final id in members)
                FilterChip(
                  key: ValueKey('split-chip-$id'),
                  label: Text(
                    directory.labelOf(id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  selected: _splitIds!.contains(id),
                  onSelected: (selected) {
                    AppHaptics.selection();
                    setState(() {
                      _splitError = null;
                      selected ? _splitIds!.add(id) : _splitIds!.remove(id);
                    });
                  },
                ),
            ],
          )
        else ...[
          for (final id in members)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      directory.labelOf(id),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 120,
                    child: TextField(
                      key: ValueKey('split-share-$id'),
                      controller: _shareControllers.putIfAbsent(
                        id,
                        TextEditingController.new,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.end,
                      onChanged: (_) => setState(() => _splitError = null),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: '0',
                        prefixText:
                            '${CurrencyFormatter.getSymbol(_selectedCurrency)} ',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text(
            l10n.splitLeftToAssign(
              CurrencyFormatter.format(
                amount - assigned,
                currency: _selectedCurrency,
              ),
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: (amount - assigned).abs() < 0.005
                  ? const Color(0xFF10B981)
                  : theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (_splitError != null) ...[
          const SizedBox(height: 6),
          Text(
            _splitError!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(expenseControllerProvider(widget.tripId));
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final payerPicker = _buildPayerPicker(theme, l10n);
    final splitSection = _buildSplitSection(theme, l10n);

    final categories = [
      {
        'key': 'Food',
        'label': l10n.food,
        'icon': Icons.restaurant_rounded,
        'color': AppColors.primaryAmber,
      },
      {
        'key': 'Transport',
        'label': l10n.transport,
        'icon': Icons.directions_subway_rounded,
        'color': AppColors.secondaryLight,
      },
      {
        'key': 'Accommodation',
        'label': l10n.accommodation,
        'icon': Icons.hotel_rounded,
        'color': AppColors.tertiaryLight,
      },
      {
        'key': 'Entertainment',
        'label': l10n.entertainment,
        'icon': Icons.attractions_rounded,
        'color': AppColors.actionGold,
      },
      {
        'key': 'Other',
        'label': l10n.other,
        'icon': Icons.more_horiz_rounded,
        'color': theme.colorScheme.outline,
      },
    ];

    final isDark = theme.brightness == Brightness.dark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        borderRadius: AppRadius.sheetRadius,
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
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
                const SizedBox(height: 18),

                Text(
                  widget.expenseToEdit != null
                      ? l10n.editExpense
                      : l10n.addExpense,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 18),

                // Unified Trip Currency Amount Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        autofocus: true,
                        style: AppTypography.mono(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                          tabularFigures: true,
                        ),
                        decoration: InputDecoration(
                          labelText: l10n.amount,
                          prefixText:
                              '${CurrencyFormatter.getSymbol(_selectedCurrency)} ',
                          prefixStyle: AppTypography.mono(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                            tabularFigures: true,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return l10n.amount;
                          }
                          final parsed = double.tryParse(value.trim());
                          if (parsed == null || parsed <= 0) return l10n.amount;
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Tooltip(
                      message: '${l10n.changeCurrency} ($_selectedCurrency)',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: _showCurrencyPicker,
                        child: Container(
                          height: 56,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer
                                .withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.3,
                              ),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                CurrencyFormatter.getSymbol(_selectedCurrency),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _selectedCurrency,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.arrow_drop_down_rounded,
                                size: 18,
                                color: theme.colorScheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_selectedCurrency.toUpperCase() !=
                    widget.defaultCurrency.toUpperCase()) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withValues(
                        alpha: 0.3,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.currency_exchange_rounded,
                          size: 14,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '≈ ${CurrencyFormatter.format(
                              CurrencyService.convert(amount: double.tryParse(_amountController.text.trim()) ?? 0.0, fromCurrency: _selectedCurrency, toCurrency: widget.defaultCurrency),
                              currency: widget.defaultCurrency,
                            )} (${widget.defaultCurrency})',
                            style: AppTypography.mono(
                              fontSize: 11,
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                              tabularFigures: true,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                // Title
                TextFormField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l10n.expenseTitle,
                    hintText: l10n.expenseTitleHint,
                    prefixIcon: const Icon(
                      Icons.receipt_long_outlined,
                      size: 20,
                    ),
                  ),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? l10n.pleaseEnterExpenseTitle
                      : null,
                ),
                const SizedBox(height: 14),

                // Category Selector
                Text(
                  l10n.category,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: categories.map((cat) {
                      final isSelected = _selectedCategory == cat['key'];
                      final color = cat['color'] as Color;

                      return Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: FilterChip(
                          selected: isSelected,
                          showCheckmark: false,
                          avatar: Icon(
                            cat['icon'] as IconData,
                            size: 16,
                            color: isSelected ? Colors.white : color,
                          ),
                          label: Text(cat['label'] as String),
                          selectedColor: color,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : theme.colorScheme.onSurface,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: isSelected
                                  ? color
                                  : theme.colorScheme.outlineVariant.withValues(
                                      alpha: 0.6,
                                    ),
                              width: isSelected ? 1.5 : 1.0,
                            ),
                          ),
                          onSelected: (selected) {
                            if (selected) {
                              setState(
                                () => _selectedCategory = cat['key'] as String,
                              );
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),

                // Custom Category Input Field (when "Diğer" is selected)
                if (_selectedCategory == 'Other') ...[
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _customCategoryController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: l10n.customCategoryName,
                      hintText: l10n.customCategoryHint,
                      prefixIcon: const Icon(Icons.edit_note_rounded, size: 20),
                    ),
                    validator: (value) {
                      if (_selectedCategory == 'Other' &&
                          (value == null || value.trim().isEmpty)) {
                        return l10n.pleaseEnterCustomCategory;
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: 14),

                // Payment Method Chips (including Online Ödeme)
                Text(
                  l10n.paymentMethod,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _paymentMethods.map((pm) {
                      final isSelected = _selectedPaymentMethod == pm['key'];
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          showCheckmark: false,
                          avatar: Icon(
                            pm['icon'] as IconData,
                            size: 16,
                            color: isSelected
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.primary,
                          ),
                          label: Text(
                            _getPaymentLabel(pm['key'] as String, l10n),
                          ),
                          selected: isSelected,
                          selectedColor: theme.colorScheme.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: isSelected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outlineVariant.withValues(
                                      alpha: 0.6,
                                    ),
                              width: isSelected ? 1.5 : 1.0,
                            ),
                          ),
                          labelStyle: TextStyle(
                            color: isSelected
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                          onSelected: (val) {
                            if (val) {
                              setState(
                                () => _selectedPaymentMethod =
                                    pm['key'] as String,
                              );
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 14),

                if (payerPicker != null) ...[
                  payerPicker,
                  const SizedBox(height: 14),
                ],
                if (splitSection != null) ...[
                  splitSection,
                  const SizedBox(height: 14),
                ],

                // Date Picker Button
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.event_outlined, size: 18),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${l10n.date}: ${AppDateFormatter.formatYMMMd(_selectedDate, locale: Localizations.localeOf(context).languageCode)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.edit_calendar_outlined,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Notes Input Field
                TextFormField(
                  controller: _notesController,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l10n.expenseNotesLabel,
                    hintText: l10n.expenseNotesHint,
                    prefixIcon: const Icon(
                      Icons.description_outlined,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Save Button
                AppButton.primary(
                  label: l10n.save,
                  size: AppButtonSize.large,
                  isExpanded: true,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
