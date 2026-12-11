import 'dart:convert';

import '../../../core/services/currency_service.dart';

/// Domain entity representing a travel Expense with soft-delete and two-way sync support
class Expense {
  final String id;
  final String userId;
  final String tripId;
  final String title;

  /// Amount in integer minor units of [currency] (cents/kuruş; yen for JPY). Source of truth
  /// for every total, so sums never drift by a rounding cent.
  final int amountMinor;
  final String currency;
  final String category;
  final DateTime date;
  final String? paymentMethod;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final String? createdByName;

  /// Member who paid (v16). NULL on legacy rows → falls back to [createdByName].
  final String? paidByName;

  /// Rate frozen at entry time: 1 [currency] = [exchangeRateToTrip] [tripCurrencySnapshot] (v16).
  /// NULL on legacy rows → conversions keep using the live rate.
  final double? exchangeRateToTrip;
  final String? tripCurrencySnapshot;

  /// Member id of the payer (v17): owner uid or collaborator entry (uid / e-mail).
  /// NULL on legacy rows → the debt summary matches [paidByName] / the creator instead.
  final String? paidByUid;

  /// Member ids sharing this expense (v17). NULL/empty → every trip member, equally.
  final List<String>? splitAmong;

  /// Custom share per member id, in [currency] (v17). NULL → equal split of [splitAmong].
  final Map<String, double>? splitAmounts;

  /// Give either [amountMinor] or the major-unit [amount] (rounded to the currency's minor unit).
  Expense({
    required this.id,
    this.userId = '',
    required this.tripId,
    required this.title,
    double? amount,
    int? amountMinor,
    required this.currency,
    required this.category,
    required this.date,
    this.paymentMethod,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.createdByName,
    this.paidByName,
    this.exchangeRateToTrip,
    this.tripCurrencySnapshot,
    this.paidByUid,
    this.splitAmong,
    this.splitAmounts,
  }) : amountMinor =
           amountMinor ?? CurrencyService.toMinor(amount ?? 0, currency);

  /// Major-unit value (e.g. 12.34 USD) derived from [amountMinor].
  double get amount => CurrencyService.fromMinor(amountMinor, currency);

  /// [amountIn] as integer minor units of [target]; exact when [target] is [currency].
  int minorIn(String target) =>
      currency.toUpperCase().trim() == target.toUpperCase().trim()
      ? amountMinor
      : CurrencyService.toMinor(amountIn(target), target);

  /// Total of [expenses] in [target], summed in integer minor units (no float drift).
  static double totalIn(Iterable<Expense> expenses, String target) =>
      CurrencyService.fromMinor(
        expenses.fold<int>(0, (sum, e) => sum + e.minorIn(target)),
        target,
      );

  /// Reads a stored amount: integer [minor] wins unless a legacy client (which only knows the
  /// double [amount]) changed the amount afterwards, so no edit and no precision is lost.
  static int minorFrom(dynamic minor, dynamic amount, String currency) {
    final fromAmount = amount is num && amount.isFinite
        ? CurrencyService.toMinor(amount, currency)
        : null;
    if (minor is num && minor.isFinite) {
      final stored = minor.round();
      if (fromAmount == null || fromAmount == stored) return stored;
    }
    return fromAmount ?? 0;
  }

  /// Payer shown in the UI: explicit payer, else the creator, else empty.
  String get effectivePayer {
    final payer = paidByName?.trim() ?? '';
    if (payer.isNotEmpty) return payer;
    return createdByName?.trim() ?? '';
  }

  /// True when this expense carries a usable rate frozen at entry time.
  bool get hasLockedRate =>
      _validRate(exchangeRateToTrip) != null &&
      (tripCurrencySnapshot?.trim().isNotEmpty ?? false);

  /// Amount expressed in [target]. Uses the rate frozen at entry; only the leg from the trip
  /// currency snapshot to a different [target] (and legacy NULL-rate rows) use live rates.
  double amountIn(String target) {
    if (currency.toUpperCase().trim() == target.toUpperCase().trim()) {
      return amount;
    }
    if (hasLockedRate) {
      return CurrencyService.convert(
        amount: amount * exchangeRateToTrip!,
        fromCurrency: tripCurrencySnapshot!,
        toCurrency: target,
      );
    }
    return CurrencyService.convert(
      amount: amount,
      fromCurrency: currency,
      toCurrency: target,
    );
  }

