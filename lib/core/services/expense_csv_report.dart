import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/budget/domain/expense.dart';
import '../../features/budget/domain/trip.dart';
import '../../l10n/app_localizations.dart';

/// Pro expense report as a real `.csv` that Turkish (and any `;`-list-separator) Excel
/// opens straight into columns: UTF-8 BOM, `;` delimiter, the app language's decimal mark,
/// ISO dates and CRLF rows.
class ExpenseCsvReport {
  ExpenseCsvReport._();

  static const String bom = '﻿';
  static const String delimiter = ';';

  /// Report for [trip]: one row per non-deleted expense (oldest first), then category,
  /// payer, total and (when a budget is set) budget/remaining rows. Trip-currency amounts
  /// are rounded to cents per row, so the summary equals Excel's SUM of that column.
  static String build({
    required Trip trip,
    required List<Expense> expenses,
    required AppLocalizations l10n,
    required String Function(String category) categoryLabel,
  }) {
    final tripCurrency = trip.defaultCurrency.toUpperCase().trim();
    final decimalSep =
        NumberFormat.decimalPattern(l10n.localeName).symbols.DECIMAL_SEP == ','
        ? ','
        : '.';
    String money(int cents) =>
        (cents / 100).toStringAsFixed(2).replaceAll('.', decimalSep);
    String rate(double r) => r
        .toStringAsFixed(6)
        .replaceFirst(RegExp(r'\.?0+$'), '')
        .replaceAll('.', decimalSep);

    final rows = <List<String>>[
      [
        l10n.date,
        l10n.csvColumnDescription,
        l10n.category,
        l10n.paidByLabel,
        l10n.amount,
        l10n.csvColumnCurrency,
        l10n.exchangeRate,
        l10n.csvColumnAmountIn(tripCurrency),
      ].map(text).toList(),
    ];

    final live = expenses.where((e) => !e.isDeleted).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    var totalCents = 0;
    final byCategory = <String, int>{};
    final byPayer = <String, int>{};
    for (final e in live) {
      final currency = e.currency.toUpperCase().trim();
      final converted = e.amountIn(tripCurrency);
      final cents = (converted * 100).round();
      final category = categoryLabel(e.category);
      final payer = e.effectivePayer.isEmpty ? '—' : e.effectivePayer;
      totalCents += cents;
      byCategory[category] = (byCategory[category] ?? 0) + cents;
      byPayer[payer] = (byPayer[payer] ?? 0) + cents;
      rows.add([
        DateFormat('yyyy-MM-dd').format(e.date),
        text(e.title),
        text(category),
        text(payer),
        money((e.amount * 100).round()),
        text(currency),
        currency == tripCurrency
            ? '1'
            : (e.amount == 0 ? '' : rate(converted / e.amount)),
        money(cents),
      ]);
    }

    // Summary rows keep their value in the trip-currency column.
    void summary(
      String label,
      int cents, {
      String category = '',
      String payer = '',
    }) => rows.add([
      '',
      text(label),
      text(category),
      text(payer),
      '',
      '',
      '',
      money(cents),
    ]);
    rows.add(const []);
    for (final c in byCategory.entries) {
      summary(l10n.csvCategorySubtotal, c.value, category: c.key);
    }
    for (final p in byPayer.entries) {
      summary(l10n.csvPayerSubtotal, p.value, payer: p.key);
    }
    summary(l10n.total, totalCents);
    final budget = trip.budgetLimit;
    if (budget != null) {
      final budgetCents = (budget * 100).round();
      summary(l10n.budget, budgetCents);
      summary(l10n.remaining, budgetCents - totalCents);
    }

    return '$bom${rows.map((r) => r.join(delimiter)).join('\r\n')}\r\n';
  }

  /// One user-text field: neutralises spreadsheet formulas (CSV injection) with a leading
  /// apostrophe and quotes per RFC 4180 when it holds a separator, quote or line break.
  static String text(String value) {
    var v = value;
    if (v.isNotEmpty && '=+-@\t\r'.contains(v[0])) v = "'$v";
    if (v.contains(RegExp('[;,"\r\n]'))) v = '"${v.replaceAll('"', '""')}"';
    return v;
  }

  /// Writes the report to a temp `.csv` and opens the system share sheet. Throws on failure.
  static Future<void> share({
    required Trip trip,
    required List<Expense> expenses,
    required AppLocalizations l10n,
    required String Function(String category) categoryLabel,
  }) async {
    final csv = build(
      trip: trip,
      expenses: expenses,
      l10n: l10n,
      categoryLabel: categoryLabel,
    );
    final title = trip.title.isNotEmpty ? trip.title : trip.destination;
    var safeTitle = title.replaceAll(
      RegExp(r'[^\p{L}\p{N}]+', unicode: true),
      '_',
    );
    if (safeTitle.length > 40) safeTitle = safeTitle.substring(0, 40);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/PackBuddy_${safeTitle}_expenses.csv');
    await file.writeAsString(
      csv,
      flush: true,
    ); // UTF-8: the BOM char becomes EF BB BF
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: l10n.csvExportSubject(title),
      ),
    );
  }
}
