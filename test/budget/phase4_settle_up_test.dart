// Phase 4: "who owes whom" — cent-exact balances, fewest-transfers rebalancing, settlements,
// legacy payer matching, and the CSV report staying a pure spending report.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/core/services/expense_csv_report.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/settle_up.dart';
import 'package:packbuddy/features/budget/domain/settlement.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

final _t0 = DateTime(2026, 11, 20);
var _seq = 0;

/// Foreign-currency rows carry a frozen rate to TRY, so nothing depends on live rates.
Expense _exp(
  double amount, {
  String? payer,
  String creator = 'a',
  String currency = 'TRY',
  double? rate,
  List<String>? among,
  Map<String, double>? shares,
  String? paidByName,
  String? createdByName,
  bool deleted = false,
}) => Expense(
  id: 'e${_seq++}',
  userId: creator,
  tripId: 't1',
  title: 'x',
  amount: amount,
  currency: currency,
  category: 'Food',
  date: _t0,
  createdAt: _t0,
  updatedAt: _t0,
  isDeleted: deleted,
  paidByUid: payer,
  paidByName: paidByName,
  createdByName: createdByName,
  splitAmong: among,
  splitAmounts: shares,
  exchangeRateToTrip: rate,
  tripCurrencySnapshot: rate == null ? null : 'TRY',
);

Settlement _paid(
  String from,
  String to,
  double amount, {
  bool deleted = false,
  String currency = 'TRY',
}) => Settlement(
  id: 's${_seq++}',
  userId: from,
  tripId: 't1',
  fromUid: from,
  toUid: to,
  amount: amount,
  currency: currency,
  createdAt: _t0,
  updatedAt: _t0,
  isDeleted: deleted,
);

Map<String, int> _balances(
  List<String> members,
  List<Expense> expenses, {
  List<Settlement> settlements = const [],
  Map<String, String> idByName = const {},
}) => SettleUp.balances(
  members: members,
  expenses: expenses,
  settlements: settlements,
  currency: 'TRY',
  idByName: idByName,
);

List<DebtTransfer> _transfers(
  List<String> members,
  List<Expense> expenses, {
  List<Settlement> settlements = const [],
}) => SettleUp.simplify(_balances(members, expenses, settlements: settlements));

int _sum(Map<String, int> b) => b.values.fold(0, (a, c) => a + c);

