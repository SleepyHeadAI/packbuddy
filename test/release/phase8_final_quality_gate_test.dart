// Phase 8 final quality gate: the screens built or reworked in phases 1-7 render in all 20
// languages x 3 screen sizes (320x568, 390x844, 800x1280) x light / dark at 1.3x text scale with
// zero overflow, the right text direction (ar = RTL) and a fully visible, unclipped primary action.
//
// The app's bundled fonts (Figtree, Noto Sans, JetBrains Mono) are loaded so Latin, Greek, Cyrillic
// and Vietnamese text is measured with real glyphs; CJK falls back to the square test glyphs, which
// match real full-width CJK glyphs.
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:packbuddy/core/l10n/language_selector_sheet.dart';
import 'package:packbuddy/core/l10n/locale_provider.dart';
import 'package:packbuddy/core/services/app_update_service.dart';
import 'package:packbuddy/core/services/notification_service.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/theme/app_theme.dart';
import 'package:packbuddy/core/widgets/app_update_gate.dart';
import 'package:packbuddy/data/sync_engine/sync_engine.dart';
import 'package:packbuddy/features/admin/admin_service.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/auth/auth_screen.dart';
import 'package:packbuddy/features/budget/domain/expense.dart';
import 'package:packbuddy/features/budget/domain/trip.dart';
import 'package:packbuddy/features/budget/presentation/controllers/expense_controller.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/budget/presentation/screens/trip_detail_screen.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/add_expense_sheet.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/settle_up_card.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/share_trip_sheet.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/trip_members_sheet.dart';
import 'package:packbuddy/features/checklist/domain/packing_item.dart';
import 'package:packbuddy/features/checklist/presentation/controllers/checklist_controller.dart';
import 'package:packbuddy/features/dashboard/presentation/dashboard_screen.dart';
import 'package:packbuddy/features/itinerary/domain/itinerary_item.dart';
import 'package:packbuddy/features/itinerary/presentation/controllers/itinerary_controller.dart';
import 'package:packbuddy/features/itinerary/presentation/screens/itinerary_screen.dart';
import 'package:packbuddy/features/profile/domain/friendship.dart';
import 'package:packbuddy/features/profile/domain/user_profile.dart';
import 'package:packbuddy/features/profile/presentation/controllers/friends_controller.dart';
import 'package:packbuddy/features/profile/presentation/controllers/profile_controller.dart';
import 'package:packbuddy/features/search/domain/search_result.dart';
import 'package:packbuddy/features/search/presentation/controllers/search_controller.dart';
import 'package:packbuddy/features/search/presentation/screens/global_search_screen.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/settings_screen.dart';
import 'package:packbuddy/features/vault/data/vault_pin_reset_verifier.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';
import 'package:packbuddy/features/vault/presentation/screens/vault_screen.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/vault_pin_recovery_sheet.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

const _sizes = [Size(320, 568), Size(390, 844), Size(800, 1280)];
const _textScale = 1.3;

/// Scripts without a bundled font render as square 1em test glyphs, far wider than real Arabic,
/// Devanagari or Thai text: overflow is still checked (conservatively), label truncation is not.
const _noBundledGlyphs = {'ar', 'hi', 'th'};

