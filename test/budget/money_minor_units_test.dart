// O12a: money as integer minor units (kuruş/cent; yen for JPY) with lossless legacy reads.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:packbuddy/core/services/currency_service.dart';
import 'package:packbuddy/data/local_db/database_helper.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/settle_up.dart';
import 'package:packbuddy/features/budget/domain/settlement.dart';

final _now = DateTime(2026, 12, 1);

Expense _e(String id, {double? amount, int? minor, String currency = 'USD'}) =>
    Expense(
      id: id,
      userId: 'a',
      tripId: 't',
      title: id,
      amount: amount,
      amountMinor: minor,
      currency: currency,
      category: 'Food',
      date: _now,
      createdAt: _now,
      updatedAt: _now,
    );

void main() {
  test('minor factor follows ISO 4217', () {
    expect(CurrencyService.minorFactor('TRY'), 100);
    expect(CurrencyService.minorFactor('usd'), 100);
    expect(CurrencyService.minorFactor('EUR'), 100);
    expect(CurrencyService.minorFactor('JPY'), 1);
    expect(CurrencyService.minorFactor('KRW'), 1);
    expect(CurrencyService.minorFactor('KWD'), 1000);
    expect(CurrencyService.toMinor(double.nan, 'USD'), 0);
  });

  test('amount is stored as int and read back exactly', () {
    final e = _e('x', amount: 0.1 + 0.2);
    expect(e.amountMinor, 30);
    expect(e.amount, 0.3);
    expect(_e('y', amount: 1500.4, currency: 'JPY').amountMinor, 1500);
    expect(
      e.copyWith(currency: 'JPY').amountMinor,
      0,
    ); // major value kept: 0.3 yen → 0
    expect(e.copyWith(amount: 9.99).amountMinor, 999);
  });

  test('totals sum integers, so three 0.10 make exactly 0.30', () {
    final list = [for (var i = 0; i < 3; i++) _e('$i', amount: 0.1)];
    expect(Expense.totalIn(list, 'USD'), 0.3);
    expect(list.fold<double>(0, (s, e) => s + e.amount), isNot(0.3));
  });

  group('legacy compatibility', () {
    test('a legacy double-only document becomes minor units', () {
      final e = Expense.fromJson({
        'id': 'l',
        'amount': 19.99,
        'currency': 'TRY',
      });
      expect(e.amountMinor, 1999);
    });

    test('writes keep the legacy double next to the integer', () {
      final json = _e('w', amount: 12.5).toJson();
      expect(json['amount'], 12.5);
      expect(json['amountMinor'], 1250);
      expect(_e('w', amount: 12.5).toMap()['amount_minor'], 1250);
    });

    test('an old app editing only `amount` wins over the stale integer', () {
      final e = Expense.fromJson({
        'id': 'o',
        'amount': 40.0,
        'amountMinor': 2500,
        'currency': 'EUR',
      });
      expect(e.amountMinor, 4000);
      expect(
        Expense.fromJson({'id': 'n', 'amount': 25.0, 'amountMinor': 2500})
            .amountMinor,
        2500,
      );
    });

    test('settlements read legacy rows the same way', () {
      final s = Settlement.fromMap({
        'id': 's',
        'amount': 33.33,
        'currency': 'USD',
        'from_uid': 'a',
        'to_uid': 'b',
      });
      expect(s.amountMinor, 3333);
      expect(s.toJson()['amount_minor'], 3333);
    });
  });

  test('JPY settle-up works in whole yen, balances sum to zero', () {
    final balances = SettleUp.balances(
      members: ['a', 'b', 'c'],
      expenses: [_e('j', amount: 1000, currency: 'JPY')],
      currency: 'JPY',
    );
    expect(balances.values.fold<int>(0, (s, v) => s + v), 0);
    expect(
      balances['a'],
      666,
    ); // paid 1000, owes 334 (leftover yen goes to 'a')
    final t = SettleUp.simplify(balances);
    expect(t.map((x) => x.amountIn('JPY')), everyElement(333.0));
  });

  test('DB v18 backfills amount_minor from the legacy REAL column', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfiNoIsolate.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(db.close);
    for (final table in ['expenses', 'settlements']) {
      await db.execute(
        'CREATE TABLE $table (id TEXT PRIMARY KEY, amount REAL NOT NULL, currency TEXT NOT NULL)',
      );
    }
    await db.insert('expenses', {
      'id': '1',
      'amount': 19.99,
      'currency': 'try',
    });
    await db.insert('expenses', {
      'id': '2',
      'amount': 1500.0,
      'currency': 'JPY',
    });
    await db.insert('expenses', {'id': '3', 'amount': -2.5, 'currency': 'USD'});
    await db.insert('settlements', {
      'id': '4',
      'amount': 1.234,
      'currency': 'KWD',
    });

    await DatabaseHelper.instance.upgradeSchemaForTesting(db, 17, 18);
    await DatabaseHelper.instance.upgradeSchemaForTesting(
      db,
      17,
      18,
    ); // idempotent

    final rows = await db.query('expenses', orderBy: 'id');
    expect(rows.map((r) => r['amount_minor']), [1999, 1500, -250]);
    final s = await db.query('settlements');
    expect(s.single['amount_minor'], 1234);
  });
}
