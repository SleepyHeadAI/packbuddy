import 'dart:async';

import 'package:flutter/material.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/vault_cloud_quota_banner.dart';
import 'package:packbuddy/shared/widgets/app_skeleton.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_icons.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:packbuddy/core/theme/app_typography.dart';
import 'package:packbuddy/shared/widgets/app_button.dart';
import 'package:packbuddy/shared/widgets/app_animations.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';

import '../controllers/vault_controller.dart';
import '../../domain/document.dart';

import 'package:packbuddy/features/budget/domain/trip.dart';

import 'widgets/add_document_sheet.dart';
import 'widgets/vault_lock_view.dart';
import 'widgets/vault_document_card.dart';
import 'widgets/vault_hero_cards.dart';

import 'package:packbuddy/features/dashboard/presentation/navigation_provider.dart';
import 'package:packbuddy/core/services/biometric_service.dart';
import 'package:packbuddy/core/services/vault_pin_service.dart';

import 'package:packbuddy/shared/widgets/quick_actions_sheet.dart';
import 'package:packbuddy/shared/widgets/replay_privacy_guard.dart';
import 'package:packbuddy/shared/widgets/floating_action_button_location.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/private_photos_pin_sheet.dart';
import 'package:packbuddy/features/vault/presentation/screens/widgets/vault_document_actions.dart';

/// Redesigned Document Vault screen with pinned passport hero slot, trip filters, and format-specific windows
class VaultScreen extends ConsumerStatefulWidget {
  final String? initialTripId;
  final bool isTabMode;

  const VaultScreen({super.key, this.initialTripId, this.isTabMode = false});

  static String getCategoryLabel(String cat, AppLocalizations l10n) {
    switch (cat.toLowerCase()) {
      case 'passport':
      case 'pasaport':
      case 'id & passport':
      case 'kimlik & pasaport':
        return l10n.idAndPassport;
      case 'ticket':
      case 'bilet':
      case 'tickets':
      case 'biletler':
        return l10n.tickets;
      case 'booking':
      case 'rezervasyon':
      case 'hotel booking':
      case 'otel rezervasyonu':
      case 'konaklama':
      case 'accommodation':
        return l10n.accommodation;
      case 'health':
      case 'sağlık':
      case 'insurance':
      case 'sigorta':
      case 'health & insurance':
      case 'sağlık & sigorta':
        return l10n.healthAndInsurance;
      case 'privatephotos':
      case 'private photos':
      case 'özel resimler':
      case 'özel resim':
      case 'özel fotoğraflar':
      case 'özel':
        return l10n.privatePhotos;
      case 'other':
      case 'diğer':
      case 'other documents':
      case 'diğer belgeler':
        return l10n.otherDocuments;
      default:
        return cat;
    }
  }