  /// Current rate for 1 [currency] in [tripCurrency], or null when it is not trustworthy
  /// (unknown currency, non-positive or non-finite), so the expense stays on live rates.
  static double? rateAtEntry(String currency, String tripCurrency) {
    final from = currency.toUpperCase().trim();
    final to = tripCurrency.toUpperCase().trim();
    if (from.isEmpty || to.isEmpty) return null;
    if (from == to) return 1.0;
    final rates = CurrencyService.ratesAgainstUsd;
    if ((rates[from] ?? 0) <= 0 || (rates[to] ?? 0) <= 0) return null;
    return _validRate(
      CurrencyService.convert(amount: 1.0, fromCurrency: from, toCurrency: to),
    );
  }

  static double? _validRate(dynamic value) =>
      (value is num && value > 0 && value.isFinite) ? value.toDouble() : null;

  static String? _str(dynamic value) => value is String ? value : null;

  static dynamic _decoded(dynamic value) {
    if (value is String && value.isNotEmpty) {
      try {
        return jsonDecode(value);
      } catch (_) {}
    }
    return value;
  }

  static List<String>? _idList(dynamic raw) {
    final value = _decoded(raw);
    if (value is! List) return null;
    final ids = value
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return ids.isEmpty ? null : ids;
  }

  /// Keeps only finite, non-negative shares (a malformed remote value never breaks the budget).
  static Map<String, double>? _amountMap(dynamic raw) {
    final value = _decoded(raw);
    if (value is! Map) return null;
    final shares = <String, double>{
      for (final e in value.entries)
        if (e.value is num &&
            (e.value as num).isFinite &&
            (e.value as num) >= 0)
          e.key.toString(): (e.value as num).toDouble(),
    };
    return shares.isEmpty ? null : shares;
  }

  /// Creates a copy with optionally modified fields.
  /// [clearExchangeRate] drops the frozen rate (e.g. currency changed and no new rate is available).
  /// [clearSplit] drops [splitAmong] and [splitAmounts] (back to "everyone, equally");
  /// [clearSplitAmounts] keeps the members but goes back to an equal split.
  Expense copyWith({
    String? id,
    String? userId,
    String? tripId,
    String? title,
    double? amount,
    int? amountMinor,
    String? currency,
    String? category,
    DateTime? date,
    String? paymentMethod,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isDeleted,
    String? createdByName,
    String? paidByName,
    double? exchangeRateToTrip,
    String? tripCurrencySnapshot,
    bool clearExchangeRate = false,
    String? paidByUid,
    List<String>? splitAmong,
    Map<String, double>? splitAmounts,
    bool clearSplit = false,
    bool clearSplitAmounts = false,
  }) {
    return Expense(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      tripId: tripId ?? this.tripId,
      title: title ?? this.title,
      // A currency change without a new amount keeps the major value, not the minor count.
      amountMinor:
          amountMinor ??
          (amount == null && currency == null ? this.amountMinor : null),
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      category: category ?? this.category,
      date: date ?? this.date,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      createdByName: createdByName ?? this.createdByName,
      paidByName: paidByName ?? this.paidByName,
      exchangeRateToTrip: clearExchangeRate
          ? null
          : (exchangeRateToTrip ?? this.exchangeRateToTrip),
      tripCurrencySnapshot: clearExchangeRate
          ? null
          : (tripCurrencySnapshot ?? this.tripCurrencySnapshot),
      paidByUid: paidByUid ?? this.paidByUid,
      splitAmong: clearSplit ? null : (splitAmong ?? this.splitAmong),
      splitAmounts: (clearSplit || clearSplitAmounts)
          ? null
          : (splitAmounts ?? this.splitAmounts),
    );
  }

