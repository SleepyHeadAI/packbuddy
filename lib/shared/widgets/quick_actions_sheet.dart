import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../l10n/app_localizations.dart';
import 'app_divider.dart';
import 'bouncy_pressable.dart';
import '../../features/budget/domain/trip.dart';
import '../../features/budget/presentation/controllers/trip_controller.dart';
import '../../features/budget/presentation/screens/widgets/add_trip_sheet.dart';
import '../../features/budget/presentation/screens/widgets/add_expense_sheet.dart';
import '../../features/checklist/presentation/screens/widgets/add_packing_item_sheet.dart';
import '../../features/checklist/presentation/screens/widgets/smart_templates_sheet.dart';
import '../../features/checklist/presentation/screens/widgets/airline_guide_sheet.dart';
import '../../features/checklist/presentation/controllers/checklist_controller.dart';
import '../../core/services/share_service.dart';
import '../../core/constants/app_constants.dart';
import '../../features/vault/presentation/screens/widgets/add_document_sheet.dart';
import '../../features/budget/presentation/screens/widgets/share_trip_sheet.dart';

/// Single action configuration for Quick Actions bottom sheet
class QuickActionItem {
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const QuickActionItem({
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.title,
    this.subtitle,
    required this.onTap,
  });
}

/// Modern tactile Quick Actions Bottom Sheet that replaces text-heavy FABs
/// with a sleek, clean single `+` button opening instant contextual options.
class QuickActionsSheet extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<QuickActionItem> items;

  const QuickActionsSheet({
    super.key,
    required this.title,
    this.subtitle,
    required this.items,
  });

  /// Displays the QuickActions floating overlay with blurred background and floating bubbles
  static Future<void> show(
    BuildContext context, {
    required String title,
    String? subtitle,
    required List<QuickActionItem> items,
    GlobalKey? fabKey,
    Color? fabColor,
    Color? fabIconColor,
    double? fallbackBottomOffset,
  }) {
    Rect? fabRect;
    if (fabKey != null && fabKey.currentContext != null) {
      try {
        final renderBox =
            fabKey.currentContext!.findRenderObject() as RenderBox?;
        if (renderBox != null && renderBox.hasSize) {
          final origin = renderBox.localToGlobal(Offset.zero);
          fabRect = Rect.fromLTWH(
            origin.dx,
            origin.dy,
            renderBox.size.width,
            renderBox.size.height,
          );
        }
      } catch (_) {}
    }

    if (fabRect == null) {
      final mediaQuery = MediaQuery.of(context);
      const size = 56.0;
      final right = 16.0;
      final bottom = (fallbackBottomOffset ?? 16.0) + mediaQuery.padding.bottom;
      fabRect = Rect.fromLTWH(
        mediaQuery.size.width - right - size,
        mediaQuery.size.height - bottom - size,
        size,
        size,
      );
    }

    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'QuickActionsOverlay',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return Material(
          type: MaterialType.transparency,
          child: _FloatingQuickActionsOverlay(
            items: items,
            fabRect: fabRect!,
            animation: animation,
            fabColor: fabColor,
            fabIconColor: fabIconColor,
          ),
        );
      },
      transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
          child: child,
        );
      },
    );
  }

  /// Preset: Quick Actions for Home / Dashboard Screen
  static Future<void> showForDashboard(
    BuildContext context, {
    required WidgetRef ref,
    Trip? activeTrip,
    GlobalKey? fabKey,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final allTrips = ref.read(tripControllerProvider).trips;

    final items = [
      // 1. Add Trip
      QuickActionItem(
        icon: AppIcons.flightTakeoff,
        iconColor: theme.colorScheme.primary,
        iconBgColor: theme.colorScheme.primary.withValues(alpha: 0.15),
        title: l10n.addTrip,
        subtitle: _QuickActionL10n.addTripDesc(lang),
        onTap: () => AddTripSheet.show(context),
      ),
      // 2. Add Expense
      QuickActionItem(
        icon: AppIcons.expense,
        iconColor: const Color(0xFF10B981),
        iconBgColor: const Color(0xFF10B981).withValues(alpha: 0.15),
        title: l10n.addExpense,
        subtitle: _QuickActionL10n.addExpenseDesc(lang),
        onTap: () {
          if (allTrips.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(l10n.noTripsYet),
                action: SnackBarAction(
                  label: l10n.addTrip,
                  onPressed: () => AddTripSheet.show(context),
                ),
              ),
            );
            return;
          }

          final targetTrip = activeTrip ?? allTrips.first;
          AddExpenseSheet.show(
            context,
            tripId: targetTrip.id,
            defaultCurrency: targetTrip.defaultCurrency,
          );
        },
      ),
      // 3. Add Packing Item
      QuickActionItem(
        icon: AppIcons.luggage,
        iconColor: const Color(0xFF6366F1),
        iconBgColor: const Color(0xFF6366F1).withValues(alpha: 0.15),
        title: l10n.addItem,
        subtitle: _QuickActionL10n.addItemDesc(lang),
        onTap: () {
          AddPackingItemSheet.show(context, tripId: activeTrip?.id);
        },
      ),
      // 4. Add Document
      QuickActionItem(
        icon: AppIcons.document,
        iconColor: const Color(0xFF8B5CF6),
        iconBgColor: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
        title: l10n.addDocument,
        subtitle: _QuickActionL10n.addDocumentDesc(lang),
        onTap: () {
          AddDocumentSheet.show(context, initialTripId: activeTrip?.id);
        },
      ),
    ];

    return show(
      context,
      title: l10n.quickActions,
      subtitle: _QuickActionL10n.selectAction(lang),
      items: items,
      fabKey: fabKey,
      fallbackBottomOffset: 120.0,
    );
  }

  /// Preset: Quick Actions for Trips List Screen
  static Future<void> showForTrips(BuildContext context, {GlobalKey? fabKey}) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);

    final items = [
      QuickActionItem(
        icon: AppIcons.flightTakeoff,
        iconColor: theme.colorScheme.primary,
        iconBgColor: theme.colorScheme.primary.withValues(alpha: 0.15),
        title: l10n.addTrip,
        subtitle: _QuickActionL10n.addTripDesc(lang),
        onTap: () => AddTripSheet.show(context),
      ),
      // Invite-code join is a dead end while disabled (always "invalid code"), so hide it.
      if (AppConstants.kInviteCodeJoinEnabled)
        QuickActionItem(
          icon: AppIcons.users,
          iconColor: const Color(0xFF0D9488),
          iconBgColor: const Color(0xFF0D9488).withValues(alpha: 0.15),
          title: l10n.joinSharedTrip,
          subtitle: _QuickActionL10n.joinTripDesc(lang),
          onTap: () => JoinTripDialog.show(context),
        ),
    ];

    return show(
      context,
      title: l10n.quickActions,
      subtitle: _QuickActionL10n.selectAction(lang),
      items: items,
      fabKey: fabKey,
    );
  }

  /// Preset: Quick Actions for Trip Detail Screen
  static Future<void> showForTripDetail(
    BuildContext context, {
    required Trip trip,
    GlobalKey? fabKey,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    final items = [
      QuickActionItem(
        icon: AppIcons.expense,
        iconColor: const Color(0xFF10B981),
        iconBgColor: const Color(0xFF10B981).withValues(alpha: 0.15),
        title: l10n.addExpense,
        subtitle: _QuickActionL10n.addExpenseDesc(lang),
        onTap: () => AddExpenseSheet.show(
          context,
          tripId: trip.id,
          defaultCurrency: trip.defaultCurrency,
        ),
      ),
      QuickActionItem(
        icon: AppIcons.luggage,
        iconColor: const Color(0xFF6366F1),
        iconBgColor: const Color(0xFF6366F1).withValues(alpha: 0.15),
        title: l10n.addItem,
        subtitle: _QuickActionL10n.addItemDesc(lang),
        onTap: () => AddPackingItemSheet.show(context, tripId: trip.id),
      ),
      QuickActionItem(
        icon: AppIcons.document,
        iconColor: const Color(0xFF8B5CF6),
        iconBgColor: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
        title: l10n.addDocument,
        subtitle: _QuickActionL10n.addDocumentDesc(lang),
        onTap: () => AddDocumentSheet.show(context, initialTripId: trip.id),
      ),
    ];

    return show(
      context,
      title: l10n.quickActions,
      subtitle: _QuickActionL10n.selectAction(lang),
      items: items,
      fabKey: fabKey,
    );
  }

  /// Preset: Quick Actions for Vault Screen
  static Future<void> showForVault(
    BuildContext context, {
    String? selectedTripId,
    String? selectedCategory,
    GlobalKey? fabKey,
    Color? fabColor,
    Color? fabIconColor,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    final items = [
      QuickActionItem(
        icon: AppIcons.document,
        iconColor: const Color(0xFF8B5CF6),
        iconBgColor: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
        title: l10n.addDocument,
        subtitle: _QuickActionL10n.addDocumentDesc(lang),
        onTap: () =>
            AddDocumentSheet.show(context, initialTripId: selectedTripId),
      ),
      QuickActionItem(
        icon: AppIcons.photo,
        iconColor: const Color(0xFFE11D48),
        iconBgColor: const Color(0xFFE11D48).withValues(alpha: 0.15),
        title: l10n.addPrivatePhoto,
        subtitle: _QuickActionL10n.addPhotoDesc(lang),
        onTap: () => AddDocumentSheet.show(
          context,
          initialTripId: selectedTripId,
          initialCategory: 'PrivatePhotos',
        ),
      ),
    ];

    return show(
      context,
      title: l10n.quickActions,
      subtitle: _QuickActionL10n.selectAction(lang),
      items: items,
      fabKey: fabKey,
      fabColor: fabColor,
      fabIconColor: fabIconColor,
      fallbackBottomOffset: 120.0,
    );
  }

  /// Preset: Quick Actions for Checklist / Baggage Screen
  static Future<void> showForChecklist(
    BuildContext context, {
    String? tripId,
    String? tripTitle,
    GlobalKey? fabKey,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    final items = [
      // 1. Add Packing Item
      QuickActionItem(
        icon: AppIcons.checklist,
        iconColor: const Color(0xFF3B82F6),
        iconBgColor: const Color(0xFF3B82F6).withValues(alpha: 0.15),
        title: l10n.addItem,
        subtitle: _QuickActionL10n.addItemDesc(lang),
        onTap: () => AddPackingItemSheet.show(context, tripId: tripId),
      ),
      // 2. Ready Smart Templates
      QuickActionItem(
        icon: AppIcons.template,
        iconColor: const Color(0xFF8B5CF6),
        iconBgColor: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
        title: l10n.readyTemplates,
        subtitle: _QuickActionL10n.templatesDesc(lang),
        onTap: () => SmartTemplatesSheet.show(context, tripId: tripId),
      ),
      // 3. Airline Baggage Guide
      QuickActionItem(
        icon: AppIcons.luggage,
        iconColor: const Color(0xFF10B981),
        iconBgColor: const Color(0xFF10B981).withValues(alpha: 0.15),
        title: l10n.airlineBaggageGuide,
        subtitle: _QuickActionL10n.airlineGuideDesc(lang),
        onTap: () => AirlineGuideSheet.show(context),
      ),
      // 4. Share Checklist
      QuickActionItem(
        icon: AppIcons.share,
        iconColor: const Color(0xFF0D9488),
        iconBgColor: const Color(0xFF0D9488).withValues(alpha: 0.15),
        title: l10n.shareChecklist,
        subtitle: _QuickActionL10n.shareChecklistDesc(lang),
        onTap: () {
          try {
            final itemsList = ProviderScope.containerOf(
              context,
              listen: false,
            ).read(checklistControllerProvider).items;
            ShareService.shareChecklist(
              tripTitle: tripTitle ?? 'PackBuddy',
              items: itemsList,
              l10n: l10n,
            );
          } catch (_) {
            ShareService.shareChecklist(
              tripTitle: tripTitle ?? 'PackBuddy',
              items: const [],
              l10n: l10n,
            );
          }
        },
      ),
    ];

    return show(
      context,
      title: l10n.baggageAndChecklist,
      subtitle: _QuickActionL10n.selectAction(lang),
      items: items,
      fabKey: fabKey,
      fallbackBottomOffset: 120.0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Grab Handle
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.borderSubtleDark
                  : AppColors.borderSubtleLight,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs + 1.0),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  AppIcons.zap,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: AppTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimaryLight,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle!,
                        style: AppTypography.caption.copyWith(
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondaryLight,
                          fontSize: 11.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  AppIcons.close,
                  size: 20,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Unified Action Options List with AppDivider (replaces nested card-in-a-card)
        Container(
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.surfaceRaisedDark
                : AppColors.surfaceRaisedLight,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: isDark
                  ? AppColors.borderSubtleDark
                  : AppColors.borderSubtleLight,
              width: 1.0,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(items.length, (index) {
              final item = items[index];
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BouncyPressable(
                    scaleFactor: 0.98,
                    onTap: () {
                      Navigator.of(context).pop();
                      item.onTap();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: item.iconBgColor,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Center(
                              child: Icon(
                                item.icon,
                                color: item.iconColor,
                                size: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm + 4.0),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.title,
                                  style: AppTypography.labelLarge.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppColors.textPrimaryDark
                                        : AppColors.textPrimaryLight,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (item.subtitle != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    item.subtitle!,
                                    style: AppTypography.bodySmall.copyWith(
                                      color: isDark
                                          ? AppColors.textSecondaryDark
                                          : AppColors.textSecondaryLight,
                                      fontSize: 11.5,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Icon(
                            AppIcons.chevronRight,
                            size: 16,
                            color: isDark
                                ? AppColors.textMutedDark
                                : AppColors.textMutedLight,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (index < items.length - 1)
                    AppDivider(
                      indent: 58,
                      color: isDark
                          ? AppColors.borderSubtleDark
                          : AppColors.borderSubtleLight,
                    ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }
}

/// Localization helper for Quick Action descriptions across all 20 languages
class _QuickActionL10n {
  _QuickActionL10n._();

  static String selectAction(String lang) {
    switch (lang) {
      case 'tr':
        return 'Yapmak istediğiniz işlemi seçin';
      case 'es':
        return 'Selecciona una acción rápida';
      case 'fr':
        return 'Sélectionnez une action rapide';
      case 'de':
        return 'Wählen Sie eine Schnellaktion';
      case 'it':
        return 'Seleziona un\'azione rapida';
      case 'pt':
        return 'Selecione uma ação rápida';
      case 'ru':
        return 'Выберите быстрое действие';
      case 'zh':
        return '选择要执行的快速操作';
      case 'ja':
        return 'クイック操作を選択';
      case 'ko':
        return '빠른 작업을 선택하세요';
      case 'ar':
        return 'اختر إجراءً سريعاً';
      case 'nl':
        return 'Selecteer een snelle actie';
      case 'el':
        return 'Επιλέξτε μια γρήγορη ενέργεια';
      case 'sv':
        return 'Välj en snabbåtgärd';
      case 'pl':
        return 'Wybierz szybką akcję';
      case 'id':
        return 'Pilih tindakan cepat';
      case 'th':
        return 'เลือกการดำเนินการด่วน';
      case 'vi':
        return 'Chọn một thao tác nhanh';
      case 'hi':
        return 'त्वरित कार्रवाई चुनें';
      case 'en':
      default:
        return 'Select a quick action';
    }
  }

  static String addTripDesc(String lang) {
    switch (lang) {
      case 'tr':
        return 'Yeni bir rota ve bütçe planla';
      case 'es':
        return 'Planifica una nueva ruta y presupuesto';
      case 'fr':
        return 'Planifiez un nouvel itinéraire et budget';
      case 'de':
        return 'Neue Route und Budget planen';
      case 'it':
        return 'Pianifica un nuovo percorso e budget';
      case 'pt':
        return 'Planeje uma nova rota e orçamento';
      case 'ru':
        return 'Спланируйте маршрут и бюджет';
      case 'zh':
        return '规划新路线与旅行预算';
      case 'ja':
        return '新しいルートと予算を計画';
      case 'ko':
        return '새로운 경로 및 예산 계획';
      case 'ar':
        return 'خطط لمسار وميزانية جديدة';
      case 'nl':
        return 'Plan een nieuwe route en budget';
      case 'el':
        return 'Σχεδιάστε μια νέα διαδρομή & προϋπολογισμό';
      case 'sv':
        return 'Planera en ny rutt och budget';
      case 'pl':
        return 'Zaplanuj nową trasę i budżet';
      case 'id':
        return 'Rencanakan rute & anggaran baru';
      case 'th':
        return 'วางแผนเส้นทางและงบประมาณใหม่';
      case 'vi':
        return 'Lập kế hoạch lộ trình & ngân sách mới';
      case 'hi':
        return 'नया मार्ग और बजट बनाएं';
      case 'en':
      default:
        return 'Plan a new route & budget';
    }
  }

  static String addExpenseDesc(String lang) {
    switch (lang) {
      case 'tr':
        return 'Seyahatinize harcama kaydedin';
      case 'es':
        return 'Registra un gasto en tu viaje';
      case 'fr':
        return 'Enregistrez une dépense de voyage';
      case 'de':
        return 'Ausgabe für die Reise erfassen';
      case 'it':
        return 'Registra una spesa di viaggio';
      case 'pt':
        return 'Registre uma despesa de viagem';
      case 'ru':
        return 'Запишите расход в поездке';
      case 'zh':
        return '记录行程中的旅行支出';
      case 'ja':
        return '旅行の支出を記録';
      case 'ko':
        return '여행 지출 기록하기';
      case 'ar':
        return 'سجل نفقة لرحلتك';
      case 'nl':
        return 'Registreer een uitgave voor je reis';
      case 'el':
        return 'Καταγράψτε ένα έξοδο για το ταξίδι σας';
      case 'sv':
        return 'Logga en utgift för din resa';
      case 'pl':
        return 'Zarejestruj wydatek na podróż';
      case 'id':
        return 'Catat pengeluaran untuk perjalanan Anda';
      case 'th':
        return 'บันทึกค่าใช้จ่ายสำหรับการเดินทาง';
      case 'vi':
        return 'Ghi lại chi tiêu cho chuyến đi của bạn';
      case 'hi':
        return 'अपनी यात्रा का खर्च दर्ज करें';
      case 'en':
      default:
        return 'Log an expense for your journey';
    }
  }

  static String addItemDesc(String lang) {
    switch (lang) {
      case 'tr':
        return 'Bavul kontrol listesine eşya ekleyin';
      case 'es':
        return 'Añade artículos a la lista de equipaje';
      case 'fr':
        return 'Ajoutez un article à la valise';
      case 'de':
        return 'Gegenstand zur Packliste hinzufügen';
      case 'it':
        return 'Aggiungi articolo alla valigia';
      case 'pt':
        return 'Adicione itens à lista de bagagem';
      case 'ru':
        return 'Добавьте вещи в чемодан';
      case 'zh':
        return '添加物品至行李清单';
      case 'ja':
        return '荷物チェックリストに追加';
      case 'ko':
        return '수하물 목록에 물품 추가';
      case 'ar':
        return 'أضف عنصراً لقائمة الحقيبة';
      case 'nl':
        return 'Voeg benodigdheden toe aan je paklijst';
      case 'el':
        return 'Προσθέστε αντικείμενα στη λίστα αποσκευών σας';
      case 'sv':
        return 'Lägg till saker i din packlista';
      case 'pl':
        return 'Dodaj rzeczy do listy pakowania';
      case 'id':
        return 'Tambahkan barang ke daftar bawaan Anda';
      case 'th':
        return 'เพิ่มสิ่งของลงในรายการจัดกระเป๋า';
      case 'vi':
        return 'Thêm vật dụng vào danh sách đóng gói';
      case 'hi':
        return 'अपनी पैकिंग सूची में वस्तुएं जोड़ें';
      case 'en':
      default:
        return 'Add essentials to your packing list';
    }
  }

  static String addDocumentDesc(String lang) {
    switch (lang) {
      case 'tr':
        return 'Pasaport, bilet veya rezervasyon ekleyin';
      case 'es':
        return 'Guarda pasaportes, billetes o reservas';
      case 'fr':
        return 'Enregistrez passeport, billet ou hôtel';
      case 'de':
        return 'Pass, Ticket oder Buchung sichern';
      case 'it':
        return 'Salva passaporto, biglietti o hotel';
      case 'pt':
        return 'Guarde passaporte, bilhetes ou reservas';
      case 'ru':
        return 'Сохраните паспорт, билет или бронь';
      case 'zh':
        return '安全保存护照、机票或预订单';
      case 'ja':
        return 'パスポートやチケットを保管';
      case 'ko':
        return '여권, 티켓, 예약 내역 보관';
      case 'ar':
        return 'احفظ الجواز والتذاكر والحجوزات';
      case 'nl':
        return 'Bewaar paspoort, ticket of reservering';
      case 'el':
        return 'Αποθηκεύστε διαβατήριο, εισιτήριο ή κράτηση';
      case 'sv':
        return 'Spara pass, biljett eller bokning';
      case 'pl':
        return 'Zapisz paszport, bilet lub rezerwację';
      case 'id':
        return 'Simpan paspor, tiket, atau reservasi';
      case 'th':
        return 'บันทึกหนังสือเดินทาง ตั๋ว หรือการจอง';
      case 'vi':
        return 'Lưu hộ chiếu, vé hoặc đặt chỗ';
      case 'hi':
        return 'पासपोर्ट, टिकट या आरक्षण सहेजें';
      case 'en':
      default:
        return 'Store passport, ticket, or reservation';
    }
  }

  static String joinTripDesc(String lang) {
    switch (lang) {
      case 'tr':
        return 'Davet koduyla seyahate katılın';
      case 'es':
        return 'Únete con código de invitación';
      case 'fr':
        return 'Rejoignez avec un code d\'invitation';
      case 'de':
        return 'Mit Einladungscode beitreten';
      case 'it':
        return 'Unisciti con codice di invito';
      case 'pt':
        return 'Participe com código de convite';
      case 'ru':
        return 'Присоединиться по коду';
      case 'zh':
        return '通过邀请码加入共享行程';
      case 'ja':
        return '招待コードで旅行に参加';
      case 'ko':
        return '초대 코드로 여행 참여';
      case 'ar':
        return 'انضم للرحلة برمز الدعوة';
      case 'nl':
        return 'Deelnemen met een reisuitnodigingscode';
      case 'el':
        return 'Συμμετοχή με κωδικό πρόσκλησης ταξιδιού';
      case 'sv':
        return 'Gå med med en inbjudningskod';
      case 'pl':
        return 'Dołącz za pomocą kodu zaproszenia';
      case 'id':
        return 'Gabung dengan kode undangan perjalanan';
      case 'th':
        return 'เข้าร่วมด้วยรหัสเชิญการเดินทาง';
      case 'vi':
        return 'Tham gia bằng mã mời chuyến đi';
      case 'hi':
        return 'यात्रा आमंत्रण कोड के साथ जुड़ें';
      case 'en':
      default:
        return 'Join with a trip invite code';
    }
  }

  static String addPhotoDesc(String lang) {
    switch (lang) {
      case 'tr':
        return 'Kasaya şifreli özel fotoğraf yükleyin';
      case 'es':
        return 'Añade fotos privadas encriptadas';
      case 'fr':
        return 'Ajoutez des photos privées chiffrées';
      case 'de':
        return 'Verschlüsseltes privates Foto sichern';
      case 'it':
        return 'Aggiungi foto private crittografate';
      case 'pt':
        return 'Adicione fotos privadas criptografadas';
      case 'ru':
        return 'Добавьте зашифрованные фото';
      case 'zh':
        return '加密存储私密旅行照片';
      case 'ja':
        return '暗号化されたプライベート写真を追加';
      case 'ko':
        return '암호화된 비공개 사진 추가';
      case 'ar':
        return 'أضف صوراً خاصة مشفرة';
      case 'nl':
        return 'Versleutelde privéfoto\'s opslaan';
      case 'el':
        return 'Αποθηκεύστε κρυπτογραφημένες ιδιωτικές φωτογραφίες';
      case 'sv':
        return 'Lagra krypterade privata foton';
      case 'pl':
        return 'Zapisz zaszyfrowane prywatne zdjęcia';
      case 'id':
        return 'Simpan foto pribadi terenkripsi';
      case 'th':
        return 'จัดเก็บรูปภาพส่วนตัวที่เข้ารหัส';
      case 'vi':
        return 'Lưu trữ ảnh riêng tư được mã hóa';
      case 'hi':
        return 'एन्क्रिप्टेड निजी फ़ोटो सहेजें';
      case 'en':
      default:
        return 'Store encrypted private photos';
    }
  }

  static String templatesDesc(String lang) {
    switch (lang) {
      case 'tr':
        return 'Hazır akıllı bavul listesi yükleyin';
      case 'es':
        return 'Carga listas de equipaje inteligentes';
      case 'fr':
        return 'Chargez une liste de bagages intelligente';
      case 'de':
        return 'Intelligente Packliste laden';
      case 'it':
        return 'Carica liste bagagli intelligenti';
      case 'pt':
        return 'Carregue listas de bagagem inteligentes';
      case 'ru':
        return 'Загрузить готовый список вещей';
      case 'zh':
        return '加载智能行李清单模板';
      case 'ja':
        return 'スマートパッキングリストを読み込む';
      case 'ko':
        return '스마트 짐 싸기 템플릿 불러오기';
      case 'ar':
        return 'تحميل قوائم التعبئة الذكية الجاهزة';
      case 'nl':
        return 'Slimme inpaklijstsjablonen laden';
      case 'el':
        return 'Φορτώστε έτοιμες έξυπνες λίστες πακεταρίσματος';
      case 'sv':
        return 'Ladda smarta färdiga packlistor';
      case 'pl':
        return 'Wczytaj gotowe listy pakowania';
      case 'id':
        return 'Muat templat daftar bawaan pintar';
      case 'th':
        return 'โหลดเทมเพลตรายการจัดกระเป๋าอัจฉริยะ';
      case 'vi':
        return 'Tải danh sách đóng gói hành lý thông minh';
      case 'hi':
        return 'स्मार्ट पैकिंग सूची लोड करें';
      case 'en':
      default:
        return 'Load smart packing list templates';
    }
  }

  static String airlineGuideDesc(String lang) {
    switch (lang) {
      case 'tr':
        return 'Kabin ve uçak altı bagaj hakları rehberi';
      case 'es':
        return 'Guía de equipaje de cabina y bodega';
      case 'fr':
        return 'Guide des franchises bagages cabine et soute';
      case 'de':
        return 'Leitfaden für Handgepäck und Aufgabegepäck';
      case 'it':
        return 'Guida alle franchigie per bagagli da cabina e da stiva';
      case 'pt':
        return 'Guia de franquia de bagagem de mão e porão';
      case 'ru':
        return 'Нормы провоза ручной клади и багажа';
      case 'zh':
        return '各大航空公司随身与托运行李额度指南';
      case 'ja':
        return '機内持ち込み・預け入れ手荷物制限ガイド';
      case 'ko':
        return '기내 및 위탁 수하물 허용 한도 가이드';
      case 'ar':
        return 'دليل أوزان الأمتعة في المقصورة والشحن';
      case 'nl':
        return 'Gids voor handbagage en ruimbagage';
      case 'el':
        return 'Οδηγός ορίων αποσκευών καμπίνας & παραδοτέων';
      case 'sv':
        return 'Guide för kabin- och incheckat bagage';
      case 'pl':
        return 'Przewodnik po limitach bagażu podręcznego i rejestrowanego';
      case 'id':
        return 'Panduan batas bagasi kabin dan bagasi terdaftar';
      case 'th':
        return 'คู่มือน้ำหนักสัมภาระถือขึ้นเครื่องและโหลดใต้เครื่อง';
      case 'vi':
        return 'Hướng dẫn giới hạn hành lý xách tay và ký gửi';
      case 'hi':
        return 'केबिन और चेक-इन सामान सीमा गाइड';
      case 'en':
      default:
        return 'Cabin & checked baggage allowance guide';
    }
  }

  static String shareChecklistDesc(String lang) {
    switch (lang) {
      case 'tr':
        return 'Bavul listenizi seyahat arkadaşlarınızla paylaşın';
      case 'es':
        return 'Comparte tu lista de equipaje con compañeros';
      case 'fr':
        return 'Partagez votre liste de bagages';
      case 'de':
        return 'Packliste mit Mitreisenden teilen';
      case 'it':
        return 'Condividi la tua lista bagagli con i compagni';
      case 'pt':
        return 'Compartilhe sua lista com companheiros';
      case 'ru':
        return 'Поделитесь списком вещей с попутчиками';
      case 'zh':
        return '与同行旅伴分享您的行李清单';
      case 'ja':
        return '旅行仲間とチェックリストを共有';
      case 'ko':
        return '동행자와 짐 목록 공유하기';
      case 'ar':
        return 'شارك قائمة الحقائب مع رفقاء السفر';
      case 'nl':
        return 'Deel je paklijst met reisgenoten';
      case 'el':
        return 'Μοιραστείτε τη λίστα σας με συνταξιδιώτες';
      case 'sv':
        return 'Dela din packlista med reskamrater';
      case 'pl':
        return 'Udostępnij listę współtowarzyszom podróży';
      case 'id':
        return 'Bagikan daftar bawaan dengan teman perjalanan';
      case 'th':
        return 'แชร์รายการสัมภาระกับเพื่อนร่วมเดินทาง';
      case 'vi':
        return 'Chia sẻ danh sách hành lý với bạn đồng hành';
      case 'hi':
        return 'साथी यात्रियों के साथ पैकिंग सूची साझा करें';
      case 'en':
      default:
        return 'Share your packing list with companions';
    }
  }
}

/// Modern minimalist floating action overlay with blurred backdrop and animated bubbles
class _FloatingQuickActionsOverlay extends StatelessWidget {
  final List<QuickActionItem> items;
  final Rect fabRect;
  final Animation<double> animation;
  final Color? fabColor;
  final Color? fabIconColor;

  const _FloatingQuickActionsOverlay({
    required this.items,
    required this.fabRect,
    required this.animation,
    this.fabColor,
    this.fabIconColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final horizontalMargin = isRtl
        ? math.max(16.0, fabRect.left)
        : math.max(16.0, screenWidth - fabRect.right);
    final bottomMargin = screenHeight - fabRect.top + 14.0;
    final availableHeight = math.max(
      120.0,
      fabRect.top - mediaQuery.padding.top - 16.0,
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final progress = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        ).value;

        final showBlur = progress > 0.03;
        final blurAmount = (6.0 * progress).clamp(0.1, 6.0);

        return Stack(
          children: [
            // 1. Fullscreen Blurred Backdrop & Tap-to-Dismiss (Ultra-smooth 60/120fps GPU friendly)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).pop(),
                child: showBlur
                    ? BackdropFilter(
                        filter: ui.ImageFilter.blur(
                          sigmaX: blurAmount,
                          sigmaY: blurAmount,
                        ),
                        child: Container(
                          color: const Color(0xFF0F172A)
                              .withValues(alpha: 0.32 * progress),
                        ),
                      )
                    : Container(
                        color: const Color(0xFF0F172A)
                            .withValues(alpha: 0.32 * progress),
                      ),
              ),
            ),

            // 2. Floating Action Bubbles (Yüzen Minik Yazı Kutucukları)
            Positioned(
              left: isRtl ? horizontalMargin : null,
              right: isRtl ? null : horizontalMargin,
              bottom: bottomMargin,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: screenWidth - 32.0,
                  maxHeight: availableHeight,
                ),
                child: SingleChildScrollView(
                  reverse: true,
                  physics: const BouncingScrollPhysics(),
                  clipBehavior: Clip.none,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: isRtl
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.end,
                    children: [
                      for (int i = 0; i < items.length; i++) ...[
                        if (i > 0) const SizedBox(height: 12),
                        _FloatingActionBubble(
                          item: items[i],
                          index: i,
                          totalCount: items.length,
                          animation: animation,
                          onTap: () {
                            Navigator.of(context).pop();
                            items[i].onTap();
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // 3. Action Button (Pixel-perfect matching FAB shape & animated fading shadow)
            Positioned(
              left: fabRect.left,
              top: fabRect.top,
              width: fabRect.width,
              height: fabRect.height,
              child: Semantics(
                button: true,
                label: MaterialLocalizations.of(context).closeButtonTooltip,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('quick_actions_fab_close'),
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(18),
                    child: Ink(
                      decoration: BoxDecoration(
                        color:
                            fabColor ??
                            (isDark
                                ? AppColors.primaryDark
                                : AppColors.brandAccent),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: progress > 0.05
                            ? [
                                BoxShadow(
                                  color:
                                      (fabColor ??
                                              (isDark
                                                  ? AppColors.primaryDark
                                                  : AppColors.brandAccent))
                                          .withValues(
                                            alpha: (0.32 * progress).clamp(
                                              0.0,
                                              0.32,
                                            ),
                                          ),
                                  blurRadius: 12 * progress,
                                  offset: Offset(0, 3 * progress),
                                ),
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: (0.10 * progress).clamp(0.0, 0.10),
                                  ),
                                  blurRadius: 5 * progress,
                                  offset: Offset(0, 1.5 * progress),
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: Transform.rotate(
                          angle: progress * (math.pi / 4), // 45 degrees
                          child: Icon(
                            AppIcons.add,
                            size: 26,
                            color: fabIconColor ?? Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Single floating action bubble with playful spring entrance and tactile feedback
class _FloatingActionBubble extends StatefulWidget {
  final QuickActionItem item;
  final int index;
  final int totalCount;
  final Animation<double> animation;
  final VoidCallback onTap;

  const _FloatingActionBubble({
    required this.item,
    required this.index,
    required this.totalCount,
    required this.animation,
    required this.onTap,
  });

  @override
  State<_FloatingActionBubble> createState() => _FloatingActionBubbleState();
}

class _FloatingActionBubbleState extends State<_FloatingActionBubble> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final distanceFromFab = (widget.totalCount - 1) - widget.index;
    final startInterval = (distanceFromFab * 0.08).clamp(0.0, 0.5);
    final endInterval = (startInterval + 0.5).clamp(0.0, 1.0);
    final curvedProgress = CurvedAnimation(
      parent: widget.animation,
      curve: Interval(startInterval, endInterval, curve: Curves.easeOutBack),
    ).value;

    return Transform.translate(
      offset: Offset(0, 18.0 * (1.0 - curvedProgress)),
      child: Transform.scale(
        scale: (0.75 + 0.25 * curvedProgress).clamp(0.0, 1.05),
        child: Opacity(
          opacity: curvedProgress.clamp(0.0, 1.0),
          child: AnimatedScale(
            scale: _isPressed ? 0.94 : 1.0,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOutCubic,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => setState(() => _isPressed = true),
              onTapUp: (_) => setState(() => _isPressed = false),
              onTapCancel: () => setState(() => _isPressed = false),
              onTap: () {
                AppHaptics.light();
                widget.onTap();
              },
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  key: Key('quick_action_${widget.item.title}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.surfaceRaisedDark.withValues(alpha: 0.94)
                        : AppColors.surfaceRaisedLight.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(
                      color: isDark
                          ? AppColors.borderSubtleDark
                          : AppColors.borderSubtleLight,
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.32 : 0.08,
                        ),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: widget.item.iconBgColor,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Center(
                          child: Icon(
                            widget.item.icon,
                            color: widget.item.iconColor,
                            size: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Flexible + ellipsis: long localized titles (pl/nl/el/es)
                      // must not push the bubble past the screen edge.
                      Flexible(
                        child: Text(
                          widget.item.title,
                          style: AppTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            letterSpacing: -0.2,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimaryLight,
                            decoration: TextDecoration.none,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