  @override
  ConsumerState<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends ConsumerState<VaultScreen>
    with WidgetsBindingObserver {
  final GlobalKey _fabKey = GlobalKey();
  String? _selectedTripFilter; // null = all, or trip.id
  String? _selectedCategoryFilter; // null = all, or category name
  String?
  _selectedSubCategoryFilter; // null = all, or subcategory name for Biletler
  bool _isPrivatePhotosUnlocked = false;

  bool _isPrivate(Document d) => d.isPrivate;

  bool get _isTabActive {
    if (!widget.isTabMode) return true;
    return ref.watch(mainNavigationIndexProvider) == 3;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedTripFilter = widget.initialTripId;

    // Enforce biometric/PIN authentication when vault tab is opened
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!widget.isTabMode || ref.read(mainNavigationIndexProvider) == 3) {
        final vaultState = ref.read(vaultControllerProvider);
        if (vaultState.hasPin && !vaultState.isLocked) {
          ref.read(vaultControllerProvider.notifier).lockVault();
        }
      }
    });
  }

  @override
  void deactivate() {
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    _isPrivatePhotosUnlocked = false;
    if (_selectedCategoryFilter == 'Özel Resimler') {
      _selectedCategoryFilter = null;
    }
    // Lock vault when screen is deactivated / popped (deferred to avoid mutating during element deactivation)
    Future.microtask(() {
      try {
        final vaultState = ref.read(vaultControllerProvider);
        if (vaultState.hasPin && !vaultState.isLocked) {
          ref.read(vaultControllerProvider.notifier).lockVault();
        }
      } catch (_) {}
    });
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    // If system biometric prompt is actively presented, Android transitions to inactive.
    // We MUST NOT lock the vault or abort private safe while the biometric prompt is visible!
    if (BiometricService.instance.isAuthenticating) {
      return;
    }

    if (lifecycleState == AppLifecycleState.paused ||
        lifecycleState == AppLifecycleState.hidden) {
      // Immediately lock vault whenever app is backgrounded or minimized
      _isPrivatePhotosUnlocked = false;
      if (_selectedCategoryFilter == 'Özel Resimler') {
        _selectedCategoryFilter = null;
      }
      final vaultState = ref.read(vaultControllerProvider);
      if (vaultState.hasPin && !vaultState.isLocked) {
        ref.read(vaultControllerProvider.notifier).lockVault();
      }
    }
  }

  Color _getCategoryColor(String category, {bool isDark = false}) {
    final cat = category.toLowerCase();
    if (cat.contains('özel') || cat.contains('private')) {
      return isDark
          ? const Color(0xFFFB7185)
          : AppColors.errorPastel; // Rose / Crimson
    } else if (cat.contains('pasaport') ||
        cat.contains('passport') ||
        cat.contains('kimlik') ||
        cat.contains('vize')) {
      return AppColors.brandAccent; // Terracotta / Identity
    } else if (cat.contains('bilet') ||
        cat.contains('ticket') ||
        cat.contains('transit')) {
      return isDark
          ? const Color(0xFF60A5FA)
          : const Color(0xFF2563EB); // Slate Blue
    } else if (cat.contains('konaklama') ||
        cat.contains('booking') ||
        cat.contains('rezervasyon') ||
        cat.contains('hotel')) {
      return AppColors.successPastel; // Alpine Pine Emerald
    } else if (cat.contains('sağlık') ||
        cat.contains('sigorta') ||
        cat.contains('insurance')) {
      return isDark
          ? const Color(0xFFF87171)
          : const Color(0xFFDC2626); // Muted Crimson
    } else {
      return isDark
          ? const Color(0xFF94A3B8)
          : const Color(0xFF64748B); // Slate Cool Grey
    }
  }

  IconData _getCategoryIcon(String category, [String? subCategory]) {
    if (subCategory != null) {
      final sub = subCategory.toLowerCase();
      if (sub.contains('uçak') || sub.contains('flight')) {
        return AppIcons.flight;
      }
      if (sub.contains('otobüs') || sub.contains('bus')) return AppIcons.bus;
      if (sub.contains('gemi') ||
          sub.contains('feribot') ||
          sub.contains('ferry') ||
          sub.contains('boat')) {
        return AppIcons.boat;
      }
      if (sub.contains('tren') || sub.contains('train')) return AppIcons.train;
    }
    final cat = category.toLowerCase();
    if (cat.contains('özel') || cat.contains('private')) {
      return AppIcons.lock;
    } else if (cat.contains('pasaport') ||
        cat.contains('passport') ||
        cat.contains('kimlik') ||
        cat.contains('vize')) {
      return AppIcons.passport;
    } else if (cat.contains('bilet') ||
        cat.contains('ticket') ||
        cat.contains('transit')) {
      return AppIcons.ticket;
    } else if (cat.contains('konaklama') ||
        cat.contains('booking') ||
        cat.contains('hotel') ||
        cat.contains('rezervasyon')) {
      return AppIcons.hotel;
    } else if (cat.contains('sağlık') ||
        cat.contains('sigorta') ||
        cat.contains('insurance')) {
      return AppIcons.shield;
    } else {
      return AppIcons.document;
    }
  }

  bool _matchesCategory(Document doc, String? categoryFilter) {
    final isDocPrivate = _isPrivate(doc);
    if (categoryFilter == null) {
      // Main Safe Page: strictly hide all private photos from the default view
      return !isDocPrivate;
    }
    if (categoryFilter == 'Özel Resimler') {
      return isDocPrivate;
    }
    // Any other category: strictly hide private photos
    if (isDocPrivate) return false;

    final cat = doc.category.toLowerCase();
    switch (categoryFilter) {
      case 'Biletler':
        return cat == 'biletler' ||
            cat == 'bilet' ||
            cat == 'ticket' ||
            cat == 'transit' ||
            cat == 'boarding pass';
      case 'Konaklama':
        return cat == 'konaklama' ||
            cat == 'booking' ||
            cat == 'rezervasyon' ||
            cat == 'hotel' ||
            cat == 'otel';
      case 'Kimlik & Pasaport':
        return cat == 'kimlik & pasaport' ||
            cat == 'pasaport' ||
            cat == 'passport' ||
            cat == 'vize' ||
            cat == 'visa' ||
            cat == 'vize & kimlik';
      case 'Sağlık & Sigorta':
        return cat == 'sağlık & sigorta' ||
            cat == 'sigorta' ||
            cat == 'insurance' ||
            cat == 'sağlık';
      case 'Diğer Belgeler':
        return cat == 'diğer belgeler' || cat == 'diğer' || cat == 'other';
      default:
        return cat == categoryFilter.toLowerCase();
    }
  }

  String _normalizeSubCategoryKey(String key) {
    final k = key.toLowerCase();
    if (k.contains('uçak') ||
        k.contains('flight') ||
        k.contains('flughafen') ||
        k.contains('avion')) {
      return 'flightTicket';
    }
    if (k.contains('otobüs') || k.contains('bus')) {
      return 'busTicket';
    }
    if (k.contains('gemi') ||
        k.contains('feribot') ||
        k.contains('ferry') ||
        k.contains('boat') ||
        k.contains('bateau')) {
      return 'ferryTicket';
    }
    if (k.contains('tren') || k.contains('train') || k.contains('bahn')) {
      return 'trainTicket';
    }
    return key;
  }

  bool _matchesSubCategory(Document doc, String? subCatFilter) {
    if (subCatFilter == null) return true;
    if (doc.subCategory == null) return false;
    final docNorm = _normalizeSubCategoryKey(doc.subCategory!);
    final filterNorm = _normalizeSubCategoryKey(subCatFilter);
    return docNorm.toLowerCase() == filterNorm.toLowerCase();
  }

  /// Create-PIN dialog. Loads the account's hashed PIN first so a not-yet-loaded cache can never
  /// let "create" silently replace an existing PIN.
  Future<void> _showSetPinDialog() async {
    try {
      await VaultPinService.instance.ensureLoaded();
    } catch (_) {}
    if (!mounted) return;
    if (VaultPinService.instance.hasPin()) {
      ref.read(vaultControllerProvider.notifier).refreshSecurityState();
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final pinController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        backgroundColor: isDark
            ? AppColors.surfaceRaisedDark
            : AppColors.surfaceRaisedLight,
        title: Text(
          l10n.setVaultPin,
          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.setPinDescription,
              style: AppTypography.bodyMedium.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: pinController,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              autofocus: true,
              style: AppTypography.mono(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                tabularFigures: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.fourDigitPin,
                prefixIcon: const Icon(Icons.pin_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
            ),
          ],
        ),
        actions: [
          AppButton.outline(
            label: l10n.cancel,
            size: AppButtonSize.medium,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          const SizedBox(width: 8),
          AppButton.primary(
            label: l10n.saveAndOpen,
            size: AppButtonSize.medium,
            onPressed: () async {
              final pin = pinController.text.trim();
              if (pin.length == 4) {
                await ref.read(vaultControllerProvider.notifier).setPin(pin);
                if (await BiometricService.instance.isBiometricsAvailable()) {
                  await ref
                      .read(vaultControllerProvider.notifier)
                      .setBiometricEnabled(true);
                }
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                }
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(l10n.pinProtectionActive)),
                        ],
                      ),
                      backgroundColor: AppColors.successPastel,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _unlockPrivatePhotos() async {
    final vaultState = ref.read(vaultControllerProvider);
    final l10n = AppLocalizations.of(context)!;

    if (!vaultState.hasPin) {
      _showSetPinForPrivatePhotosPrompt();
      return;
    }

    final biometricsAvailable = await BiometricService.instance
        .isBiometricsAvailable();
    if (biometricsAvailable && vaultState.isBiometricEnabled) {
      final authenticated = await BiometricService.instance.authenticate(
        localizedReason: l10n.privatePhotosReason,
      );
      if (authenticated && mounted) {
        setState(() {
          _isPrivatePhotosUnlocked = true;
          _selectedCategoryFilter = 'Özel Resimler';
          _selectedSubCategoryFilter = null;
        });
        return;
      }
    }

    if (mounted) {
      _showVerifyPinSheetForPrivatePhotos();
    }
  }

  void _showSetPinForPrivatePhotosPrompt() {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        backgroundColor: isDark
            ? AppColors.surfaceRaisedDark
            : AppColors.surfaceRaisedLight,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.errorPastel.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_rounded,
                color: AppColors.errorPastel,
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.privatePhotos,
              style: AppTypography.titleLarge.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: Text(
          l10n.setPinFirstForPrivatePhotos,
          style: AppTypography.bodyMedium.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          AppButton.outline(
            label: l10n.cancel,
            size: AppButtonSize.medium,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          const SizedBox(width: 8),
          AppButton.primary(
            label: l10n.setup,
            size: AppButtonSize.medium,
            onPressed: () {
              Navigator.of(ctx).pop();
              _showSetPinDialog();
            },
          ),
        ],
      ),
    );
  }

  void _showVerifyPinSheetForPrivatePhotos() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PrivatePhotosPinSheet(
        onSuccess: () {
          if (mounted) {
            setState(() {
              _isPrivatePhotosUnlocked = true;
              _selectedCategoryFilter = 'Özel Resimler';
              _selectedSubCategoryFilter = null;
            });
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final vaultState = ref.watch(vaultControllerProvider);
    final tripState = ref.watch(tripControllerProvider);
    final dateFormat = DateFormat.yMMMd(
      Localizations.localeOf(context).languageCode,
    );

    // Listen for error messages cleanly
    ref.listen<VaultState>(vaultControllerProvider, (previous, next) {
      if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(next.errorMessage!)),
              ],
            ),
            backgroundColor: AppColors.errorPastel,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    });

    // Enforce biometric/PIN re-auth whenever user leaves or returns to Vault tab
    ref.listen<int>(mainNavigationIndexProvider, (previous, next) {
      if (previous == 3 && next != 3) {
        // Leaving Vault tab -> lock immediately and relock private photos
        _isPrivatePhotosUnlocked = false;
        if (_selectedCategoryFilter == 'Özel Resimler') {
          Future.microtask(() {
            if (mounted) setState(() => _selectedCategoryFilter = null);
          });
        }
        ref.read(vaultControllerProvider.notifier).lockVault();
      } else if (next == 3 && previous != 3) {
        // Entering Vault tab -> lock to enforce re-auth
        _isPrivatePhotosUnlocked = false;
        if (_selectedCategoryFilter == 'Özel Resimler') {
          Future.microtask(() {
            if (mounted) setState(() => _selectedCategoryFilter = null);
          });
        }
        ref.read(vaultControllerProvider.notifier).lockVault();
      }
    });

    final publicDocsCount = vaultState.documents
        .where((d) => !_isPrivate(d))
        .length;
    final privateDocsCount = vaultState.documents
        .where((d) => _isPrivate(d))
        .length;

    // Find the latest uploaded passport document if any (must NOT be a private photo)
    final passportDoc = vaultState.documents.cast<Document?>().firstWhere(
      (d) =>
          d != null &&
          !_isPrivate(d) &&
          (d.category.toLowerCase() == 'passport' ||
              d.category.toLowerCase() == 'pasaport' ||
              d.category.toLowerCase() == 'kimlik & pasaport' ||
              d.category.toLowerCase() == 'id & passport'),
      orElse: () => null,
    );

    // Filter documents based on trip selection, category, and subcategory
    final filteredDocuments = vaultState.documents.where((d) {
      if (_selectedTripFilter != null && d.tripId != _selectedTripFilter) {
        return false;
      }
      if (!_matchesCategory(d, _selectedCategoryFilter)) return false;
      if (_selectedCategoryFilter == 'Biletler' &&
          !_matchesSubCategory(d, _selectedSubCategoryFilter)) {
        return false;
      }
      return true;
    }).toList();

    // If hosted inside navigation shell and not the active tab, render a lightweight shell
    // to strictly prevent background biometric prompts and unnecessary heavy renders
    if (!_isTabActive) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final vaultView = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_selectedCategoryFilter == 'Özel Resimler') {
          setState(() {
            _selectedCategoryFilter = null;
            _isPrivatePhotosUnlocked = false;
          });
          return;
        }
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          ref.read(mainNavigationIndexProvider.notifier).state = 0;
        }
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          titleSpacing: 16,
          title: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!widget.isTabMode)
                  Hero(
                    tag: 'vault-hero-badge',
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      margin: const EdgeInsetsDirectional.only(end: 8),
                      decoration: BoxDecoration(
                        color: AppColors.brandAccent.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        AppIcons.shield,
                        color: AppColors.brandAccent,
                        size: 18,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(6),
                    margin: const EdgeInsetsDirectional.only(end: 8),
                    decoration: BoxDecoration(
                      color: AppColors.brandAccent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      AppIcons.shield,
                      color: AppColors.brandAccent,
                      size: 18,
                    ),
                  ),
                if (!widget.isTabMode)
                  Hero(
                    tag: 'vault-hero-title',
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(
                        l10n.vault,
                        style:
                            theme.appBarTheme.titleTextStyle ??
                            theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  )
                else
                  Material(
                    type: MaterialType.transparency,
                    child: Text(
                      l10n.vault,
                      style:
                          theme.appBarTheme.titleTextStyle ??
                          theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            if (!vaultState.hasPin)
              IconButton(
                icon: const Icon(AppIcons.shield),
                tooltip: l10n.setVaultPin,
                onPressed: _showSetPinDialog,
              ),
            if (vaultState.hasPin && !vaultState.isLocked)
              IconButton(
                icon: const Icon(AppIcons.lockOpen),
                tooltip: l10n.lockVault,
                onPressed: () {
                  ref.read(vaultControllerProvider.notifier).lockVault();
                },
              ),
            if (vaultState.isLocked)
              const Padding(
                padding: EdgeInsetsDirectional.only(end: 16),
                child: Icon(AppIcons.lock, size: 20),
              ),
          ],
        ),
        floatingActionButton: (vaultState.isLocked || filteredDocuments.isEmpty)
            ? null
            : FloatingActionButton(
                key: _fabKey,
                heroTag: null,
                onPressed: () => QuickActionsSheet.showForVault(
                  context,
                  selectedTripId: _selectedTripFilter,
                  selectedCategory: _selectedCategoryFilter,
                  fabKey: _fabKey,
                  fabColor: _selectedCategoryFilter == 'Özel Resimler'
                      ? AppColors.errorPastel
                      : AppColors.brandAccent,
                  fabIconColor: Colors.white,
                ),
                backgroundColor: _selectedCategoryFilter == 'Özel Resimler'
                    ? AppColors.errorPastel
                    : AppColors.brandAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                elevation: 3,
                child: const Icon(AppIcons.add, size: 24),
              ),
        floatingActionButtonLocation: widget.isTabMode
            ? kFloatingActionButtonAboveFloatingBar
            : FloatingActionButtonLocation.endFloat,
        body: AppStateSwitcher(
          stateKey: vaultState.isLocked
              ? 'locked'
              : (vaultState.isLoading ? 'loading' : 'content'),
          child: vaultState.isLocked
              ? VaultLockView(isTabMode: widget.isTabMode)
              : vaultState.isLoading
              ? const AppSkeletonList()
              : CustomScrollView(
                  scrollCacheExtent: const ScrollCacheExtent.pixels(600.0),
                  slivers: [
                    // Cloud quota warning band (collapses when quota is fine)
                    const SliverToBoxAdapter(child: VaultCloudQuotaBanner()),
                    // Top Hero Row: Quick Vault Card (Left) & Pinned Passport Window (Right)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: 20,
                          right: 20,
                          top: 12,
                          bottom: 12,
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Left: Özel Kasa (Private Safe) Gateway Card
                              Expanded(
                                flex: 1,
                                child: PrivateSafeGatewayCard(
                                  isSelected:
                                      _selectedCategoryFilter ==
                                      'Özel Resimler',
                                  isUnlocked: _isPrivatePhotosUnlocked,
                                  privateDocsCount: privateDocsCount,
                                  onTap: () {
                                    if (_selectedCategoryFilter ==
                                        'Özel Resimler') {
                                      setState(() {
                                        _selectedCategoryFilter = null;
                                        _isPrivatePhotosUnlocked = false;
                                      });
                                    } else {
                                      if (_isPrivatePhotosUnlocked) {
                                        setState(() {
                                          _selectedCategoryFilter =
                                              'Özel Resimler';
                                          _selectedSubCategoryFilter = null;
                                        });
                                      } else {
                                        _unlockPrivatePhotos();
                                      }
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Right: Pinned Passport Window (Always on the Top Right)
                              Expanded(
                                flex: 1,
                                child: PinnedPassportCard(
                                  passportDoc: passportDoc,
                                  dateFormat: dateFormat,
                                  onTap: () {
                                    if (passportDoc != null) {
                                      showPassportSlotOptions(
                                        context,
                                        ref,
                                        passportDoc,
                                      );
                                    } else {
                                      AddDocumentSheet.show(
                                        context,
                                        initialCategory: 'Passport',
                                        isCategoryLocked: true,
                                      );
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Category and Subcategory Filters Bar
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 4,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Main Categories (Cohesive Terracotta + Obsidian Micro-Pills)
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  ChoiceChip(
                                    showCheckmark: false,
                                    avatar: Icon(
                                      AppIcons.categoryAll,
                                      size: 14,
                                      color: _selectedCategoryFilter == null
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                    label: Text(
                                      '${l10n.allDocuments} ($publicDocsCount)',
                                    ),
                                    selected: _selectedCategoryFilter == null,
                                    selectedColor: theme.colorScheme.primary,
                                    backgroundColor: isDark
                                        ? AppColors.surfaceRaisedDark
                                        : AppColors.surfaceRaisedLight,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(17),
                                      side: BorderSide(
                                        color: _selectedCategoryFilter == null
                                            ? Colors.transparent
                                            : (isDark
                                                  ? AppColors.outlineDark
                                                  : AppColors.outlineLight),
                                        width: 0.5,
                                      ),
                                    ),
                                    labelStyle: AppTypography.caption.copyWith(
                                      color: _selectedCategoryFilter == null
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                      fontWeight:
                                          _selectedCategoryFilter == null
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 11.5,
                                      height: 1.15,
                                    ),
                                    onSelected: (val) {
                                      if (val) {
                                        setState(() {
                                          _selectedCategoryFilter = null;
                                          _selectedSubCategoryFilter = null;
                                          _isPrivatePhotosUnlocked = false;
                                        });
                                      }
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    showCheckmark: false,
                                    avatar: Icon(
                                      AppIcons.ticket,
                                      size: 14,
                                      color:
                                          _selectedCategoryFilter == 'Biletler'
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                    label: Text(l10n.tickets),
                                    selected:
                                        _selectedCategoryFilter == 'Biletler',
                                    selectedColor: theme.colorScheme.primary,
                                    backgroundColor: isDark
                                        ? AppColors.surfaceRaisedDark
                                        : AppColors.surfaceRaisedLight,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(17),
                                      side: BorderSide(
                                        color:
                                            _selectedCategoryFilter ==
                                                'Biletler'
                                            ? Colors.transparent
                                            : (isDark
                                                  ? AppColors.outlineDark
                                                  : AppColors.outlineLight),
                                        width: 0.5,
                                      ),
                                    ),
                                    labelStyle: AppTypography.caption.copyWith(
                                      color:
                                          _selectedCategoryFilter == 'Biletler'
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                      fontWeight:
                                          _selectedCategoryFilter == 'Biletler'
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 11.5,
                                      height: 1.15,
                                    ),
                                    onSelected: (val) {
                                      setState(() {
                                        _selectedCategoryFilter = val
                                            ? 'Biletler'
                                            : null;
                                        _selectedSubCategoryFilter = null;
                                        _isPrivatePhotosUnlocked = false;
                                      });
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    showCheckmark: false,
                                    avatar: Icon(
                                      AppIcons.hotel,
                                      size: 14,
                                      color:
                                          _selectedCategoryFilter == 'Konaklama'
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                    label: Text(l10n.accommodation),
                                    selected:
                                        _selectedCategoryFilter == 'Konaklama',
                                    selectedColor: theme.colorScheme.primary,
                                    backgroundColor: isDark
                                        ? AppColors.surfaceRaisedDark
                                        : AppColors.surfaceRaisedLight,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(17),
                                      side: BorderSide(
                                        color:
                                            _selectedCategoryFilter ==
                                                'Konaklama'
                                            ? Colors.transparent
                                            : (isDark
                                                  ? AppColors.outlineDark
                                                  : AppColors.outlineLight),
                                        width: 0.5,
                                      ),
                                    ),
                                    labelStyle: AppTypography.caption.copyWith(
                                      color:
                                          _selectedCategoryFilter == 'Konaklama'
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                      fontWeight:
                                          _selectedCategoryFilter == 'Konaklama'
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 11.5,
                                      height: 1.15,
                                    ),
                                    onSelected: (val) {
                                      setState(() {
                                        _selectedCategoryFilter = val
                                            ? 'Konaklama'
                                            : null;
                                        _selectedSubCategoryFilter = null;
                                        _isPrivatePhotosUnlocked = false;
                                      });
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    showCheckmark: false,
                                    avatar: Icon(
                                      AppIcons.passport,
                                      size: 14,
                                      color:
                                          _selectedCategoryFilter ==
                                              'Kimlik & Pasaport'
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                    label: Text(l10n.idAndPassport),
                                    selected:
                                        _selectedCategoryFilter ==
                                        'Kimlik & Pasaport',
                                    selectedColor: theme.colorScheme.primary,
                                    backgroundColor: isDark
                                        ? AppColors.surfaceRaisedDark
                                        : AppColors.surfaceRaisedLight,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(17),
                                      side: BorderSide(
                                        color:
                                            _selectedCategoryFilter ==
                                                'Kimlik & Pasaport'
                                            ? Colors.transparent
                                            : (isDark
                                                  ? AppColors.outlineDark
                                                  : AppColors.outlineLight),
                                        width: 0.5,
                                      ),
                                    ),
                                    labelStyle: AppTypography.caption.copyWith(
                                      color:
                                          _selectedCategoryFilter ==
                                              'Kimlik & Pasaport'
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                      fontWeight:
                                          _selectedCategoryFilter ==
                                              'Kimlik & Pasaport'
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 11.5,
                                      height: 1.15,
                                    ),
                                    onSelected: (val) {
                                      setState(() {
                                        _selectedCategoryFilter = val
                                            ? 'Kimlik & Pasaport'
                                            : null;
                                        _selectedSubCategoryFilter = null;
                                        _isPrivatePhotosUnlocked = false;
                                      });
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    showCheckmark: false,
                                    avatar: Icon(
                                      AppIcons.shield,
                                      size: 14,
                                      color:
                                          _selectedCategoryFilter ==
                                              'Sağlık & Sigorta'
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                    label: Text(l10n.healthAndInsurance),
                                    selected:
                                        _selectedCategoryFilter ==
                                        'Sağlık & Sigorta',
                                    selectedColor: theme.colorScheme.primary,
                                    backgroundColor: isDark
                                        ? AppColors.surfaceRaisedDark
                                        : AppColors.surfaceRaisedLight,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(17),
                                      side: BorderSide(
                                        color:
                                            _selectedCategoryFilter ==
                                                'Sağlık & Sigorta'
                                            ? Colors.transparent
                                            : (isDark
                                                  ? AppColors.outlineDark
                                                  : AppColors.outlineLight),
                                        width: 0.5,
                                      ),
                                    ),
                                    labelStyle: AppTypography.caption.copyWith(
                                      color:
                                          _selectedCategoryFilter ==
                                              'Sağlık & Sigorta'
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                      fontWeight:
                                          _selectedCategoryFilter ==
                                              'Sağlık & Sigorta'
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 11.5,
                                      height: 1.15,
                                    ),
                                    onSelected: (val) {
                                      setState(() {
                                        _selectedCategoryFilter = val
                                            ? 'Sağlık & Sigorta'
                                            : null;
                                        _selectedSubCategoryFilter = null;
                                        _isPrivatePhotosUnlocked = false;
                                      });
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    showCheckmark: false,
                                    avatar: Icon(
                                      AppIcons.document,
                                      size: 14,
                                      color:
                                          _selectedCategoryFilter ==
                                              'Diğer Belgeler'
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                    label: Text(l10n.otherDocuments),
                                    selected:
                                        _selectedCategoryFilter ==
                                        'Diğer Belgeler',
                                    selectedColor: theme.colorScheme.primary,
                                    backgroundColor: isDark
                                        ? AppColors.surfaceRaisedDark
                                        : AppColors.surfaceRaisedLight,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(17),
                                      side: BorderSide(
                                        color:
                                            _selectedCategoryFilter ==
                                                'Diğer Belgeler'
                                            ? Colors.transparent
                                            : (isDark
                                                  ? AppColors.outlineDark
                                                  : AppColors.outlineLight),
                                        width: 0.5,
                                      ),
                                    ),
                                    labelStyle: AppTypography.caption.copyWith(
                                      color:
                                          _selectedCategoryFilter ==
                                              'Diğer Belgeler'
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurfaceVariant,
                                      fontWeight:
                                          _selectedCategoryFilter ==
                                              'Diğer Belgeler'
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 11.5,
                                      height: 1.15,
                                    ),
                                    onSelected: (val) {
                                      setState(() {
                                        _selectedCategoryFilter = val
                                            ? 'Diğer Belgeler'
                                            : null;
                                        _selectedSubCategoryFilter = null;
                                        _isPrivatePhotosUnlocked = false;
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),

                            // Subcategories Bar for Biletler (Uçak, Otobüs, Gemi/Feribot, Tren)
                            if (_selectedCategoryFilter == 'Biletler') ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.brandAccent.withValues(
                                    alpha: isDark ? 0.12 : 0.06,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.brandAccent.withValues(
                                      alpha: 0.2,
                                    ),
                                    width: 0.5,
                                  ),
                                ),
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      ChoiceChip(
                                        showCheckmark: false,
                                        label: Text(l10n.allTickets),
                                        selected:
                                            _selectedSubCategoryFilter == null,
                                        selectedColor: AppColors.brandAccent,
                                        backgroundColor: Colors.transparent,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        labelStyle: TextStyle(
                                          color:
                                              _selectedSubCategoryFilter == null
                                              ? Colors.white
                                              : theme.colorScheme.onSurface,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
                                        ),
                                        onSelected: (val) {
                                          if (val) {
                                            setState(
                                              () => _selectedSubCategoryFilter =
                                                  null,
                                            );
                                          }
                                        },
                                      ),
                                      const SizedBox(width: 6),
                                      ChoiceChip(
                                        showCheckmark: false,
                                        avatar: Icon(
                                          AppIcons.flight,
                                          size: 12,
                                          color:
                                              _selectedSubCategoryFilter !=
                                                      null &&
                                                  _normalizeSubCategoryKey(
                                                        _selectedSubCategoryFilter!,
                                                      ) ==
                                                      'flightTicket'
                                              ? Colors.white
                                              : theme.colorScheme.onSurface,
                                        ),
                                        label: Text(l10n.flightTickets),
                                        selected:
                                            _selectedSubCategoryFilter !=
                                                null &&
                                            _normalizeSubCategoryKey(
                                                  _selectedSubCategoryFilter!,
                                                ) ==
                                                'flightTicket',
                                        selectedColor: AppColors.brandAccent,
                                        backgroundColor: Colors.transparent,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        labelStyle: TextStyle(
                                          color:
                                              _selectedSubCategoryFilter !=
                                                      null &&
                                                  _normalizeSubCategoryKey(
                                                        _selectedSubCategoryFilter!,
                                                      ) ==
                                                      'flightTicket'
                                              ? Colors.white
                                              : theme.colorScheme.onSurface,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
                                        ),
                                        onSelected: (val) {
                                          setState(
                                            () => _selectedSubCategoryFilter =
                                                val ? 'flightTicket' : null,
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 6),
                                      ChoiceChip(
                                        showCheckmark: false,
                                        avatar: Icon(
                                          AppIcons.bus,
                                          size: 12,
                                          color:
                                              _selectedSubCategoryFilter !=
                                                      null &&
                                                  _normalizeSubCategoryKey(
                                                        _selectedSubCategoryFilter!,
                                                      ) ==
                                                      'busTicket'
                                              ? Colors.white
                                              : theme.colorScheme.onSurface,
                                        ),
                                        label: Text(l10n.busTickets),
                                        selected:
                                            _selectedSubCategoryFilter !=
                                                null &&
                                            _normalizeSubCategoryKey(
                                                  _selectedSubCategoryFilter!,
                                                ) ==
                                                'busTicket',
                                        selectedColor: AppColors.brandAccent,
                                        backgroundColor: Colors.transparent,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        labelStyle: TextStyle(
                                          color:
                                              _selectedSubCategoryFilter !=
                                                      null &&
                                                  _normalizeSubCategoryKey(
                                                        _selectedSubCategoryFilter!,
                                                      ) ==
                                                      'busTicket'
                                              ? Colors.white
                                              : theme.colorScheme.onSurface,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
                                        ),
                                        onSelected: (val) {
                                          setState(
                                            () => _selectedSubCategoryFilter =
                                                val ? 'busTicket' : null,
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 6),
                                      ChoiceChip(
                                        showCheckmark: false,
                                        avatar: Icon(
                                          AppIcons.boat,
                                          size: 12,
                                          color:
                                              _selectedSubCategoryFilter !=
                                                      null &&
                                                  _normalizeSubCategoryKey(
                                                        _selectedSubCategoryFilter!,
                                                      ) ==
                                                      'ferryTicket'
                                              ? Colors.white
                                              : theme.colorScheme.onSurface,
                                        ),
                                        label: Text(l10n.ferryBoat),
                                        selected:
                                            _selectedSubCategoryFilter !=
                                                null &&
                                            _normalizeSubCategoryKey(
                                                  _selectedSubCategoryFilter!,
                                                ) ==
                                                'ferryTicket',
                                        selectedColor: AppColors.brandAccent,
                                        backgroundColor: Colors.transparent,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        labelStyle: TextStyle(
                                          color:
                                              _selectedSubCategoryFilter !=
                                                      null &&
                                                  _normalizeSubCategoryKey(
                                                        _selectedSubCategoryFilter!,
                                                      ) ==
                                                      'ferryTicket'
                                              ? Colors.white
                                              : theme.colorScheme.onSurface,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
                                        ),
                                        onSelected: (val) {
                                          setState(
                                            () => _selectedSubCategoryFilter =
                                                val ? 'ferryTicket' : null,
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 6),
                                      ChoiceChip(
                                        showCheckmark: false,
                                        avatar: Icon(
                                          AppIcons.train,
                                          size: 12,
                                          color:
                                              _selectedSubCategoryFilter !=
                                                      null &&
                                                  _normalizeSubCategoryKey(
                                                        _selectedSubCategoryFilter!,
                                                      ) ==
                                                      'trainTicket'
                                              ? Colors.white
                                              : theme.colorScheme.onSurface,
                                        ),
                                        label: Text(l10n.trainTickets),
                                        selected:
                                            _selectedSubCategoryFilter !=
                                                null &&
                                            _normalizeSubCategoryKey(
                                                  _selectedSubCategoryFilter!,
                                                ) ==
                                                'trainTicket',
                                        selectedColor: AppColors.brandAccent,
                                        backgroundColor: Colors.transparent,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        labelStyle: TextStyle(
                                          color:
                                              _selectedSubCategoryFilter !=
                                                      null &&
                                                  _normalizeSubCategoryKey(
                                                        _selectedSubCategoryFilter!,
                                                      ) ==
                                                      'trainTicket'
                                              ? Colors.white
                                              : theme.colorScheme.onSurface,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
                                        ),
                                        onSelected: (val) {
                                          setState(
                                            () => _selectedSubCategoryFilter =
                                                val ? 'trainTicket' : null,
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],

                            // Trip Filter Row (Secondary, subordinated styling)
                            if (tripState.trips.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    ChoiceChip(
                                      showCheckmark: false,
                                      avatar: Icon(
                                        AppIcons.globe,
                                        size: 12,
                                        color: _selectedTripFilter == null
                                            ? Colors.white
                                            : theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                      ),
                                      label: Text(l10n.allFilter),
                                      selected: _selectedTripFilter == null,
                                      selectedColor: isDark
                                          ? const Color(0xFF334155)
                                          : const Color(0xFF1E293B),
                                      backgroundColor: isDark
                                          ? AppColors.surfaceDark
                                          : AppColors.surfaceLight,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        side: BorderSide(
                                          color: _selectedTripFilter == null
                                              ? Colors.transparent
                                              : (isDark
                                                    ? AppColors.outlineDark
                                                    : AppColors.outlineLight),
                                          width: 0.5,
                                        ),
                                      ),
                                      labelStyle: TextStyle(
                                        color: _selectedTripFilter == null
                                            ? Colors.white
                                            : theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 11,
                                      ),
                                      onSelected: (val) {
                                        if (val) {
                                          setState(
                                            () => _selectedTripFilter = null,
                                          );
                                        }
                                      },
                                    ),
                                    ...tripState.trips.map((trip) {
                                      final isSelected =
                                          _selectedTripFilter == trip.id;
                                      return Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                              start: 6,
                                            ),
                                        child: ChoiceChip(
                                          showCheckmark: false,
                                          avatar: Icon(
                                            AppIcons.location,
                                            size: 12,
                                            color: isSelected
                                                ? Colors.white
                                                : theme
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                          ),
                                          label: Text(trip.title),
                                          selected: isSelected,
                                          selectedColor: isDark
                                              ? const Color(0xFF334155)
                                              : const Color(0xFF1E293B),
                                          backgroundColor: isDark
                                              ? AppColors.surfaceDark
                                              : AppColors.surfaceLight,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            side: BorderSide(
                                              color: isSelected
                                                  ? Colors.transparent
                                                  : (isDark
                                                        ? AppColors.outlineDark
                                                        : AppColors
                                                              .outlineLight),
                                              width: 0.5,
                                            ),
                                          ),
                                          labelStyle: TextStyle(
                                            color: isSelected
                                                ? Colors.white
                                                : theme
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 11,
                                          ),
                                          onSelected: (val) {
                                            setState(
                                              () => _selectedTripFilter = val
                                                  ? trip.id
                                                  : null,
                                            );
                                          },
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        child: Divider(height: 1),
                      ),
                    ),

                    // If currently viewing Özel Resimler, show sleek security status bar
                    if (_selectedCategoryFilter == 'Özel Resimler')
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 6,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.errorPastel.withValues(
                                alpha: 0.08,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.errorPastel.withValues(
                                  alpha: 0.2,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  AppIcons.shield,
                                  color: AppColors.errorPastel,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    l10n.privatePhotosSubtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  key: const Key('lock_and_exit_button'),
                                  onTap: () {
                                    setState(() {
                                      _isPrivatePhotosUnlocked = false;
                                      _selectedCategoryFilter = null;
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.errorPastel.withValues(
                                        alpha: 0.15,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          AppIcons.lock,
                                          size: 13,
                                          color: AppColors.errorPastel,
                                        ),
                                        const SizedBox(width: 4),
                                        ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 90,
                                          ),
                                          child: Text(
                                            l10n.lockAndExit,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.errorPastel,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Documents Grid
                    if (filteredDocuments.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: SingleChildScrollView(
                          physics: const NeverScrollableScrollPhysics(),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  AppFloatingIllustration(
                                    floatDistance: 6.0,
                                    duration: const Duration(
                                      milliseconds: 2700,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(22),
                                      decoration: BoxDecoration(
                                        color:
                                            (_selectedCategoryFilter ==
                                                        'Özel Resimler'
                                                    ? AppColors.errorPastel
                                                    : theme
                                                          .colorScheme
                                                          .secondaryContainer)
                                                .withValues(alpha: 0.15),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        _selectedCategoryFilter ==
                                                'Özel Resimler'
                                            ? AppIcons.photo
                                            : AppIcons.shield,
                                        size: 40,
                                        color:
                                            _selectedCategoryFilter ==
                                                'Özel Resimler'
                                            ? AppColors.errorPastel
                                            : theme.colorScheme.secondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Text(
                                    _selectedCategoryFilter == 'Özel Resimler'
                                        ? l10n.noPrivatePhotosYet
                                        : (vaultState.documents.isEmpty
                                              ? l10n.noDocumentsYet
                                              : l10n.noDocumentsForFilter),
                                    textAlign: TextAlign.center,
                                    style: AppTypography.titleLarge.copyWith(
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _selectedCategoryFilter == 'Özel Resimler'
                                        ? l10n.noPrivatePhotosDesc
                                        : (vaultState.documents.isEmpty
                                              ? l10n.noDocumentsSubtitle
                                              : ''),
                                    textAlign: TextAlign.center,
                                    style: AppTypography.bodyMedium.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  AppButton.primary(
                                    size: AppButtonSize.medium,
                                    onPressed: () => AddDocumentSheet.show(
                                      context,
                                      initialTripId: _selectedTripFilter,
                                      initialCategory:
                                          _selectedCategoryFilter ==
                                              'Özel Resimler'
                                          ? 'PrivatePhotos'
                                          : null,
                                    ),
                                    leadingIcon:
                                        _selectedCategoryFilter ==
                                            'Özel Resimler'
                                        ? AppIcons.photo
                                        : AppIcons.add,
                                    label:
                                        _selectedCategoryFilter ==
                                            'Özel Resimler'
                                        ? l10n.addPrivatePhoto
                                        : l10n.addDocument,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.only(
                          left: 20,
                          right: 20,
                          top: 8,
                          bottom: fabAwareScrollBottomPadding(context),
                        ),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                                mainAxisExtent: 228,
                              ),
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final doc = filteredDocuments[index];
                            final categoryColor = _getCategoryColor(
                              doc.category,
                              isDark: isDark,
                            );
                            final categoryIcon = _getCategoryIcon(
                              doc.category,
                              doc.subCategory,
                            );

                            // Find attached trip title if any
                            final attachedTrip = doc.tripId != null
                                ? tripState.trips.cast<Trip?>().firstWhere(
                                    (t) => t?.id == doc.tripId,
                                    orElse: () => null,
                                  )
                                : null;

                            return VaultDocumentCard(
                              doc: doc,
                              categoryColor: categoryColor,
                              categoryIcon: categoryIcon,
                              categoryLabel: VaultScreen.getCategoryLabel(
                                doc.category,
                                l10n,
                              ),
                              attachedTrip: attachedTrip,
                              onSwipeDelete: () {
                                ref
                                    .read(vaultControllerProvider.notifier)
                                    .deleteDocument(doc.id);
                                showVaultUndoDeleteSnackBar(context, ref, doc);
                              },
                              onDelete: () =>
                                  showVaultDeleteDialog(context, ref, doc),
                            );
                          }, childCount: filteredDocuments.length),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
    // Session replay stays off while vault content or PIN entry is on screen.
    return ReplayPrivacyGuard(child: vaultView);
  }
}