  /// Serialization for Cloud Firestore / JSON APIs
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'user_id': userId,
      'tripId': tripId,
      'trip_id': tripId,
      'title': title,
      // `amount` stays for app versions before the integer migration.
      'amount': amount,
      'amountMinor': amountMinor,
      'currency': currency,
      'category': category,
      'date': date.toIso8601String(),
      'paymentMethod': paymentMethod,
      'payment_method': paymentMethod,
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'isDeleted': isDeleted,
      'is_deleted': isDeleted ? 1 : 0,
      'createdByName': createdByName,
      'created_by_name': createdByName,
      'paidByName': paidByName,
      'paid_by_name': paidByName,
      'exchangeRateToTrip': exchangeRateToTrip,
      'exchange_rate_to_trip': exchangeRateToTrip,
      'tripCurrencySnapshot': tripCurrencySnapshot,
      'trip_currency_snapshot': tripCurrencySnapshot,
      'paidByUid': paidByUid,
      'paid_by_uid': paidByUid,
      'splitAmong': splitAmong,
      'splitAmounts': splitAmounts,
    };
  }

  /// Deserialization from Cloud Firestore / JSON APIs
  factory Expense.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) {
      if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
      if (val is String) {
        final parsed = DateTime.tryParse(val);
        if (parsed != null) return parsed;
      }
      return DateTime.now();
    }

    final currency = (json['currency'] as String?) ?? 'USD';
    return Expense(
      id: (json['id'] ?? '') as String,
      userId: (json['user_id'] ?? json['userId'] ?? '') as String,
      tripId: (json['tripId'] ?? json['trip_id'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      amountMinor: minorFrom(
        json['amountMinor'] ?? json['amount_minor'],
        json['amount'],
        currency,
      ),
      currency: currency,
      category: json['category'] as String? ?? 'General',
      date: parseDate(json['date']),
      paymentMethod: json['paymentMethod'] as String?,
      notes: json['notes'] as String?,
      createdAt: json['createdAt'] != null || json['created_at'] != null
          ? parseDate(json['createdAt'] ?? json['created_at'])
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null || json['updated_at'] != null
          ? parseDate(json['updatedAt'] ?? json['updated_at'])
          : DateTime.now(),
      isDeleted:
          json['isDeleted'] as bool? ??
          json['is_deleted'] == true || json['is_deleted'] == 1,
      createdByName:
          (json['createdByName'] ?? json['created_by_name']) as String?,
      paidByName: _str(json['paidByName'] ?? json['paid_by_name']),
      exchangeRateToTrip: _validRate(
        json['exchangeRateToTrip'] ?? json['exchange_rate_to_trip'],
      ),
      tripCurrencySnapshot: _str(
        json['tripCurrencySnapshot'] ?? json['trip_currency_snapshot'],
      ),
      paidByUid: _str(json['paidByUid'] ?? json['paid_by_uid']),
      splitAmong: _idList(json['splitAmong'] ?? json['split_among']),
      splitAmounts: _amountMap(json['splitAmounts'] ?? json['split_amounts']),
    );
  }

  /// Serialization for local SQLite database
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'trip_id': tripId,
      'title': title,
      'amount': amount,
      'amount_minor': amountMinor,
      'currency': currency,
      'category': category,
      'date': date.toIso8601String(),
      'payment_method': paymentMethod,
      'notes': notes,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'is_deleted': isDeleted ? 1 : 0,
      'created_by_name': createdByName,
      'paid_by_name': paidByName,
      'exchange_rate_to_trip': exchangeRateToTrip,
      'trip_currency_snapshot': tripCurrencySnapshot,
      'paid_by_uid': paidByUid,
      'split_among': splitAmong == null ? null : jsonEncode(splitAmong),
      'split_amounts': splitAmounts == null ? null : jsonEncode(splitAmounts),
    };
  }

  /// Deserialization from local SQLite database
  factory Expense.fromMap(Map<String, dynamic> map) {
    DateTime parseDate(dynamic val) {
      if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
      if (val is String) return DateTime.parse(val);
      return DateTime.now();
    }

    final currency = (map['currency'] as String?) ?? 'USD';
    return Expense(
      id: (map['id'] ?? '') as String,
      userId: (map['user_id'] ?? map['userId'] ?? '') as String,
      tripId: (map['trip_id'] ?? map['tripId'] ?? '') as String,
      title: (map['title'] ?? '') as String,
      amountMinor: minorFrom(
        map['amount_minor'] ?? map['amountMinor'],
        map['amount'],
        currency,
      ),
      currency: currency,
      category: (map['category'] as String?) ?? 'General',
      date: parseDate(map['date']),
      paymentMethod: (map['payment_method'] ?? map['paymentMethod']) as String?,
      notes: map['notes'] as String?,
      createdAt: parseDate(map['created_at'] ?? map['createdAt']),
      updatedAt: parseDate(map['updated_at'] ?? map['updatedAt']),
      isDeleted:
          map['is_deleted'] == 1 ||
          map['isDeleted'] == 1 ||
          map['isDeleted'] == true,
      createdByName:
          (map['created_by_name'] ?? map['createdByName']) as String?,
      paidByName: _str(map['paid_by_name'] ?? map['paidByName']),
      exchangeRateToTrip: _validRate(
        map['exchange_rate_to_trip'] ?? map['exchangeRateToTrip'],
      ),
      tripCurrencySnapshot: _str(
        map['trip_currency_snapshot'] ?? map['tripCurrencySnapshot'],
      ),
      paidByUid: _str(map['paid_by_uid'] ?? map['paidByUid']),
      splitAmong: _idList(map['split_among'] ?? map['splitAmong']),
      splitAmounts: _amountMap(map['split_amounts'] ?? map['splitAmounts']),
    );
  }
}
