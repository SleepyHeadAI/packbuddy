// O11: Trip Recap share card. Route / days / countries, spending only when turned on (off by
// default), watermark on the free plan, extra themes Pro-only, no overflow in 20 languages.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:packbuddy/core/constants/app_constants.dart';
import 'package:packbuddy/core/services/widget_card_renderer.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/domain/trip_recap.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/trip_recap_sheet.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

final _t0 = DateTime(2026, 7, 1);
final _trip = Trip(
  id: 'trip-1',
  title: 'Italy & France summer',
  destination: 'Rome, Italy ➔ Florence, Italy ➔ Paris, France',
  startDate: _t0,
  endDate: _t0.add(const Duration(days: 9)),
  defaultCurrency: 'EUR',
  createdAt: _t0,
  updatedAt: _t0,
);

Expense _expense(
  String id,
  double amount, {
  bool deleted = false,
  String trip = 'trip-1',
}) => Expense(
  id: id,
  tripId: trip,
  title: id,
  amount: amount,
  currency: 'EUR',
  category: 'food',
  date: _t0,
  createdAt: _t0,
  updatedAt: _t0,
  isDeleted: deleted,
);

class _FakeExpenses extends StateNotifier<ExpenseState>
    implements ExpenseController {
  _FakeExpenses(List<Expense> expenses)
    : super(ExpenseState(expenses: expenses));
  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value();
}

class _FakePro extends StateNotifier<ProSubscriptionState>
    implements BillingSubscriptionNotifier {
  _FakePro(bool isPro) : super(ProSubscriptionState(isPro: isPro));
  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value();
}

final _recap = TripRecap.of(_trip, [
  _expense('a', 10.10),
  _expense('b', 20.20),
  _expense('c', 99, deleted: true),
  _expense('d', 50, trip: 'other'),
]);

Widget _card(Locale locale, {bool spending = false, bool watermark = true}) =>
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Center(
          child: WidgetCardRenderer.buildTripRecapCard(
            recap: _recap,
            l10n: AppLocalizations.of(context)!,
            showSpending: spending,
            watermark: watermark,
          ),
        ),
      ),
    );

void main() {
  test(
    'recap: route stops, days, flags and an exact total of live expenses',
    () {
      expect(_recap.stops, ['Rome, Italy', 'Florence, Italy', 'Paris, France']);
      expect(_recap.days, 10);
      expect(_recap.countryFlags, _trip.countryFlags);
      expect(_recap.totalSpent, 30.30);
      expect(_recap.currency, 'EUR');
    },
  );

  testWidgets(
    'spending shows only when turned on; watermark follows the plan',
    (tester) async {
      final en = lookupAppLocalizations(const Locale('en'));
      await tester.pumpWidget(_card(const Locale('en')));
      expect(find.text(en.tripRecapSpent), findsNothing);
      expect(find.text('PackBuddy'), findsOneWidget);
      expect(find.textContaining(AppConstants.shareShortLink), findsOneWidget);

      await tester.pumpWidget(
        _card(const Locale('en'), spending: true, watermark: false),
      );
      expect(find.text(en.tripRecapSpent), findsOneWidget);
      expect(find.textContaining('30.30'), findsOneWidget);
      expect(find.text('PackBuddy'), findsNothing);
      expect(find.textContaining(AppConstants.shareShortLink), findsNothing);
    },
  );

  testWidgets('card fits in all 20 languages with spending on', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    expect(AppLocalizations.supportedLocales, hasLength(20));
    for (final locale in AppLocalizations.supportedLocales) {
      await tester.pumpWidget(_card(locale, spending: true));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: locale.toString());
    }
  });

  Future<void> pumpSheet(WidgetTester tester, {required bool isPro}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // A fresh ProviderScope: overrides of a live one are not replaced on rebuild.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          expenseControllerProvider.overrideWith(
            (ref, tripId) => _FakeExpenses([_expense('a', 12)]),
          ),
          proSubscriptionProvider.overrideWith((ref) => _FakePro(isPro)),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: TripRecapSheet(trip: _trip)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sheet: spending off by default, the toggle reveals it', (
    tester,
  ) async {
    await pumpSheet(tester, isPro: false);
    final en = lookupAppLocalizations(const Locale('en'));
    final toggle = tester.widget<SwitchListTile>(
      find.byKey(const Key('recap_show_spending')),
    );
    expect(toggle.value, isFalse);
    expect(find.text(en.tripRecapSpent), findsNothing);
    await tester.tap(find.byKey(const Key('recap_show_spending')));
    await tester.pumpAndSettle();
    expect(find.text(en.tripRecapSpent), findsOneWidget);
  });

  testWidgets('sheet: extra themes are locked on free, open on Pro', (
    tester,
  ) async {
    await pumpSheet(tester, isPro: false);
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(3));
    expect(find.text('PackBuddy'), findsOneWidget);

    await pumpSheet(tester, isPro: true);
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
    expect(find.text('PackBuddy'), findsNothing);
    await tester.tap(find.byKey(const Key('recap_theme_ocean')));
    await tester.pumpAndSettle();
    final card = find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).gradient is LinearGradient &&
          (w.decoration as BoxDecoration).shape == BoxShape.rectangle,
    );
    final gradient =
        (tester.widget<DecoratedBox>(card).decoration as BoxDecoration).gradient
            as LinearGradient;
    expect(
      gradient.colors,
      WidgetCardRenderer.tripRecapGradients[TripRecapTheme.ocean],
    );
  });
}