void main() {
  const ab = ['a', 'b'];
  const abc = ['a', 'b', 'c'];

  group('two people', () {
    test('A pays 100 for both → B owes A 50', () {
      expect(_transfers(ab, [_exp(100, payer: 'a')]), [
        const DebtTransfer('b', 'a', 5000),
      ]);
    });

    test('both pay → only the difference moves', () {
      expect(_transfers(ab, [_exp(100, payer: 'a'), _exp(40, payer: 'b')]), [
        const DebtTransfer('b', 'a', 3000),
      ]);
    });

    test(
      'marking the transfer paid settles everything; undo brings it back',
      () {
        final expenses = [_exp(100, payer: 'a')];
        expect(
          _transfers(ab, expenses, settlements: [_paid('b', 'a', 50)]),
          isEmpty,
        );
        expect(
          _transfers(
            ab,
            expenses,
            settlements: [_paid('b', 'a', 50, deleted: true)],
          ),
          [const DebtTransfer('b', 'a', 5000)],
        );
        // A partial payment leaves the rest.
        expect(_transfers(ab, expenses, settlements: [_paid('b', 'a', 20)]), [
          const DebtTransfer('b', 'a', 3000),
        ]);
      },
    );
  });

  group('three or more people', () {
    test(
      'rebalancing needs at most n−1 transfers and settles every balance',
      () {
        final expenses = [
          _exp(90, payer: 'a'), // everyone owes a 30
          _exp(60, payer: 'b', among: ['b', 'c']), // c owes b 30
          _exp(30, payer: 'c', among: ['a']), // a owes c 30
        ];
        final balances = _balances(abc, expenses);
        expect(balances, {'a': 3000, 'b': 0, 'c': -3000});
        expect(_transfers(abc, expenses), [const DebtTransfer('c', 'a', 3000)]);
      },
    );

    test('a chain A→B→C collapses into one transfer', () {
      // b owes a 10, c owes b 10 → c pays a directly.
      final expenses = [
        _exp(10, payer: 'a', among: ['b']),
        _exp(10, payer: 'b', among: ['c']),
      ];
      expect(_transfers(abc, expenses), [const DebtTransfer('c', 'a', 1000)]);
    });

    test(
      'random trips: balances sum to zero and the transfers clear them exactly',
      () {
        final rnd = Random(42);
        const members = ['m1', 'm2', 'm3', 'm4', 'm5', 'm6'];
        for (var round = 0; round < 200; round++) {
          final expenses = List.generate(rnd.nextInt(12) + 1, (_) {
            final among = members.where((_) => rnd.nextBool()).toList();
            return _exp(
              (rnd.nextInt(100000) + 1) / 100,
              payer: members[rnd.nextInt(members.length)],
              among: among.isEmpty ? null : among,
            );
          });
          final balances = _balances(members, expenses);
          expect(_sum(balances), 0, reason: 'round $round');
          final transfers = SettleUp.simplify(balances);
          expect(transfers.length, lessThanOrEqualTo(members.length - 1));
          final left = Map.of(balances);
          for (final t in transfers) {
            expect(t.cents, greaterThan(0));
            left[t.fromId] = left[t.fromId]! + t.cents;
            left[t.toId] = left[t.toId]! - t.cents;
          }
          expect(
            left.values.every((v) => v == 0),
            isTrue,
            reason: 'round $round',
          );
        }
      },
    );
  });

  group('currencies, partial and custom splits', () {
    test('foreign expenses use the rate frozen at entry, in trip currency', () {
      // 10 EUR at 40 TRY/EUR = 400 TRY, split between a and b.
      expect(
        _transfers(ab, [_exp(10, payer: 'a', currency: 'EUR', rate: 40)]),
        [const DebtTransfer('b', 'a', 20000)],
      );
    });

    test('mixed currencies add up in one currency', () {
      final expenses = [
        _exp(10, payer: 'a', currency: 'EUR', rate: 40), // 400 TRY
        _exp(300, payer: 'b'), // 300 TRY
      ];
      // a paid 400, b paid 300, each owes 350 → b pays a 50.
      expect(_transfers(ab, expenses), [const DebtTransfer('b', 'a', 5000)]);
    });

    test('partial split: only the selected people share the cost', () {
      expect(
        _balances(abc, [
          _exp(60, payer: 'a', among: ['a', 'b']),
        ]),
        {'a': 3000, 'b': -3000, 'c': 0},
      );
    });

    test(
      'custom amounts are used as shares and converted with the expense',
      () {
        final custom = _exp(100, payer: 'a', shares: {'a': 70, 'b': 30});
        expect(_balances(ab, [custom]), {'a': 3000, 'b': -3000});
        final eur = _exp(
          10,
          payer: 'a',
          currency: 'EUR',
          rate: 40,
          shares: {'b': 7.5, 'c': 2.5},
        );
        expect(_balances(abc, [eur]), {'a': 40000, 'b': -30000, 'c': -10000});
      },
    );
  });

  group('cent rounding', () {
    test('100.00 / 3: shares 33.34 + 33.33 + 33.33, nothing lost', () {
      final shares = SettleUp.sharesOf(
        _exp(100, payer: 'a'),
        members: abc,
        currency: 'TRY',
      );
      expect(shares, {'a': 3334, 'b': 3333, 'c': 3333});
      expect(_sum(_balances(abc, [_exp(100, payer: 'a')])), 0);
    });

    test('leftover cents go to the largest remainders, ties by id (same on every device)', () {
      expect(SettleUp.allocate(100, {'z': 1, 'y': 1, 'x': 1}), {
        'x': 34,
        'y': 33,
        'z': 33,
      });
      expect(SettleUp.allocate(1000, {'a': 2, 'b': 1}), {'a': 667, 'b': 333});
      expect(SettleUp.allocate(-100, {'a': 1, 'b': 1, 'c': 1}), {
        'a': -34,
        'b': -33,
        'c': -33,
      });
      expect(SettleUp.allocate(500, {}), isEmpty);
      expect(SettleUp.allocate(500, {'a': 0}), isEmpty);
    });

    test(
      '0.01 split three ways: the single cent is owed by exactly one member',
      () {
        expect(_balances(abc, [_exp(0.01, payer: 'b')]), {
          'a': -1,
          'b': 1,
          'c': 0,
        });
      },
    );
  });

  group('legacy rows (no paidByUid)', () {
    final names = {'ahmet': 'b', 'ayşe': 'a'};
    const members = ['a', 'b'];

    test('payer name equal to the creator → the creator paid', () {
      final e = _exp(
        50,
        creator: 'a',
        createdByName: 'Ayşe',
        paidByName: 'ayşe ',
      );
      expect(SettleUp.payerOf(e, members: members, idByName: names), 'a');
    });

    test('another member named as payer → that member', () {
      final e = _exp(
        50,
        creator: 'a',
        createdByName: 'Ayşe',
        paidByName: 'Ahmet',
      );
      expect(SettleUp.payerOf(e, members: members, idByName: names), 'b');
    });

    test('unknown payer name → the creator', () {
      final e = _exp(
        50,
        creator: 'a',
        createdByName: 'Ayşe',
        paidByName: 'Mehmet',
      );
      expect(SettleUp.payerOf(e, members: members, idByName: names), 'a');
    });

    test(
      'creator uid that is not a member id (e-mail invite) → matched by name',
      () {
        final e = _exp(50, creator: 'uid-of-b', createdByName: 'Ahmet');
        expect(SettleUp.payerOf(e, members: members, idByName: names), 'b');
      },
    );

    test('guest row without a creator → the owner (first member)', () {
      expect(SettleUp.payerOf(_exp(50, creator: ''), members: members), 'a');
    });

    test('legacy rows without split are shared by every member, and paidByUid wins', () {
      final legacy = _exp(
        80,
        creator: 'a',
        createdByName: 'Ayşe',
        paidByName: 'Ahmet',
      );
      expect(_balances(members, [legacy], idByName: names), {
        'a': -4000,
        'b': 4000,
      });
      expect(
        SettleUp.payerOf(
          _exp(1, payer: 'a', paidByName: 'Ahmet'),
          members: members,
          idByName: names,
        ),
        'a',
      );
    });

    test('deleted expenses and deleted settlements are ignored', () {
      expect(_transfers(ab, [_exp(100, payer: 'a', deleted: true)]), isEmpty);
    });
  });

  group('roles mirror firestore.rules', () {
    final trip = Trip(
      id: 't1',
      userId: 'owner',
      title: 'x',
      destination: 'x',
      startDate: _t0,
      endDate: _t0,
      createdAt: _t0,
      updatedAt: _t0,
      collaborators: const ['ed', 'View@Example.com', 'legacy'],
      memberRoles: const {'ed': 'editor', 'View@Example.com': 'viewer'},
    );

    test('owner / editor / viewer / default', () {
      expect(trip.roleOf('owner'), TripRole.owner);
      expect(trip.roleOf('ed'), TripRole.editor);
      expect(
        trip.roleOf('someone', email: 'View@Example.com'),
        TripRole.viewer,
      );
      expect(
        trip.roleOf('legacy'),
        TripRole.editor,
      ); // no entry → editor (pre-roles trips)
      expect(trip.canEditBy('someone', email: 'View@Example.com'), isFalse);
      expect(trip.roleOfEntry('View@Example.com'), TripRole.viewer);
    });

    test(
      'member ids: owner first; an e-mail invite keeps its e-mail as member id',
      () {
        expect(trip.memberIds, ['owner', 'ed', 'View@Example.com', 'legacy']);
        expect(
          trip.memberIdFor('uid-x', email: 'view@example.com'),
          'View@Example.com',
        );
        expect(trip.memberIdFor('owner'), 'owner');
        expect(trip.memberIdFor('stranger'), 'stranger');
      },
    );
  });

  test('CSV report: paidByUid / split rows keep their totals; settlements never inflate them', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    final trip = Trip(
      id: 't1',
      userId: 'a',
      title: 'Roma',
      destination: 'Roma',
      startDate: _t0,
      endDate: _t0,
      defaultCurrency: 'TRY',
      createdAt: _t0,
      updatedAt: _t0,
      collaborators: const ['b'],
    );
    final expenses = [
      _exp(100, payer: 'a', paidByName: 'Ayşe', shares: {'a': 70, 'b': 30}),
      _exp(
        10,
        payer: 'b',
        paidByName: 'Ahmet',
        currency: 'EUR',
        rate: 40,
        among: ['a'],
      ),
    ];
    // The report is built from the expense list only; settlements are a separate record type.
    final csv = ExpenseCsvReport.build(
      trip: trip,
      expenses: expenses,
      l10n: l10n,
      categoryLabel: (c) => c,
    );
    final totalLine = csv
        .split('\r\n')
        .firstWhere((l) => l.contains(';${l10n.total};'));
    expect(totalLine.endsWith('500.00'), isTrue, reason: totalLine);
    expect(csv, contains(';Ayşe;'));
    expect(csv, contains(';Ahmet;'));
    // Settling up does not change what was spent.
    // a owes b 370; after a pays 360 only 10 is left.
    expect(_transfers(['a', 'b'], expenses), [
      const DebtTransfer('a', 'b', 37000),
    ]);
    expect(
      _transfers(['a', 'b'], expenses, settlements: [_paid('a', 'b', 360)]),
      [const DebtTransfer('a', 'b', 1000)],
    );
  });
}