/// Registers the bundled font files under the family names AppTypography uses in tests, plus
/// Roboto (Material's default; Noto Sans is slightly wider, so the check stays conservative).
Future<void> _loadBundledFonts() async {
  const families = {
    'Figtree': 'Figtree',
    'Noto Sans': 'NotoSans',
    'Roboto': 'NotoSans',
    'JetBrains Mono': 'JetBrainsMono',
  };
  for (final MapEntry(key: family, value: file) in families.entries) {
    final loader = FontLoader(family);
    for (final font in Directory('assets/fonts').listSync().whereType<File>()) {
      final name = font.uri.pathSegments.last;
      if (name.startsWith('$file-') && name.endsWith('.ttf')) {
        loader.addFont(
          Future.value(ByteData.sublistView(font.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }
}

final _now = DateTime(2026, 12, 1, 10);
final _today = DateTime.now();

class _User extends Fake implements User {
  @override
  final String uid = 'owner-uid';
  @override
  final String? email = 'owner@packbuddy.app';
  @override
  final String? displayName = 'Maximilian Schwarzenberger';
  @override
  final bool emailVerified = true;
  @override
  final List<UserInfo> providerData = const [];
}

class _Locale extends LocaleNotifier {
  _Locale(Locale initial) : super() {
    state = initial;
  }
}

class _Trips extends StateNotifier<TripState> implements TripController {
  _Trips(List<Trip> trips) : super(TripState(isLoading: false, trips: trips));
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Checklist extends StateNotifier<ChecklistState>
    implements ChecklistNotifier {
  _Checklist(List<PackingItem> items)
    : super(ChecklistState(isLoading: false, items: items));
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Vault extends StateNotifier<VaultState> implements VaultController {
  _Vault(super.state);
  @override
  int getRemainingPinAttempts() => 5;
  @override
  bool isPinLockedOut() => false;
  @override
  int getPinLockoutRemainingSeconds() => 0;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Sync extends StateNotifier<SyncState> implements SyncEngine {
  _Sync() : super(SyncState(status: SyncStatus.upToDate, lastSyncTime: _now));
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Pro extends StateNotifier<ProSubscriptionState>
    implements MockRevenueCatNotifier {
  _Pro() : super(const ProSubscriptionState(isPro: true));
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Expenses extends StateNotifier<ExpenseState>
    implements ExpenseController {
  _Expenses(List<Expense> expenses) : super(ExpenseState(expenses: expenses));
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Friends extends StateNotifier<FriendsState>
    implements FriendsController {
  _Friends()
    : super(
        const FriendsState(
          friends: [
            FriendUserSummary(
              uid: 'friend-uid',
              displayName: 'Konstantinos Papadopoulos',
              username: 'kostas',
            ),
            FriendUserSummary(
              uid: 'member-uid',
              displayName: 'Anastasia Wolkonskaja',
              username: 'anastasia',
            ),
          ],
        ),
      );
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Profile extends StateNotifier<ProfileState>
    implements ProfileController {
  _Profile()
    : super(
        ProfileState(
          profile: UserProfile(
            uid: 'owner-uid',
            displayName: 'Maximilian Schwarzenberger',
            email: 'owner@packbuddy.app',
            createdAt: DateTime(2025, 5, 1),
          ),
        ),
      );
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Itinerary extends StateNotifier<ItineraryState>
    implements ItineraryController {
  _Itinerary(List<ItineraryItem> items)
    : super(ItineraryState(tripId: 'shared', totalDays: 5, items: items));
  @override
  void selectDay(int day) => state = state.copyWith(selectedDay: day);
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Reminders extends StateNotifier<bool>
    implements PackingRemindersNotifier {
  _Reminders() : super(true);
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Update extends AppUpdateController {
  _Update(AppUpdateStatus status)
    : super(client: const PlayUpdateClient(), isAndroid: false) {
    state = status;
  }
}

class _PasswordVerifier implements VaultPinResetVerifier {
  @override
  bool get requiresSecret => true;
  @override
  Future<void> verify({String? secret}) async {}
}

/// Runs [open] once after the first frame (sheets / dialogs opened the way users open them).
class _Opener extends ConsumerStatefulWidget {
  const _Opener(this.open);
  final void Function(BuildContext context, WidgetRef ref) open;
  @override
  ConsumerState<_Opener> createState() => _OpenerState();
}

class _OpenerState extends ConsumerState<_Opener> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.open(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.expand());
}

// -------------------------------------------------------------------------------- fixtures
final _sharedTrip = Trip(
  id: 'shared',
  userId: 'owner-uid',
  title: 'European Grand Tour & Cultural Expedition',
  destination: 'Berlin, Deutschland & Wien, Österreich',
  countryCode: 'DE',
  // Ongoing (longest status badge), relative to the real clock the trip status uses.
  startDate: _today.subtract(const Duration(days: 1)),
  endDate: _today.add(const Duration(days: 3)),
  budgetLimit: 2500,
  defaultCurrency: 'EUR',
  transportMode: 'uçak',
  createdAt: _now,
  updatedAt: _now,
  isShared: true,
  collaborators: const ['friend-uid', 'member-uid'],
  memberRoles: const {'member-uid': 'viewer'},
);

Expense _expense(
  String id,
  double amount,
  String by,
  String name, {
  List<String>? among,
}) => Expense(
  id: id,
  userId: by,
  tripId: 'shared',
  title: 'Traditional Dinner at the Historic Old Town Restaurant',
  amount: amount,
  currency: 'EUR',
  category: 'Food',
  date: _now,
  createdAt: _now,
  updatedAt: _now,
  createdByName: name,
  paidByUid: by,
  splitAmong: among,
);

final _expenses = [
  _expense('e1', 1234.56, 'owner-uid', 'Maximilian'),
  _expense(
    'e2',
    98.40,
    'member-uid',
    'Anastasia',
    among: ['member-uid', 'friend-uid'],
  ),
];

final _item = PackingItem(
  id: 'item-1',
  tripId: 'shared',
  name: 'Noise Cancelling Headphones',
  category: 'Electronics',
  quantity: 2,
  isPacked: false,
  createdAt: _now,
  updatedAt: _now,
);

final _activity = ItineraryItem(
  id: 'a1',
  userId: 'owner-uid',
  tripId: 'shared',
  dayNumber: 1,
  date: '2026-12-01',
  time: '09:30',
  title: 'Guided tour of the Kunsthistorisches Museum',
  location: 'Kunsthistorisches Museum, Maria-Theresien-Platz, Wien',
  description: 'Meet the guide at the main entrance.',
  createdAt: _now,
  updatedAt: _now,
);

Document _doc(String id, String title, DateTime? expiry) => Document(
  id: id,
  userId: 'owner-uid',
  tripId: 'shared',
  title: title,
  category: 'Passport',
  localImagePath: '',
  fileType: 'pdf',
  fileSizeBytes: 1024 * 500,
  createdAt: _now,
  updatedAt: _now,
  expiryDate: expiry,
);

final _docs = [
  _doc(
    'd1',
    'Biometric Passport & International Travel Insurance',
    _today.subtract(const Duration(days: 2)),
  ),
  _doc(
    'd2',
    'Schengen Visa (Multiple Entry)',
    _today.add(const Duration(days: 12)),
  ),
];

const _hits = [
  SearchResult(
    id: 'a1',
    title: 'Guided tour of the Kunsthistorisches Museum',
    subtitle: 'Kunsthistorisches Museum, Wien • 2026-12-01 09:30',
    type: SearchResultType.itinerary,
    tripId: 'shared',
    dayNumber: 1,
  ),
  SearchResult(
    id: 'shared',
    title: 'European Grand Tour & Cultural Expedition',
    subtitle: 'Berlin, Deutschland & Wien, Österreich',
    type: SearchResultType.trip,
  ),
];

// ----------------------------------------------------------------------------------- cases
class _Case {
  const _Case(
    this.name,
    this.home, {
    this.primary,
    this.vault,
    this.update = AppUpdateStatus.idle,
    this.signedIn = true,
    this.labelIsContent = false,
  });

  final String name;
  final Widget Function(String lang) home;

  /// The action that must stay fully on screen and unclipped (scrolled into view first).
  final Finder Function(AppLocalizations l10n)? primary;

  /// The action shows user content (a place, a search hit) that may ellipsize by design.
  final bool labelIsContent;
  final VaultState? vault;
  final AppUpdateStatus update;
  final bool signedIn;
}

Widget _inScroll(Widget child) =>
    Scaffold(body: SingleChildScrollView(child: child));

final _cases = <_Case>[
  _Case(
    'Sign in',
    (_) => const AuthScreen(),
    primary: (t) => find.text(t.authSignIn),
    signedIn: false,
  ),
  _Case(
    'Language picker',
    (lang) =>
        _Opener((c, ref) => showLanguageSelectorSheet(c, ref, Locale(lang))),
    signedIn: false,
  ),
  _Case('Home', (_) => const DashboardScreen()),
  _Case(
    'Trip detail (shared, ongoing)',
    (_) => TripDetailScreen(trip: _sharedTrip),
    primary: (t) => find.byType(FloatingActionButton),
  ),
  _Case(
    'Trip crew & roles',
    (_) => _inScroll(TripMembersSheet(trip: _sharedTrip)),
    primary: (t) => find.text(t.shareTrip),
  ),
  _Case(
    'Settle up',
    (_) => _inScroll(
      SettleUpCard(
        trip: _sharedTrip,
        expenses: _expenses,
        settlements: const [],
      ),
    ),
    primary: (t) => find.text(t.settleUpMarkPaid),
  ),
  _Case(
    'Add expense with split',
    (_) => _Opener(
      (c, _) =>
          AddExpenseSheet.show(c, tripId: 'shared', defaultCurrency: 'EUR'),
    ),
    primary: (t) => find.text(t.save),
  ),
  _Case(
    'Trip plan + open in maps',
    (_) => ItineraryScreen(trip: _sharedTrip),
    primary: (t) => find.byKey(const ValueKey('open_in_maps_a1')),
    labelIsContent: true,
  ),
  _Case(
    'Global search',
    (_) => const GlobalSearchScreen(),
    primary: (t) => find.text(_hits.first.title),
    labelIsContent: true,
  ),
  _Case(
    'Vault + expiry badges',
    (_) => const VaultScreen(),
    primary: (t) => find.text(t.documentExpired),
    vault: VaultState(
      isLoading: false,
      isLocked: false,
      hasPin: true,
      documents: _docs,
    ),
  ),
  _Case(
    'Vault PIN recovery',
    (_) => const Scaffold(body: VaultPinRecoverySheet()),
    primary: (t) => find.byKey(const Key('verify_identity_button')),
    vault: const VaultState(isLoading: false, isLocked: true, hasPin: true),
  ),
  _Case(
    'Settings',
    (_) => const SettingsScreen(),
    primary: (t) => find.byKey(const Key('reminder_switch_budget')),
  ),
  _Case(
    'Share sheet + CSV',
    (_) => _inScroll(ShareTripSheet(trip: _sharedTrip)),
    primary: (t) => find.byKey(const ValueKey('share_expense_csv')),
  ),
  _Case(
    'Forced update gate',
    (_) => const Scaffold(body: Center(child: Text('home'))),
    primary: (t) => find.text(t.updateNowButton),
    update: AppUpdateStatus.required,
  ),
  _Case(
    'Flexible update banner',
    (_) => const Scaffold(body: Center(child: Text('home'))),
    primary: (t) => find.text(t.updateRestartButton),
    update: AppUpdateStatus.ready,
  ),
];

Widget _app(_Case c, String lang, bool dark) {
  final locale = Locale(lang);
  return ProviderScope(
    key: ValueKey(
      '$lang-$dark',
    ), // fresh container: overrideWith notifiers are created once
    overrides: [
      localeProvider.overrideWith((ref) => _Locale(locale)),
      authUserProvider.overrideWithValue(c.signedIn ? _User() : null),
      tripControllerProvider.overrideWith((ref) => _Trips([_sharedTrip])),
      checklistControllerProvider.overrideWith((ref) => _Checklist([_item])),
      vaultControllerProvider.overrideWith(
        (ref) =>
            _Vault(c.vault ?? VaultState(isLoading: false, documents: _docs)),
      ),
      syncEngineProvider.overrideWith((ref) => _Sync()),
      proSubscriptionProvider.overrideWith((ref) => _Pro()),
      expenseControllerProvider.overrideWith(
        (ref, tripId) => _Expenses(_expenses),
      ),
      friendsControllerProvider.overrideWith((ref) => _Friends()),
      profileControllerProvider.overrideWith((ref) => _Profile()),
      itineraryControllerFamily('shared')
          .overrideWith((ref) => _Itinerary([_activity])),
      globalSearchControllerProvider.overrideWith((ref) {
        final search = GlobalSearchController(ref);
        search.state = const SearchState(
          query: 'Wien',
          allResults: _hits,
          filteredResults: _hits,
        );
        return search;
      }),
      packingRemindersProvider.overrideWith((ref) => _Reminders()),
      notificationServiceProvider.overrideWithValue(FakeNotificationService()),
      isAdminProvider.overrideWith((ref) => false),
      vaultPinResetVerifierProvider.overrideWithValue(_PasswordVerifier()),
      appUpdateControllerProvider.overrideWith((ref) => _Update(c.update)),
    ],
    child: MaterialApp(
      locale: locale,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => AppUpdateGate(child: child!),
      home: c.home(lang),
    ),
  );
}

/// Pumps [body] while collecting layout overflows; any other framework error still fails the test.
Future<List<String>> _overflows(Future<void> Function() body) async {
  final found = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.exceptionAsString();
    if (text.contains('overflowed')) {
      final at = RegExp(r'(lib/[\w/]+\.dart:\d+)')
          .firstMatch(details.toString().replaceAll('\\', '/'))
          ?.group(1);
      found.add('${text.split('\n').first}${at == null ? '' : ' @ $at'}');
    } else {
      previous?.call(details);
    }
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return found;
}

/// Null when [finder] is on screen, inside the viewport and (with [checkLabel]) none of its text
/// is cut or ellipsized.
Future<String?> _primaryProblem(
  WidgetTester tester,
  Finder finder,
  Size size, {
  required bool checkLabel,
}) async {
  if (finder.evaluate().isEmpty) return 'primary action not found';
  final target = finder.first;
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 300));
  final rect = tester.getRect(target);
  const slack = 0.5;
  if (rect.left < -slack ||
      rect.top < -slack ||
      rect.right > size.width + slack ||
      rect.bottom > size.height + slack) {
    return 'primary action outside the ${size.width.toInt()}x${size.height.toInt()} viewport: $rect';
  }
  if (!checkLabel) return null;
  final paragraphs = find.descendant(
    of: target,
    matching: find.byType(RichText),
    matchRoot: true,
  );
  for (final p in tester.renderObjectList<RenderParagraph>(paragraphs)) {
    if (p.didExceedMaxLines) {
      return 'primary action label is cut: "${p.text.toPlainText()}" (${p.size})';
    }
  }
  return null;
}

void main() {
  setUpAll(_loadBundledFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'packbuddy_is_pro_member': true});
    await PreferencesService.init();
    await PreferencesService.instance.setOnboardingCompleted(true);
    await PreferencesService.instance.setLegalConsentAccepted(
      true,
      uid: 'owner-uid',
    );
  });

  test('the matrix covers all 20 languages, 3 sizes, light + dark at 1.3x', () {
    expect(AppLocalizations.supportedLocales.length, 20);
    expect(_sizes.length, 3);
    expect(_cases.length, greaterThanOrEqualTo(15));
  });

  for (final c in _cases) {
    for (final size in _sizes) {
      for (final dark in [false, true]) {
        final label =
            '${c.name} @ ${size.width.toInt()}x${size.height.toInt()} ${dark ? 'dark' : 'light'} 1.3x';
        testWidgets(
          '$label: 20 languages, no overflow, primary action visible',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            tester.platformDispatcher.textScaleFactorTestValue = _textScale;
            addTearDown(() {
              tester.view.reset();
              tester.platformDispatcher.clearTextScaleFactorTestValue();
            });

            final failures = <String>[];
            for (final locale in AppLocalizations.supportedLocales) {
              final lang = locale.languageCode;
              final l10n = lookupAppLocalizations(locale);
              final overflows = await _overflows(() async {
                await tester.pumpWidget(_app(c, lang, dark));
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 400));
              });
              failures.addAll(overflows.map((o) => '[$lang] $o'));

              final root = tester.element(find.byType(Navigator).first);
              if (MediaQuery.textScalerOf(root).scale(10) != 10 * _textScale) {
                failures.add('[$lang] text scale was not applied');
              }
              final expected = lang == 'ar'
                  ? TextDirection.rtl
                  : TextDirection.ltr;
              if (Directionality.of(root) != expected) {
                failures.add('[$lang] direction is not $expected');
              }

              if (c.primary != null) {
                final problem = await _primaryProblem(
                  tester,
                  c.primary!(l10n),
                  size,
                  checkLabel:
                      !c.labelIsContent && !_noBundledGlyphs.contains(lang),
                );
                if (problem != null) failures.add('[$lang] $problem');
              }
            }

            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(seconds: 1));
            expect(failures, isEmpty, reason: '$label\n${failures.join('\n')}');
          },
        );
      }
    }
  }
}
