// ignore_for_file: must_be_immutable
// Phase 4 UI: shared-trip roles (owner / editor / viewer), expense split and "who owes whom",
// in all 20 languages, light + dark, at 320x568 and in RTL (ar).
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:packbuddy/core/theme/app_theme.dart';
import 'package:packbuddy/core/utils/currency_formatter.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/settlement.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/budget/presentation/screens/trip_detail_screen.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/add_expense_sheet.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/settle_up_card.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/trip_members_sheet.dart';
import 'package:packbuddy/features/checklist/domain/packing_item.dart';
import 'package:packbuddy/features/checklist/presentation/controllers/checklist_controller.dart';
import 'package:packbuddy/features/itinerary/domain/itinerary_item.dart';
import 'package:packbuddy/features/itinerary/presentation/screens/widgets/day_timeline_card.dart';
import 'package:packbuddy/features/profile/domain/friendship.dart';
import 'package:packbuddy/features/profile/presentation/controllers/friends_controller.dart';
import 'package:packbuddy/features/profile/presentation/controllers/profile_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';

class _FakeUser extends Fake implements User {
  _FakeUser(this.uid, {this.email});
  @override
  final String uid;
  @override
  final String? email;
  @override
  bool get emailVerified => true;
  @override
  String? get displayName => null;
}

