import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/sync_engine/sync_engine.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../budget/domain/trip.dart';
import '../../budget/presentation/controllers/trip_controller.dart';
import '../../budget/presentation/screens/trips_screen.dart';
import '../../budget/presentation/screens/trip_detail_screen.dart';
import '../../budget/presentation/screens/trip_comparison_screen.dart';
import '../../budget/presentation/screens/widgets/add_trip_sheet.dart';
import '../../settings/data/mock_revenuecat_service.dart';
import '../../vault/presentation/controllers/vault_controller.dart';
import '../../vault/presentation/screens/vault_screen.dart';
import '../../checklist/presentation/controllers/checklist_controller.dart';
import '../../checklist/presentation/screens/checklist_screen.dart';
import '../../auth/auth_controller.dart';
import '../../../shared/widgets/app_animations.dart';
import '../../../core/services/app_widget_service.dart';
import '../../../core/services/preferences_service.dart';
import '../../travel_map/presentation/controllers/travel_map_controller.dart';
import '../../travel_map/presentation/screens/travel_map_screen.dart';
import '../../../core/l10n/language_selector_sheet.dart';
import 'widgets/notifications_center_sheet.dart';
import 'widgets/horizontal_currency_converter_card.dart';
import 'widgets/dashboard_customize_sheet.dart';
import 'widgets/dashboard_mini_cards.dart';
import '../../../shared/widgets/quick_actions_sheet.dart';
import '../../../shared/widgets/floating_action_button_location.dart';
import '../../profile/presentation/screens/profile_screen.dart';
import '../../profile/presentation/controllers/profile_controller.dart';

import 'package:packbuddy/features/search/presentation/screens/global_search_screen.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';
import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/features/dashboard/presentation/widgets/luggage_checklist_card.dart';
import 'package:packbuddy/features/dashboard/presentation/widgets/dashboard_trip_cards.dart';
import 'package:packbuddy/features/dashboard/presentation/widgets/dashboard_greeting_bar.dart';

/// The travel map figures the home tab shows (see [ChecklistSummary]).
typedef _MapSummary = ({
  int visitedCount,
  int wishlistCount,
  double worldPercentage,
});

_MapSummary _mapSummary(TravelMapState s) => (
  visitedCount: s.visitedCount,
  wishlistCount: s.wishlistCount,
  worldPercentage: s.worldPercentage,
);

