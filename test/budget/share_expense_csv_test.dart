import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/share_trip_sheet.dart';
import 'package:packbuddy/features/profile/presentation/controllers/friends_controller.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/paywall_sheet.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

class _FakeTrips extends StateNotifier<TripState> implements TripController {
  _FakeTrips(Trip trip) : super(TripState(trips: [trip]));
  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value();
}

class _FakeFriends extends StateNotifier<FriendsState>
    implements FriendsController {
  _FakeFriends() : super(const FriendsState());
  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value();
}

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

final _t0 = DateTime(2026, 7, 1);
final _trip = Trip(
  id: 'trip-1',
  title: 'Roma "Yaz", 2026',
  destination: 'Italy',
  startDate: _t0,
  endDate: _t0.add(const Duration(days: 4)),
  defaultCurrency: 'TRY',
  createdAt: _t0,
  updatedAt: _t0,
);
final _expense = Expense(
  id: 'e1',
  tripId: 'trip-1',
  title: '=Pizza',
  amount: 250,
  currency: 'TRY',
  category: 'food',
  date: _t0,
  createdAt: _t0,
  updatedAt: _t0,
  paidByName: 'Ali',
);

const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

Widget _app({required bool isPro, Locale locale = const Locale('tr')}) =>
    ProviderScope(
      overrides: [
        tripControllerProvider.overrideWith((ref) => _FakeTrips(_trip)),
        friendsControllerProvider.overrideWith((ref) => _FakeFriends()),
        expenseControllerProvider.overrideWith(
          (ref, tripId) => _FakeExpenses([_expense]),
        ),
        proSubscriptionProvider.overrideWith((ref) => _FakePro(isPro)),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(child: ShareTripSheet(trip: _trip)),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final tr = lookupAppLocalizations(const Locale('tr'));
  final csvButton = find.byKey(const ValueKey('share_expense_csv'));

  late Directory tmp;
  late List<MethodCall> shares;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('pb_csv_');
    shares = [];
    messenger.setMockMethodCallHandler(_pathChannel, (call) async => tmp.path);
    messenger.setMockMethodCallHandler(_shareChannel, (call) async {
      shares.add(call);
      return 'dev.fluttercommunity.plus/share/success';
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_pathChannel, null);
    messenger.setMockMethodCallHandler(_shareChannel, null);
    tmp.deleteSync(recursive: true);
  });

  testWidgets('Pro: writes a BOM-prefixed ; CSV and shares it as text/csv', (
    tester,
  ) async {
    await tester.pumpWidget(_app(isPro: true));
    await tester.ensureVisible(csvButton);
    await tester.tap(csvButton);
    // Real file IO: let the event loop run, then flush the test zone's continuations.
    for (var i = 0; i < 100 && shares.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    expect(shares, hasLength(1));
    final args = shares.single.arguments as Map;
    final path = (args['paths'] as List).single as String;
    expect(args['mimeTypes'], ['text/csv']);
    expect(path, endsWith('PackBuddy_Roma_Yaz_2026_expenses.csv'));
    expect(args['subject'], tr.csvExportSubject(_trip.title));

    final bytes = File(path).readAsBytesSync();
    expect(bytes.sublist(0, 3), [
      0xEF,
      0xBB,
      0xBF,
    ], reason: 'UTF-8 BOM for Excel');
    final text = File(path).readAsStringSync();
    expect(
      text,
      contains("2026-07-01;'=Pizza;${tr.food};Ali;250,00;TRY;1;250,00\r\n"),
    );
    expect(find.text(tr.csvExportFailed), findsNothing);
  });

  testWidgets('Pro: a write/share failure shows a localized SnackBar', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(
      _pathChannel,
      (call) async => throw PlatformException(code: 'io'),
    );
    await tester.pumpWidget(_app(isPro: true));
    await tester.ensureVisible(csvButton);
    await tester.tap(csvButton);
    await tester.pumpAndSettle();

    expect(shares, isEmpty);
    expect(find.text(tr.csvExportFailed), findsOneWidget);
  });

  testWidgets(
    'free user: the CSV button opens the paywall and shares nothing',
    (tester) async {
      await tester.pumpWidget(_app(isPro: false));
      await tester.ensureVisible(csvButton);
      await tester.tap(csvButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(PaywallSheet), findsOneWidget);
      expect(shares, isEmpty);
    },
  );

  testWidgets('CSV button fits 320x568 in all 20 languages (ar is RTL)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final locale in AppLocalizations.supportedLocales) {
      await tester.pumpWidget(_app(isPro: true, locale: locale));
      await tester.pump();
      final l = lookupAppLocalizations(locale);
      expect(
        find.descendant(of: csvButton, matching: find.text(l.csvExportButton)),
        findsOneWidget,
        reason: locale.languageCode,
      );
      expect(
        Directionality.of(tester.element(csvButton)),
        locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      );
      expect(tester.takeException(), isNull, reason: locale.languageCode);
    }
  });
}
