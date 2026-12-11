import '../../../core/services/currency_service.dart';
import 'expense.dart';
import 'settlement.dart';

/// One "who pays whom" transfer, in integer minor units ("cents") of the settle-up currency
/// (yen for JPY, so a JPY trip never rounds to fractions of a yen).
class DebtTransfer {
  final String fromId;
  final String toId;
  final int cents;

  const DebtTransfer(this.fromId, this.toId, this.cents);

  double amountIn(String currency) =>
      CurrencyService.fromMinor(cents, currency);

  @override
  bool operator ==(Object other) =>
      other is DebtTransfer &&
      other.fromId == fromId &&
      other.toId == toId &&
      other.cents == cents;

  @override
  int get hashCode => Object.hash(fromId, toId, cents);

  @override
  String toString() => '$fromId → $toId: $cents';
}

/// Splitwise-style "who owes whom" for a shared trip. Everything is computed in integer minor
/// units of one currency (the trip currency), so balances always sum to exactly zero and rounding
/// leftovers go to deterministic members instead of disappearing.
class SettleUp {
  SettleUp._();

  /// Payer member id of [e]: [Expense.paidByUid]; on legacy rows the named payer when the name
  /// matches a member, else the creator (their uid when it is a member id, else the member their
  /// name matches, else the bare uid). [idByName] maps lowercase known names to member ids.
  static String payerOf(
    Expense e, {
    required List<String> members,
    Map<String, String> idByName = const {},
  }) {
    final explicit = e.paidByUid?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    String? byName(String? name) {
      final key = name?.trim().toLowerCase() ?? '';
      return key.isEmpty ? null : idByName[key];
    }

    final payerName = e.paidByName?.trim() ?? '';
    final creatorName = e.createdByName?.trim() ?? '';
    if (payerName.isNotEmpty &&
        payerName.toLowerCase() != creatorName.toLowerCase()) {
      final matched = byName(payerName);
      if (matched != null) return matched;
    }
    if (e.userId.isEmpty) return members.isNotEmpty ? members.first : '';
    if (members.contains(e.userId)) return e.userId;
    return byName(creatorName) ?? e.userId;
  }

  /// Cents each participant owes for [e] (in [currency]), summing exactly to the expense total.
  static Map<String, int> sharesOf(
    Expense e, {
    required List<String> members,
    required String currency,
  }) {
    final total = e.minorIn(currency);
    final custom = e.splitAmounts;
    if (custom != null && custom.values.any((v) => v > 0)) {
      return allocate(total, {
        for (final s in custom.entries)
          if (s.value > 0) s.key: s.value,
      });
    }
    final among = e.splitAmong ?? const <String>[];
    final participants = among.isNotEmpty ? among : members;
    return allocate(total, {for (final id in participants) id: 1.0});
  }

  /// Splits [totalCents] by [weights] (largest remainder). Leftover cents go to the largest
  /// remainders, ties by member id, so every device computes the same result.
  static Map<String, int> allocate(
    int totalCents,
    Map<String, double> weights,
  ) {
    final ids = weights.keys.where((id) => (weights[id] ?? 0) > 0).toList()
      ..sort();
    final weightSum = ids.fold<double>(0, (sum, id) => sum + weights[id]!);
    if (ids.isEmpty || weightSum <= 0) return {};
    final sign = totalCents < 0 ? -1 : 1;
    final total = totalCents.abs();
    final shares = <String, int>{};
    final remainders = <String, double>{};
    var assigned = 0;
    for (final id in ids) {
      final exact = total * weights[id]! / weightSum;
      final whole = exact.floor();
      shares[id] = whole;
      remainders[id] = exact - whole;
      assigned += whole;
    }
    final order = [...ids]
      ..sort((a, b) {
        final byRemainder = remainders[b]!.compareTo(remainders[a]!);
        return byRemainder != 0 ? byRemainder : a.compareTo(b);
      });
    for (var i = 0; i < total - assigned; i++) {
      final id = order[i % order.length];
      shares[id] = shares[id]! + 1;
    }
    return {for (final id in ids) id: shares[id]! * sign};
  }

  /// Net balance per member in [currency] cents: positive = is owed money, negative = owes.
  /// Settlements move money from [Settlement.fromUid] to [Settlement.toUid].
  static Map<String, int> balances({
    required List<String> members,
    required List<Expense> expenses,
    List<Settlement> settlements = const [],
    required String currency,
    Map<String, String> idByName = const {},
  }) {
    final balance = <String, int>{for (final m in members) m: 0};
    void add(String id, int cents) => balance[id] = (balance[id] ?? 0) + cents;

    for (final e in expenses.where((e) => !e.isDeleted)) {
      final shares = sharesOf(e, members: members, currency: currency);
      if (shares.isEmpty) continue;
      // The payer is credited with exactly what the shares add up to (= the rounded total).
      add(
        payerOf(e, members: members, idByName: idByName),
        shares.values.fold(0, (a, b) => a + b),
      );
      shares.forEach((id, cents) => add(id, -cents));
    }
    for (final s in settlements.where((s) => !s.isDeleted)) {
      final cents = s.minorIn(currency);
      add(s.fromUid, cents);
      add(s.toUid, -cents);
    }
    return balance;
  }

  /// Fewest-transfers rebalancing (greedy: largest debtor pays largest creditor), at most
  /// n−1 transfers. Ties break by member id for a stable order on every device.
  static List<DebtTransfer> simplify(Map<String, int> balances) {
    final credit = {
      for (final e in balances.entries)
        if (e.value > 0) e.key: e.value,
    };
    final debt = {
      for (final e in balances.entries)
        if (e.value < 0) e.key: -e.value,
    };
    String largest(Map<String, int> m) =>
        (m.entries.toList()..sort(
              (a, b) => b.value != a.value
                  ? b.value.compareTo(a.value)
                  : a.key.compareTo(b.key),
            ))
            .first
            .key;

    final transfers = <DebtTransfer>[];
    while (credit.isNotEmpty && debt.isNotEmpty) {
      final to = largest(credit);
      final from = largest(debt);
      final cents = credit[to]! < debt[from]! ? credit[to]! : debt[from]!;
      transfers.add(DebtTransfer(from, to, cents));
      credit[to] = credit[to]! - cents;
      debt[from] = debt[from]! - cents;
      if (credit[to] == 0) credit.remove(to);
      if (debt[from] == 0) debt.remove(from);
    }
    return transfers;
  }
}
