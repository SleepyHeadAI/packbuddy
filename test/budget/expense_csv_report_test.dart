import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/services/expense_csv_report.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

final _t0 = DateTime(2026, 7, 1);

Trip _trip({double? budget}) => Trip(
  id: 't1',
  title: 'Roma',
  destination: 'Italy',
  startDate: _t0,
  endDate: _t0.add(const Duration(days: 5)),
  defaultCurrency: 'TRY',
  budgetLimit: budget,
  createdAt: _t0,
  updatedAt: _t0,
);

/// Foreign-currency rows carry a frozen rate, so conversions never touch live rates.
Expense _exp(
  String title,
  double amount, {
  String currency = 'TRY',
  double? rate,
  String category = 'food',
  String? payer,
  DateTime? date,
  bool deleted = false,
}) => Expense(
  id: title,
  tripId: 't1',
  title: title,
  amount: amount,
  currency: currency,
  category: category,
  date: date ?? _t0,
  createdAt: _t0,
  updatedAt: _t0,
  isDeleted: deleted,
  paidByName: payer,
  exchangeRateToTrip: rate,
  tripCurrencySnapshot: rate == null ? null : 'TRY',
);

String _build(List<Expense> expenses, {String lang = 'tr', double? budget}) =>
    ExpenseCsvReport.build(
      trip: _trip(budget: budget),
      expenses: expenses,
      l10n: lookupAppLocalizations(Locale(lang)),
      categoryLabel: (c) => c.toUpperCase(),
    );

List<String> _lines(String csv) => csv.substring(1).split('\r\n');

void main() {
  final tr = lookupAppLocalizations(const Locale('tr'));

  test('UTF-8 BOM, ; delimiter, localized header, CRLF rows', () {
    final csv = _build([_exp('Pizza', 100)]);
    expect(csv.startsWith('﻿'), isTrue);
    expect(csv.endsWith('\r\n'), isTrue);
    expect(
      _lines(csv).first,
      [
        tr.date,
        tr.csvColumnDescription,
        tr.category,
        tr.paidByLabel,
        tr.amount,
        tr.csvColumnCurrency,
        tr.exchangeRate,
        tr.csvColumnAmountIn('TRY'),
      ].join(';'),
    );
  });

  test('rows: ISO date, frozen rate, trip-currency amount, comma decimals for tr; deleted skipped', () {
    final csv = _build([
      _exp(
        'Museum',
        12.5,
        currency: 'EUR',
        rate: 36.25,
        category: 'other',
        payer: 'Ayşe',
        date: _t0.add(const Duration(days: 2)),
      ),
      _exp('Pizza', 100, payer: 'Ali'),
      _exp('Ghost', 999, deleted: true),
    ]);
    final lines = _lines(csv);
    expect(lines[1], '2026-07-01;Pizza;FOOD;Ali;100,00;TRY;1;100,00');
    expect(lines[2], '2026-07-03;Museum;OTHER;Ayşe;12,50;EUR;36,25;453,13');
    expect(csv.contains('Ghost'), isFalse);
  });

  test('summary: category + payer subtotals, total, budget and remaining in the trip-currency column', () {
    final lines = _lines(
      _build([
        _exp('A', 10, payer: 'Ali'),
        _exp(
          'B',
          20,
          payer: 'Ali',
          category: 'transport',
          date: _t0.add(const Duration(days: 1)),
        ),
        _exp(
          'C',
          5,
          currency: 'USD',
          rate: 32.5,
          payer: 'Ayşe',
          date: _t0.add(const Duration(days: 2)),
        ),
      ], budget: 500),
    );
    expect(lines[4], '', reason: 'blank line before the summary');
    expect(lines.sublist(5), [
      ';${tr.csvCategorySubtotal};FOOD;;;;;172,50',
      ';${tr.csvCategorySubtotal};TRANSPORT;;;;;20,00',
      ';${tr.csvPayerSubtotal};;Ali;;;;30,00',
      ';${tr.csvPayerSubtotal};;Ayşe;;;;162,50',
      ';${tr.total};;;;;;192,50',
      ';${tr.budget};;;;;;500,00',
      ';${tr.remaining};;;;;;307,50',
      '',
    ]);
  });

  test('total equals the sum of the rounded row amounts', () {
    final lines = _lines(
      _build([
        for (var i = 0; i < 3; i++)
          _exp('x$i', 1, currency: 'USD', rate: 0.3333),
      ]),
    );
    for (final row in lines.sublist(1, 4)) {
      expect(row.endsWith(';0,33'), isTrue, reason: row);
    }
    expect(
      lines.firstWhere((l) => l.startsWith(';${tr.total};')).endsWith(';0,99'),
      isTrue,
    );
  });

  test('en uses a dot decimal mark', () {
    final lines = _lines(
      _build([_exp('Taxi', 7.5, currency: 'USD', rate: 32.125)], lang: 'en'),
    );
    expect(lines[1], '2026-07-01;Taxi;FOOD;—;7.50;USD;32.125;240.94');
  });

  test('quotes fields holding ; , " or line breaks (RFC 4180)', () {
    expect(
      ExpenseCsvReport.text('Dinner; "VIP", late\nnight'),
      '"Dinner; ""VIP"", late\nnight"',
    );
    expect(ExpenseCsvReport.text('Plain text'), 'Plain text');
    final csv = _build([_exp('a;b', 1)]);
    expect(csv.contains(';"a;b";'), isTrue);
  });

  test('neutralises formula injection in user text', () {
    for (final evil in [
      '=HYPERLINK("http://x")',
      '+1+1',
      '-2+3',
      '@SUM(A1)',
      '\tcmd',
      '\r=1',
    ]) {
      final out = ExpenseCsvReport.text(evil);
      expect(out.replaceFirst('"', '').startsWith("'"), isTrue, reason: evil);
    }
    final lines = _lines(_build([_exp('=1+1', 3, payer: '@admin')]));
    expect(lines[1], "2026-07-01;'=1+1;FOOD;'@admin;3,00;TRY;1;3,00");
  });

  test('negative remaining stays numeric (no formula guard on numbers)', () {
    final lines = _lines(_build([_exp('Hotel', 150)], budget: 100));
    expect(lines, contains(';${tr.remaining};;;;;;-50,00'));
  });

  test('empty expense list: header, blank line and a zero total only', () {
    expect(_lines(_build(const [])), [
      _lines(_build(const [])).first,
      '',
      ';${tr.total};;;;;;0,00',
      '',
    ]);
    expect(_lines(_build(const [], budget: 250)).sublist(2), [
      ';${tr.total};;;;;;0,00',
      ';${tr.budget};;;;;;250,00',
      ';${tr.remaining};;;;;;250,00',
      '',
    ]);
  });
}