class _FakeProfileController extends StateNotifier<ProfileState>
    implements ProfileController {
  _FakeProfileController() : super(const ProfileState());
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _FakeFriendsController extends StateNotifier<FriendsState>
    implements FriendsController {
  _FakeFriendsController()
    : super(
        const FriendsState(
          friends: [
            FriendUserSummary(
              uid: 'friend-uid',
              displayName: 'Ahmet Yılmaz',
              username: 'ahmet',
            ),
          ],
        ),
      );
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _FakeChecklistNotifier extends StateNotifier<ChecklistState>
    implements ChecklistNotifier {
  _FakeChecklistNotifier()
    : super(const ChecklistState(items: <PackingItem>[], isLoading: false));
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _FakeTripController extends StateNotifier<TripState>
    implements TripController {
  _FakeTripController(Trip trip) : super(TripState(trips: [trip]));
  final List<(String, TripRole)> roleCalls = [];

  @override
  Future<bool> setMemberRole(
    String tripId,
    String collaborator,
    TripRole role,
  ) async {
    roleCalls.add((collaborator, role));
    final trip = state.trips.single;
    state = TripState(
      trips: [
        trip.copyWith(
          memberRoles: {...trip.memberRoles, collaborator: role.name},
        ),
      ],
    );
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _FakeExpenseController extends StateNotifier<ExpenseState>
    implements ExpenseController {
  _FakeExpenseController(List<Expense> expenses)
    : super(ExpenseState(expenses: expenses));
  final List<
    ({String? paidByUid, List<String>? among, Map<String, double>? amounts})
  >
  added = [];
  final List<(String, String, double)> settled = [];
  final List<String> undone = [];

  @override
  Future<Expense?> addExpense({
    required String title,
    required double amount,
    required String currency,
    required String category,
    required DateTime date,
    String? paymentMethod,
    String? notes,
    String? paidByName,
    String? paidByUid,
    List<String>? splitAmong,
    Map<String, double>? splitAmounts,
  }) async {
    added.add((paidByUid: paidByUid, among: splitAmong, amounts: splitAmounts));
    return null;
  }

  @override
  Future<Settlement?> recordSettlement({
    required String fromId,
    required String toId,
    required int amountMinor,
    required String currency,
  }) async {
    settled.add((fromId, toId, amountMinor / 100));
    final settlement = Settlement(
      id: 's${settled.length}',
      userId: 'owner-uid',
      tripId: 'shared',
      fromUid: fromId,
      toUid: toId,
      amountMinor: amountMinor,
      currency: currency,
      createdAt: _now,
      updatedAt: _now,
    );
    state = state.copyWith(settlements: [...state.settlements, settlement]);
    return settlement;
  }

  @override
  Future<void> undoSettlement(String settlementId) async {
    undone.add(settlementId);
    state = state.copyWith(
      settlements: state.settlements
          .where((s) => s.id != settlementId)
          .toList(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

final _now = DateTime(2026, 11, 20, 12);
const _rawUid =
    'AbCdEfGhIjKlMnOpQrStUvWxYz12'; // unresolvable uid → generic numbered label

Trip _sharedTrip({Map<String, String> roles = const {}}) => Trip(
  id: 'shared',
  userId: 'owner-uid',
  title: 'Roma',
  destination: 'Roma, İtalya',
  // Fixed past dates keep the status badge stable regardless of the machine clock.
  startDate: DateTime(2025, 3, 1),
  endDate: DateTime(2025, 3, 5),
  defaultCurrency: 'TRY',
  createdAt: _now,
  updatedAt: _now,
  isShared: true,
  collaborators: const ['friend-uid', 'member-uid', _rawUid],
  memberRoles: roles,
);

Expense _expense(
  String id,
  double amount, {
  required String by,
  required String name,
  List<String>? among,
}) => Expense(
  id: id,
  userId: by,
  tripId: 'shared',
  title: 'Expense $id',
  amount: amount,
  currency: 'TRY',
  category: 'Food',
  date: _now,
  createdAt: _now,
  updatedAt: _now,
  createdByName: name,
  paidByUid: by,
  splitAmong: among,
);

/// owner pays 300 for all four, member pays 40 for member + friend →
/// friend owes 95, the raw uid 75, member 55, all to the owner (3 transfers).
final _expenses = [
  _expense('e1', 300, by: 'owner-uid', name: 'Ece'),
  _expense(
    'e2',
    40,
    by: 'member-uid',
    name: 'Ayşe',
    among: ['member-uid', 'friend-uid'],
  ),
];

final _owner = _FakeUser('owner-uid', email: 'owner@example.com');
final _member = _FakeUser('member-uid', email: 'member@example.com');

class _Harness {
  late _FakeTripController trips;
  late _FakeExpenseController expenses;

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    required Locale locale,
    required User user,
    Trip? trip,
    List<Expense>? expenseList,
    bool dark = false,
    bool asScreen = false,
  }) async {
    trips = _FakeTripController(trip ?? _sharedTrip());
    expenses = _FakeExpenseController(expenseList ?? _expenses);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(), // fresh container per run (overrides are not re-applied on update)
        overrides: [
          authUserProvider.overrideWithValue(user),
          tripControllerProvider.overrideWith((ref) => trips),
          friendsControllerProvider.overrideWith(
            (ref) => _FakeFriendsController(),
          ),
          profileControllerProvider.overrideWith(
            (ref) => _FakeProfileController(),
          ),
          checklistControllerProvider.overrideWith(
            (ref) => _FakeChecklistNotifier(),
          ),
          expenseControllerProvider('shared').overrideWith((ref) => expenses),
        ],
        child: MaterialApp(
          locale: locale,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: asScreen
              ? child
              : Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _phone(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(320, 568));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

void main() {
  final h = _Harness();
  final settleCard = Consumer(
    builder: (context, ref, _) {
      final state = ref.watch(expenseControllerProvider('shared'));
      final trip = ref.watch(tripControllerProvider).trips.single;
      return SettleUpCard(
        trip: trip,
        expenses: state.expenses,
        settlements: state.settlements,
      );
    },
  );

  group('Who owes whom', () {
    testWidgets(
      '20 languages × light/dark at 320x568: who may mark what as paid',
      (tester) async {
        await _phone(tester);
        for (final locale in AppLocalizations.supportedLocales) {
          final l10n = lookupAppLocalizations(locale);
          for (final dark in [false, true]) {
            final where = '$locale ${dark ? 'dark' : 'light'}';
            await h.pump(
              tester,
              settleCard,
              locale: locale,
              user: _owner,
              dark: dark,
            );
            expect(tester.takeException(), isNull, reason: 'owner, $where');
            expect(find.text(l10n.settleUpTitle), findsOneWidget);
            expect(find.text('Ahmet Yılmaz'), findsOneWidget);
            expect(find.text('Ayşe'), findsOneWidget);
            expect(
              find.text(
                '${appL10nFor(locale.languageCode).collabCollaborator} 1',
              ),
              findsOneWidget,
            );
            expect(find.text(_rawUid), findsNothing);
            expect(
              find.text(l10n.settleUpMarkPaid),
              findsNWidgets(3),
              reason: 'owner settles any transfer, $where',
            );
          }

          await h.pump(tester, settleCard, locale: locale, user: _member);
          expect(tester.takeException(), isNull, reason: 'editor, $locale');
          expect(
            find.text(l10n.settleUpMarkPaid),
            findsOneWidget,
            reason: 'editor only their own transfer, $locale',
          );

          await h.pump(
            tester,
            settleCard,
            locale: locale,
            user: _member,
            trip: _sharedTrip(roles: {'member-uid': 'viewer'}),
          );
          expect(
            find.text(l10n.settleUpMarkPaid),
            findsNothing,
            reason: 'viewer, $locale',
          );
          expect(find.text(l10n.settleUpTitle), findsOneWidget);
        }
      },
    );

    testWidgets(
      'one tap records the transfer, balances update at once, undo restores it',
      (tester) async {
        await _phone(tester);
        final l10n = lookupAppLocalizations(const Locale('tr'));
        await h.pump(
          tester,
          settleCard,
          locale: const Locale('tr'),
          user: _owner,
        );

        await tester.tap(find.text(l10n.settleUpMarkPaid).first);
        await tester.pumpAndSettle();
        expect(h.expenses.settled, [
          ('friend-uid', 'owner-uid', 95.0),
        ]); // largest debt first
        expect(find.text(l10n.settleUpMarkPaid), findsNWidgets(2));
        expect(find.text('Ahmet Yılmaz'), findsNothing);
        expect(find.text(l10n.settleUpRecorded), findsOneWidget);

        await tester.tap(find.text(l10n.undo));
        await tester.pumpAndSettle();
        expect(h.expenses.undone, ['s1']);
        expect(find.text(l10n.settleUpMarkPaid), findsNWidgets(3));
      },
    );

    testWidgets(
      'everything settled shows the all-settled state; RTL mirrors the row',
      (tester) async {
        await _phone(tester);
        final ar = lookupAppLocalizations(const Locale('ar'));
        await h.pump(
          tester,
          settleCard,
          locale: const Locale('ar'),
          user: _owner,
          dark: true,
        );
        expect(
          Directionality.of(tester.element(find.byType(SettleUpCard))),
          TextDirection.rtl,
        );
        expect(tester.takeException(), isNull);
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.text(ar.settleUpMarkPaid).first);
          await tester.pumpAndSettle();
        }
        expect(find.text(ar.settleUpAllSettled), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Expense split', () {
    Widget opener(String tripId) => Builder(
      builder: (context) => TextButton(
        onPressed: () => AddExpenseSheet.show(
          context,
          tripId: tripId,
          defaultCurrency: 'TRY',
        ),
        child: const Text('open'),
      ),
    );

    Future<void> open(
      WidgetTester tester,
      Locale locale,
      User user, {
      Trip? trip,
      bool dark = false,
    }) async {
      await h.pump(
        tester,
        opener('shared'),
        locale: locale,
        user: user,
        trip: trip,
        dark: dark,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      '20 languages × light/dark: everyone selected by default; custom mode fits 320 px',
      (tester) async {
        await _phone(tester);
        for (final locale in AppLocalizations.supportedLocales) {
          final l10n = lookupAppLocalizations(locale);
          for (final dark in [false, true]) {
            final where = '$locale ${dark ? 'dark' : 'light'}';
            await open(tester, locale, _member, dark: dark);
            expect(tester.takeException(), isNull, reason: 'equal, $where');
            expect(find.text(l10n.splitBetween), findsOneWidget);
            final chips = tester.widgetList<FilterChip>(
              find.byWidgetPredicate(
                (w) => w is FilterChip && '${w.key}'.contains('split-chip-'),
              ),
            );
            expect(chips.length, 4, reason: where);
            expect(
              chips.every((c) => c.selected),
              isTrue,
              reason: 'smart default = everyone, $where',
            );

            await tester.ensureVisible(find.text(l10n.splitCustom));
            await tester.tap(find.text(l10n.splitCustom));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'custom, $where');
            expect(
              find.byKey(const ValueKey('split-share-member-uid')),
              findsOneWidget,
            );
          }
        }
      },
    );

    testWidgets(
      'solo trips show no split at all; viewers cannot open the sheet',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));
        final solo = _sharedTrip().copyWith(
          isShared: false,
          collaborators: const [],
        );
        await open(tester, const Locale('en'), _owner, trip: solo);
        expect(find.text(l10n.addExpense), findsOneWidget);
        expect(find.text(l10n.splitBetween), findsNothing);

        await open(
          tester,
          const Locale('en'),
          _member,
          trip: _sharedTrip(roles: {'member-uid': 'viewer'}),
        );
        expect(find.text(l10n.addExpense), findsNothing);
        expect(
          find.text(l10n.readOnlyBadge),
          findsOneWidget,
        ); // snackbar instead of the sheet
      },
    );

    testWidgets(
      'validation: nobody selected / shares not adding up; valid splits are saved',
      (tester) async {
        await _phone(tester);
        final l10n = lookupAppLocalizations(const Locale('en'));
        Future<void> fill() async {
          await tester.enterText(find.byType(TextFormField).at(0), '100');
          await tester.enterText(find.byType(TextFormField).at(1), 'Dinner');
          await tester.pump();
        }

        Future<void> save() async {
          await tester.ensureVisible(find.text(l10n.save));
          await tester.tap(find.text(l10n.save));
          await tester.pumpAndSettle();
        }

        // Nobody selected
        await open(tester, const Locale('en'), _member);
        await fill();
        for (final id in ['owner-uid', 'friend-uid', 'member-uid', _rawUid]) {
          await tester.ensureVisible(find.byKey(ValueKey('split-chip-$id')));
          await tester.tap(find.byKey(ValueKey('split-chip-$id')));
          await tester.pump();
        }
        await save();
        expect(find.text(l10n.splitSelectAtLeastOne), findsOneWidget);
        expect(h.expenses.added, isEmpty);

        // Partial equal split: two people
        await tester.tap(find.byKey(const ValueKey('split-chip-member-uid')));
        await tester.tap(find.byKey(const ValueKey('split-chip-friend-uid')));
        await save();
        expect(h.expenses.added.single.among, ['friend-uid', 'member-uid']);
        expect(h.expenses.added.single.amounts, isNull);
        expect(
          h.expenses.added.single.paidByUid,
          isNull,
        ); // editor: payer defaults to me in the controller

        // Custom: 60 + 30 ≠ 100 → error; 60 + 40 → saved
        await open(tester, const Locale('en'), _member);
        await fill();
        await tester.ensureVisible(find.text(l10n.splitCustom));
        await tester.tap(find.text(l10n.splitCustom));
        await tester.pumpAndSettle();
        for (final id in ['owner-uid', 'friend-uid', 'member-uid', _rawUid]) {
          await tester.enterText(find.byKey(ValueKey('split-share-$id')), '');
        }
        await tester.enterText(
          find.byKey(const ValueKey('split-share-owner-uid')),
          '60',
        );
        await tester.enterText(
          find.byKey(const ValueKey('split-share-member-uid')),
          '30',
        );
        await save();
        expect(
          find.text(
            l10n.splitMustTotal(CurrencyFormatter.format(100, currency: 'TRY')),
          ),
          findsOneWidget,
        );
        expect(h.expenses.added, isEmpty);

        await tester.enterText(
          find.byKey(const ValueKey('split-share-member-uid')),
          '40,00',
        );
        await save();
        expect(h.expenses.added.single.amounts, {
          'owner-uid': 60.0,
          'member-uid': 40.0,
        });
        expect(h.expenses.added.single.among, ['owner-uid', 'member-uid']);
      },
    );

    testWidgets('the owner picks the payer by member id', (tester) async {
      await _phone(tester);
      final l10n = lookupAppLocalizations(const Locale('en'));
      await open(tester, const Locale('en'), _owner);
      await tester.enterText(find.byType(TextFormField).at(0), '50');
      await tester.enterText(find.byType(TextFormField).at(1), 'Taxi');
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ahmet Yılmaz').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l10n.save));
      await tester.tap(find.text(l10n.save));
      await tester.pumpAndSettle();
      expect(h.expenses.added.single.paidByUid, 'friend-uid');
      expect(h.expenses.added.single.among, [
        'owner-uid',
        'friend-uid',
        'member-uid',
        _rawUid,
      ]);
    });
  });

  group('Roles', () {
    testWidgets(
      'crew sheet: 20 languages × light/dark; owner switches editor ↔ viewer',
      (tester) async {
        await _phone(tester);
        final trip = _sharedTrip(roles: {'member-uid': 'viewer'});
        for (final locale in AppLocalizations.supportedLocales) {
          final l10n = lookupAppLocalizations(locale);
          for (final dark in [false, true]) {
            final where = '$locale ${dark ? 'dark' : 'light'}';
            await h.pump(
              tester,
              TripMembersSheet(trip: trip),
              locale: locale,
              user: _owner,
              trip: trip,
              dark: dark,
            );
            expect(tester.takeException(), isNull, reason: 'owner, $where');
            expect(
              find.byIcon(Icons.manage_accounts_outlined),
              findsNWidgets(3),
            );
            expect(find.text(l10n.roleEditor), findsNWidgets(2));
            expect(find.text(l10n.roleViewer), findsOneWidget);
          }
          await h.pump(
            tester,
            TripMembersSheet(trip: trip),
            locale: locale,
            user: _member,
            trip: trip,
          );
          expect(tester.takeException(), isNull, reason: 'viewer, $locale');
          expect(find.byIcon(Icons.manage_accounts_outlined), findsNothing);
          expect(
            find.text(l10n.leaveTrip),
            findsOneWidget,
          ); // viewers may still leave
        }

        final l10n = lookupAppLocalizations(const Locale('tr'));
        await h.pump(
          tester,
          TripMembersSheet(trip: trip),
          locale: const Locale('tr'),
          user: _owner,
          trip: trip,
        );
        await tester.tap(find.byIcon(Icons.manage_accounts_outlined).first);
        await tester.pumpAndSettle();
        expect(find.text(l10n.roleViewerHint), findsOneWidget);
        await tester.tap(find.text(l10n.roleViewerHint));
        await tester.pumpAndSettle();
        expect(h.trips.roleCalls, [('friend-uid', TripRole.viewer)]);
        expect(find.text(l10n.memberRoleUpdated), findsOneWidget);
        expect(find.text(l10n.roleViewer), findsNWidgets(2));
      },
    );

    testWidgets(
      'trip detail: viewers get a read-only badge and no add / edit / delete controls',
      (tester) async {
        await _phone(tester);
        final viewerTrip = _sharedTrip(roles: {'member-uid': 'viewer'});
        for (final locale in AppLocalizations.supportedLocales) {
          final l10n = lookupAppLocalizations(locale);
          await h.pump(
            tester,
            TripDetailScreen(trip: viewerTrip),
            locale: locale,
            user: _member,
            trip: viewerTrip,
            asScreen: true,
            dark: locale.languageCode == 'ar',
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'viewer detail, $locale',
          );
          expect(
            find.byKey(const ValueKey('trip-read-only-badge')),
            findsOneWidget,
          );
          expect(find.text(l10n.readOnlyBadge), findsOneWidget);
          expect(find.byType(FloatingActionButton), findsNothing);
          expect(find.byTooltip(l10n.deleteTrip), findsNothing);
          expect(find.byTooltip(l10n.editTrip), findsNothing);
          expect(
            tester
                .widgetList<Dismissible>(find.byType(Dismissible))
                .every((d) => d.direction == DismissDirection.none),
            isTrue,
          );
        }

        // Editors keep editing but cannot delete the trip; the owner can.
        await h.pump(
          tester,
          TripDetailScreen(trip: _sharedTrip()),
          locale: const Locale('en'),
          user: _member,
          asScreen: true,
        );
        await tester.pumpAndSettle();
        final en = lookupAppLocalizations(const Locale('en'));
        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byTooltip(en.editTrip), findsOneWidget);
        expect(find.byTooltip(en.deleteTrip), findsNothing);
        expect(
          find.byKey(const ValueKey('trip-read-only-badge')),
          findsNothing,
        );

        await h.pump(
          tester,
          TripDetailScreen(trip: _sharedTrip()),
          locale: const Locale('en'),
          user: _owner,
          asScreen: true,
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip(en.deleteTrip), findsOneWidget);
      },
    );

    testWidgets(
      'itinerary card without callbacks is read-only (no delete / edit buttons)',
      (tester) async {
        final item = ItineraryItem(
          id: 'i1',
          userId: 'owner-uid',
          tripId: 'shared',
          dayNumber: 1,
          date: '2025-03-01',
          title: 'Kolezyum',
          createdAt: _now,
          updatedAt: _now,
        );
        await h.pump(
          tester,
          DayTimelineCard(item: item, languageCode: 'en'),
          locale: const Locale('en'),
          user: _member,
        );
        expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
        expect(find.byIcon(Icons.edit_outlined), findsNothing);
        expect(find.text('Kolezyum'), findsOneWidget);
      },
    );
  });
}