/// Customizable, clean, and elegant Dashboard for PackBuddy with live Riverpod state integration.
///
/// Top: Fixed horizontal greeting banner (Welcome, time-based greeting, live sync, customize trigger).
/// Body: Reorderable sections (Active Trip, Baggage Checklist, Live Currency Converter, Mini Boxes).
/// Graceful fallback: If an item is missing or empty, the lower sections automatically slide up.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with WidgetsBindingObserver {
  final GlobalKey _fabKey = GlobalKey();
  late List<String> _sectionOrder;
  late Set<String> _hiddenSections;

  static final Map<String, DateFormat> _mmmDateFormatCache = {};
  static final Map<String, DateFormat> _ymmmDateFormatCache = {};

  static DateFormat _getCachedMMMd(String lang) {
    return _mmmDateFormatCache.putIfAbsent(lang, () => DateFormat.MMMd(lang));
  }

  static DateFormat _getCachedYMMMd(String lang) {
    return _ymmmDateFormatCache.putIfAbsent(
      lang,
      () => DateFormat.yMMMMd(lang),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _sectionOrder = PreferencesService.instance.getDashboardSectionOrder();
    _hiddenSections = PreferencesService.instance.getDashboardHiddenSections();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAccountRestored();
      _triggerSyncAndRefresh();
    });
  }

  bool _hasUnreadNotifications(List<Trip> trips) {
    final lastRead = PreferencesService.instance.getLastReadNotificationsAt();
    final now = DateTime.now();
    final hasUpcoming = trips.any(
      (t) =>
          !t.isDeleted &&
          t.startDate.isAfter(now.subtract(const Duration(hours: 12))) &&
          t.startDate.difference(now).inDays <= 7,
    );
    if (hasUpcoming && (now.millisecondsSinceEpoch - lastRead) > 43200000) {
      return true;
    }
    final history = PreferencesService.instance.getNotificationHistory();
    if (history.isNotEmpty) {
      try {
        final latest = jsonDecode(history.first) as Map<String, dynamic>;
        final ts = latest['timestamp'] as int? ?? 0;
        if (ts > lastRead) return true;
      } catch (_) {}
    }
    return false;
  }

  void _checkAccountRestored() {
    final authState = ref.read(authControllerProvider);
    if (authState.wasAccountRestoredFromDeletion) {
      ref.read(authControllerProvider.notifier).acknowledgeAccountRestored();
      final l10n = AppLocalizations.of(context);
      if (l10n != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.accountRestoredNotice),
            backgroundColor: AppColors.successPastel,
            duration: const Duration(seconds: 5),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _triggerSyncAndRefresh();
    }
  }

  void _triggerSyncAndRefresh() {
    ref
        .read(syncEngineProvider.notifier)
        .performSync()
        .then((_) {
          if (mounted) {
            ref.read(tripControllerProvider.notifier).loadTrips().then((_) {
              final trips = ref.read(tripControllerProvider).trips;
              final items = ref.read(checklistControllerProvider).items;
              if (trips.isNotEmpty) {
                AppWidgetService.updateWidgetPayload(
                  upcomingTrip: trips.first,
                  items: items,
                );
              }
            });
            ref.read(vaultControllerProvider.notifier).loadDocuments();
            ref.read(checklistControllerProvider.notifier).loadItems();
            ref.read(travelMapControllerProvider.notifier).loadCountries();
          }
        })
        .catchError((_) {});
  }

  String _getTimeBasedGreeting(AppLocalizations l10n, String lang) {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) {
      return l10n.goodMorning;
    } else if (hour >= 12 && hour < 18) {
      return l10n.goodAfternoon;
    } else if (hour >= 18 && hour < 23) {
      return l10n.goodEvening;
    } else {
      return appL10nFor(lang).dashGoodNight;
    }
  }

  static Route<T> _createSmoothRoute<T>(String screenName, Widget page) {
    return PageRouteBuilder<T>(
      settings: RouteSettings(name: screenName),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curvedAnimation = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curvedAnimation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.04, 0),
              end: Offset.zero,
            ).animate(curvedAnimation),
            child: child,
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
    );
  }

  void _openCustomizeSheet() {
    DashboardCustomizeSheet.show(
      context,
      currentOrder: _sectionOrder,
      hiddenSections: _hiddenSections,
      onOrderChanged: (newOrder) async {
        setState(() => _sectionOrder = newOrder);
        await PreferencesService.instance.setDashboardSectionOrder(newOrder);
      },
      onHiddenChanged: (newHidden) async {
        setState(() => _hiddenSections = newHidden);
        await PreferencesService.instance.setDashboardHiddenSections(newHidden);
      },
      onResetToDefault: () async {
        await PreferencesService.instance.resetDashboardCustomization();
        setState(() {
          _sectionOrder = PreferencesService.instance
              .getDashboardSectionOrder();
          _hiddenSections = PreferencesService.instance
              .getDashboardHiddenSections();
        });
      },
    );
  }

  bool _isMiniCard(String id) {
    return id == 'mini_travel_map' ||
        id == 'mini_vault' ||
        id == 'mini_all_trips' ||
        id == 'mini_trip_comparison';
  }

  Trip? _findFeaturedTrip(List<Trip> trips, DateTime now, DateTime today) {
    if (trips.isEmpty) return null;

    // 1. Ongoing trip
    final ongoingTrips = trips.where((t) {
      final start = DateTime(
        t.startDate.year,
        t.startDate.month,
        t.startDate.day,
      );
      final end = DateTime(
        t.endDate.year,
        t.endDate.month,
        t.endDate.day,
        23,
        59,
        59,
      );
      return now.isAfter(start) && now.isBefore(end);
    }).toList();

    if (ongoingTrips.isNotEmpty) {
      return ongoingTrips.first;
    }

    // 2. Upcoming trips in future (startDate >= today)
    final futureTrips = trips.where((t) {
      final start = DateTime(
        t.startDate.year,
        t.startDate.month,
        t.startDate.day,
      );
      return start.isAfter(today) || start.isAtSameMomentAs(today);
    }).toList()..sort((a, b) => a.startDate.compareTo(b.startDate));

    if (futureTrips.isNotEmpty) {
      return futureTrips.first;
    }

    // 3. Fallback: most recently completed trip
    final pastTrips = List<Trip>.from(trips)
      ..sort((a, b) => b.endDate.compareTo(a.endDate));
    return pastTrips.first;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentLocale = ref.watch(localeProvider);
    final lang = currentLocale.languageCode;
    // Select only what the home tab shows: it stays mounted behind the other tabs, so any other
    // change (a checklist search, a map filter, vault lock state…) used to rebuild all of it.
    final syncStatus = ref.watch(syncEngineProvider.select((s) => s.status));
    final trips = ref.watch(tripControllerProvider.select((s) => s.trips));
    final docCount = ref.watch(
      vaultControllerProvider.select((s) => s.documents.length),
    );
    final checklistState = ref.watch(
      checklistControllerProvider.select(checklistSummary),
    );
    final isPro = ref.watch(proSubscriptionProvider.select((s) => s.isPro));
    final travelMapState = ref.watch(
      travelMapControllerProvider.select(_mapSummary),
    );
    final displayName = ref.watch(
      authControllerProvider.select((s) => s.user?.displayName),
    );
    final photoUrl = ref.watch(
      profileControllerProvider.select((s) => s.profile?.photoUrl),
    );
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dateFormat = _getCachedMMMd(lang);

    // Sync Badge Styling with concise banner labels
    String syncLabel;
    IconData syncIcon;
    Color syncBgColor;
    Color syncTextColor;

    switch (syncStatus) {
      case SyncStatus.syncing:
        syncLabel = appL10nFor(lang).dashSyncStatusBanner('syncing');
        syncIcon = AppIcons.refresh;
        syncBgColor = AppColors.infoPastel.withValues(alpha: 0.15);
        syncTextColor = AppColors.infoPastel;
        break;
      case SyncStatus.upToDate:
        syncLabel = appL10nFor(lang).dashSyncStatusBanner('upToDate');
        syncIcon = AppIcons.cloudDone;
        syncBgColor = AppColors.successPastel.withValues(alpha: 0.15);
        syncTextColor = AppColors.successPastel;
        break;
      case SyncStatus.failed:
        syncLabel = appL10nFor(lang).dashSyncStatusBanner('failed');
        syncIcon = AppIcons.cloudOff;
        syncBgColor = AppColors.errorPastel.withValues(alpha: 0.15);
        syncTextColor = AppColors.errorPastel;
        break;
      case SyncStatus.noInternet:
        syncLabel = appL10nFor(lang).dashSyncStatusBanner('noInternet');
        syncIcon = AppIcons.cloudOff;
        syncBgColor = theme.colorScheme.secondaryContainer.withValues(
          alpha: 0.7,
        );
        syncTextColor = theme.colorScheme.secondary;
        break;
      case SyncStatus.idle:
        syncLabel = appL10nFor(lang).dashSyncStatusBanner('idle');
        syncIcon = AppIcons.cloudSync;
        syncBgColor = theme.colorScheme.primaryContainer.withValues(alpha: 0.7);
        syncTextColor = theme.colorScheme.primary;
        break;
    }

    final tripCount = trips.length;

    // Active / Upcoming Trip Resolution
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final upcomingTrip = _findFeaturedTrip(trips, now, today);

    String featuredTripBadge = l10n.upcomingRoute.toUpperCase();
    if (upcomingTrip != null) {
      final start = DateTime(
        upcomingTrip.startDate.year,
        upcomingTrip.startDate.month,
        upcomingTrip.startDate.day,
      );
      final end = DateTime(
        upcomingTrip.endDate.year,
        upcomingTrip.endDate.month,
        upcomingTrip.endDate.day,
        23,
        59,
        59,
      );
      if (now.isAfter(start) && now.isBefore(end)) {
        featuredTripBadge = l10n.ongoingTrip.toUpperCase();
      } else if (today.isAfter(end)) {
        featuredTripBadge = l10n.lastTrip.toUpperCase();
      }
    }

    final checklistCompletionRatio = checklistState.completionRatio;
    final checklistStatusColor =
        checklistCompletionRatio >= 1.0 && checklistState.totalCount > 0
        ? AppColors.successPastel
        : theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        centerTitle: false,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const AppLogo.transparent(size: 28),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                l10n.appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  fontSize: 22,
                ),
              ),
            ),
            if (isPro) ...[
              const SizedBox(width: 8),
              AppPulse(
                minScale: 0.94,
                maxScale: 1.05,
                duration: const Duration(milliseconds: 1600),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                    ),
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: const Text(
                    'PRO',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          // Notification Bell
          IconButton(
            icon: Stack(
              alignment: AlignmentDirectional.topEnd,
              children: [
                const Icon(AppIcons.notification, size: 20),
                if (_hasUnreadNotifications(trips))
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsetsDirectional.only(top: 1, end: 1),
                    decoration: const BoxDecoration(
                      color: AppColors.errorPastel,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: l10n.notifications,
            onPressed: () async {
              AppHaptics.light();
              await NotificationsCenterSheet.show(context);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(width: 4),

          // Language Switcher Pill
          BouncyPressable(
            scaleFactor: 0.95,
            onTap: () {
              AppHaptics.light();
              showLanguageSelectorSheet(context, ref, currentLocale);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.surfaceRaisedDark
                    : AppColors.surfaceRaisedLight,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: isDark
                      ? AppColors.borderSubtleDark
                      : AppColors.borderSubtleLight,
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    L10n.getLanguageFlag(currentLocale.languageCode),
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    currentLocale.languageCode.toUpperCase(),
                    style: AppTypography.mono(
                      fontWeight: FontWeight.w700,
                      fontSize: 10,
                      tabularFigures: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: _fabKey,
        heroTag: null,
        elevation: 3,
        backgroundColor: AppColors.brandAccent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        onPressed: () {
          AppHaptics.light();
          QuickActionsSheet.showForDashboard(
            context,
            ref: ref,
            activeTrip: upcomingTrip,
            fabKey: _fabKey,
          );
        },
        child: const Icon(AppIcons.add, size: 24),
      ),
      floatingActionButtonLocation: kFloatingActionButtonAboveFloatingBar,
      body: SafeArea(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            fabAwareScrollBottomPadding(context),
          ),
          children: [
            // =========================================================================
            // 1. FIXED TOP: Horizontal Greeting & Live Sync Header Bar
            // =========================================================================
            DashboardGreetingBar(
              greeting: _getTimeBasedGreeting(l10n, lang),
              userName: displayName,
              photoUrl: photoUrl,
              subtitle: _getCachedYMMMd(lang).format(now),
              onProfileTap: () {
                Navigator.of(context).push(
                  _createSmoothRoute(
                    AppScreens.profile,
                    const ProfileScreen(
                      avatarHeroTag: 'dashboard-profile-avatar',
                    ),
                  ),
                );
              },
              onSearchTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(
                      name: AppScreens.globalSearch,
                    ),
                    builder: (_) => const GlobalSearchScreen(),
                  ),
                );
              },
              syncLabel: syncLabel,
              syncIcon: syncIcon,
              syncBgColor: syncBgColor,
              syncTextColor: syncTextColor,
              isSyncing: syncStatus == SyncStatus.syncing,
              onSyncTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                messenger.clearSnackBars();
                final notifier = ref.read(syncEngineProvider.notifier);
                await notifier.forceSync();
                if (!mounted) return;
                final sync = ref.read(syncEngineProvider);
                if (sync.status == SyncStatus.upToDate) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(
                            AppIcons.checkCircle,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(l10n.syncUpToDate),
                        ],
                      ),
                      backgroundColor: AppColors.successPastel,
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                } else if (sync.status == SyncStatus.failed) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(
                            AppIcons.error,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              sync.errorMessage != null &&
                                      sync.errorMessage!.isNotEmpty
                                  ? '${l10n.syncFailed}: ${sync.errorMessage}'
                                  : l10n.syncFailed,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: AppColors.errorPastel,
                      behavior: SnackBarBehavior.floating,
                      action: SnackBarAction(
                        label: l10n.syncNow,
                        textColor: Colors.white,
                        onPressed: () => notifier.forceSync(),
                      ),
                      duration: const Duration(seconds: 4),
                    ),
                  );
                }
              },
              onCustomizeTap: _openCustomizeSheet,
            ),
            const SizedBox(height: AppSpacing.md),

            // =========================================================================
            // 2+. REORDERABLE SECTIONS (With graceful fallback sliding)
            // =========================================================================
            ..._buildDynamicSections(
              order: _sectionOrder,
              hidden: _hiddenSections,
              upcomingTrip: upcomingTrip,
              featuredTripBadge: featuredTripBadge,
              trips: trips,
              checklistState: checklistState,
              checklistCompletionRatio: checklistCompletionRatio,
              checklistStatusColor: checklistStatusColor,
              travelMapState: travelMapState,
              docCount: docCount,
              tripCount: tripCount,
              dateFormat: dateFormat,
              theme: theme,
              isDark: isDark,
              l10n: l10n,
            ),
          ],
        ),
      ),
    );
  }

  /// Evaluates user order, filters hidden/empty sections, and pairs consecutive mini cards
  List<Widget> _buildDynamicSections({
    required List<String> order,
    required Set<String> hidden,
    required Trip? upcomingTrip,
    required String featuredTripBadge,
    required List<Trip> trips,
    required ChecklistSummary checklistState,
    required double checklistCompletionRatio,
    required Color checklistStatusColor,
    required _MapSummary travelMapState,
    required int docCount,
    required int tripCount,
    required DateFormat dateFormat,
    required ThemeData theme,
    required bool isDark,
    required AppLocalizations l10n,
  }) {
    // 1. Identify which sections are eligible to display
    final List<String> activeIds = [];

    for (final id in order) {
      if (hidden.contains(id)) continue;
      // Retain active_trip so if upcomingTrip == null, the empty state hero card renders
      activeIds.add(id);
    }

    final List<Widget> widgets = [];
    int i = 0;

    while (i < activeIds.length) {
      final currentId = activeIds[i];

      if (_isMiniCard(currentId)) {
        // Check if next is also a mini card -> pair them side by side in a 2-column Row
        if (i + 1 < activeIds.length && _isMiniCard(activeIds[i + 1])) {
          final nextId = activeIds[i + 1];
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _renderSectionById(
                        id: currentId,
                        isMini: true,
                        upcomingTrip: upcomingTrip,
                        featuredTripBadge: featuredTripBadge,
                        trips: trips,
                        checklistState: checklistState,
                        checklistCompletionRatio: checklistCompletionRatio,
                        checklistStatusColor: checklistStatusColor,
                        travelMapState: travelMapState,
                        docCount: docCount,
                        tripCount: tripCount,
                        dateFormat: dateFormat,
                        theme: theme,
                        isDark: isDark,
                        l10n: l10n,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _renderSectionById(
                        id: nextId,
                        isMini: true,
                        upcomingTrip: upcomingTrip,
                        featuredTripBadge: featuredTripBadge,
                        trips: trips,
                        checklistState: checklistState,
                        checklistCompletionRatio: checklistCompletionRatio,
                        checklistStatusColor: checklistStatusColor,
                        travelMapState: travelMapState,
                        docCount: docCount,
                        tripCount: tripCount,
                        dateFormat: dateFormat,
                        theme: theme,
                        isDark: isDark,
                        l10n: l10n,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          i += 2;
        } else {
          // Single standalone mini card
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _renderSectionById(
                id: currentId,
                isMini: false,
                upcomingTrip: upcomingTrip,
                featuredTripBadge: featuredTripBadge,
                trips: trips,
                checklistState: checklistState,
                checklistCompletionRatio: checklistCompletionRatio,
                checklistStatusColor: checklistStatusColor,
                travelMapState: travelMapState,
                docCount: docCount,
                tripCount: tripCount,
                dateFormat: dateFormat,
                theme: theme,
                isDark: isDark,
                l10n: l10n,
              ),
            ),
          );
          i += 1;
        }
      } else {
        // Full width section (Active Trip, Luggage Checklist, Live Currency Converter)
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: _renderSectionById(
              id: currentId,
              isMini: false,
              upcomingTrip: upcomingTrip,
              featuredTripBadge: featuredTripBadge,
              trips: trips,
              checklistState: checklistState,
              checklistCompletionRatio: checklistCompletionRatio,
              checklistStatusColor: checklistStatusColor,
              travelMapState: travelMapState,
              docCount: docCount,
              tripCount: tripCount,
              dateFormat: dateFormat,
              theme: theme,
              isDark: isDark,
              l10n: l10n,
            ),
          ),
        );
        i += 1;
      }
    }

    return [
      for (int idx = 0; idx < widgets.length; idx++)
        AppFadeSlide.staggered(
          key: ValueKey('dash_staggered_$idx'),
          index: idx,
          baseDelay: const Duration(milliseconds: 35),
          slideOffset: 12.0,
          child: widgets[idx],
        ),
    ];
  }

  Widget _renderSectionById({
    required String id,
    required bool isMini,
    required Trip? upcomingTrip,
    required String featuredTripBadge,
    required List<Trip> trips,
    required ChecklistSummary checklistState,
    required double checklistCompletionRatio,
    required Color checklistStatusColor,
    required _MapSummary travelMapState,
    required int docCount,
    required int tripCount,
    required DateFormat dateFormat,
    required ThemeData theme,
    required bool isDark,
    required AppLocalizations l10n,
  }) {
    switch (id) {
      case 'active_trip':
        if (upcomingTrip == null) {
          return EmptyTripHeroCard(
            onAddTrip: () {
              AddTripSheet.show(context);
            },
          );
        }
        return UpcomingTripHighlightCard(
          trip: upcomingTrip,
          badgeText: featuredTripBadge,
          dateFormat: dateFormat,
          allTrips: trips,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                settings: const RouteSettings(name: AppScreens.tripDetail),
                builder: (_) => TripDetailScreen(trip: upcomingTrip),
              ),
            );
          },
        );

      case 'luggage_checklist':
        return LuggageChecklistCard(
          checklistState: checklistState,
          checklistCompletionRatio: checklistCompletionRatio,
          checklistStatusColor: checklistStatusColor,
          isDark: isDark,
          l10n: l10n,
          onTap: () {
            Navigator.of(context).push(
              _createSmoothRoute(
                AppScreens.packingList,
                const ChecklistScreen(isTabMode: false),
              ),
            );
          },
        );

      case 'currency_converter':
        return const HorizontalCurrencyConverterCard();

      case 'mini_travel_map':
        return DashboardMiniTravelMap(
          visitedCountriesCount: travelMapState.visitedCount,
          wishlistCount: travelMapState.wishlistCount,
          worldPercentage: travelMapState.worldPercentage,
          isFullWidth: !isMini,
          onTap: () {
            Navigator.of(context).push(
              _createSmoothRoute(
                AppScreens.map,
                const TravelMapScreen(isTabMode: false),
              ),
            );
          },
        );

      case 'mini_vault':
        return DashboardMiniVault(
          docCount: docCount,
          isFullWidth: !isMini,
          onTap: () {
            Navigator.of(context).push(
              _createSmoothRoute(
                AppScreens.vault,
                const VaultScreen(isTabMode: false),
              ),
            );
          },
        );

      case 'mini_all_trips':
        return DashboardMiniAllTrips(
          tripCount: tripCount,
          isFullWidth: !isMini,
          onTap: () {
            Navigator.of(
              context,
            ).push(_createSmoothRoute(AppScreens.trips, const TripsScreen()));
          },
        );

      case 'mini_trip_comparison':
        return DashboardMiniTripComparison(
          isFullWidth: !isMini,
          onTap: () {
            Navigator.of(context).push(
              _createSmoothRoute(
                AppScreens.tripComparison,
                const TripComparisonScreen(),
              ),
            );
          },
        );

      default:
        return const SizedBox.shrink();
    }
  }
}
