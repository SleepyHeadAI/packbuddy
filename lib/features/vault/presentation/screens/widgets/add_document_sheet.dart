import 'package:flutter/material.dart';
import 'package:packbuddy/core/theme/app_radius.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/core/services/pro_entitlement_service.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:packbuddy/features/settings/presentation/screens/widgets/paywall_sheet.dart';
import 'package:packbuddy/features/budget/presentation/controllers/trip_controller.dart';
import 'package:packbuddy/features/vault/presentation/controllers/vault_controller.dart';

import 'document_expiry_widgets.dart';

import 'package:packbuddy/shared/widgets/replay_privacy_guard.dart';

/// Modal bottom sheet to choose source (camera/gallery/PDF file) and add a document with category hierarchy
class AddDocumentSheet extends ConsumerStatefulWidget {
  final String? initialTripId;
  final String? initialCategory;
  final String? initialSubCategory;
  final bool isCategoryLocked;
  final String? oldDocumentIdToReplace;

  const AddDocumentSheet({
    super.key,
    this.initialTripId,
    this.initialCategory,
    this.initialSubCategory,
    this.isCategoryLocked = false,
    this.oldDocumentIdToReplace,
  });

  static Future<void> show(
    BuildContext context, {
    String? initialTripId,
    String? initialCategory,
    String? initialSubCategory,
    bool isCategoryLocked = false,
    String? oldDocumentIdToReplace,
    WidgetRef? ref,
  }) {
    if (ref != null && oldDocumentIdToReplace == null) {
      final isPro = ref.read(proSubscriptionProvider).isPro;
      final docs = ref
          .read(vaultControllerProvider)
          .documents
          .where((d) => !d.isDeleted)
          .toList();
      if (!isPro && docs.length >= ProFeatureGate.kFreeMaxVaultDocs) {
        PaywallSheet.show(
          context,
          triggerSource: 'vault_limit',
          highlightFeature: 'vault_limit',
        );
        return Future.value();
      }
    }
    if (PreferencesService.instance.getRestrictedFeatures().contains(
      'vault_upload',
    )) {
      final l10n = AppLocalizations.of(context);
      final msg = l10n != null
          ? l10n.adminFeatureRestrictedNotice
          : 'This feature has been restricted by an administrator.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: AppColors.errorPastel,
          content: Text(
            msg,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
      return Future.value();
    }
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        reverseDuration: Duration(milliseconds: 200),
        reverseCurve: Curves.easeInCubic,
      ),
      // Passport / ID scans: no session replay while this sheet is open.
      builder: (context) => ReplayPrivacyGuard(
        child: RepaintBoundary(
          child: AddDocumentSheet(
            initialTripId: initialTripId,
            initialCategory: initialCategory,
            initialSubCategory: initialSubCategory,
            isCategoryLocked: isCategoryLocked,
            oldDocumentIdToReplace: oldDocumentIdToReplace,
          ),
        ),
      ),
    );
  }

  @override
  ConsumerState<AddDocumentSheet> createState() => _AddDocumentSheetState();
}

class _AddDocumentSheetState extends ConsumerState<AddDocumentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  late String _selectedCategory;
  String? _selectedSubCategory;
  String? _selectedTripId;
  DateTime? _expiryDate;
  bool _initializedTitles = false;
  bool _isSubCategoryExpanded = false;

  final List<String> _ticketSubCategories = [
    'flightTicket',
    'busTicket',
    'ferryTicket',
    'trainTicket',
    'otherTransport',
  ];

  static String _getOptionalSuffix(String locale) {
    switch (locale) {
      case 'tr':
        return '(Opsiyonel)';
      case 'de':
        return '(Optional)';
      case 'es':
        return '(Opcional)';
      case 'fr':
        return '(Optionnel)';
      case 'it':
        return '(Opzionale)';
      case 'pt':
        return '(Opcional)';
      case 'ru':
        return '(Необязательно)';
      case 'zh':
        return '(可选)';
      case 'ja':
        return '(任意)';
      case 'ko':
        return '(선택)';
      case 'ar':
        return '(اختياري)';
      case 'hi':
        return '(वैकल्पिक)';
      case 'id':
        return '(Opsional)';
      case 'nl':
        return '(Optioneel)';
      case 'pl':
        return '(Opcjonalnie)';
      case 'sv':
        return '(Valfritt)';
      case 'th':
        return '(ไม่บังคับ)';
      case 'vi':
        return '(Tùy chọn)';
      case 'el':
        return '(Προαιρετικό)';
      case 'en':
      default:
        return '(Optional)';
    }
  }

  static String _getNoneSubCategoryLabel(String locale) {
    switch (locale) {
      case 'tr':
        return 'Genel / Belirtilmemiş';
      case 'de':
        return 'Allgemein / Nicht angegeben';
      case 'es':
        return 'General / No especificado';
      case 'fr':
        return 'Général / Non spécifié';
      case 'it':
        return 'Generale / Non specificato';
      case 'pt':
        return 'Geral / Não especificado';
      case 'ru':
        return 'Общий / Не указано';
      case 'zh':
        return '常规 / 未指定';
      case 'ja':
        return '一般 / 未指定';
      case 'ko':
        return '일반 / 지정 안 됨';
      case 'ar':
        return 'عام / غير محدد';
      case 'hi':
        return 'सामान्य / अनिर्दिष्ट';
      case 'id':
        return 'Umum / Tidak ditentukan';
      case 'nl':
        return 'Algemeen / Niet gespecificeerd';
      case 'pl':
        return 'Ogólne / Nie określono';
      case 'sv':
        return 'Allmänt / Ej specificerat';
      case 'th':
        return 'ทั่วไป / ไม่ได้ระบุ';
      case 'vi':
        return 'Chung / Không xác định';
      case 'el':
        return 'Γενικό / Μη καθορισμένο';
      case 'en':
      default:
        return 'General / Unspecified';
    }
  }

  static IconData _getSubCategoryIcon(String key) {
    switch (key) {
      case 'flightTicket':
      case 'Uçak Bileti':
        return Icons.flight_rounded;
      case 'busTicket':
      case 'Otobüs Bileti':
        return Icons.directions_bus_rounded;
      case 'ferryTicket':
      case 'Gemi / Feribot Bileti':
        return Icons.directions_boat_rounded;
      case 'trainTicket':
      case 'Tren Bileti':
        return Icons.train_rounded;
      case 'otherTransport':
      case 'Diğer Ulaşım':
      default:
        return Icons.commute_rounded;
    }
  }

  String _getSubCategoryLabel(String key, AppLocalizations l10n) {
    switch (key) {
      case 'flightTicket':
      case 'Uçak Bileti':
        return l10n.flightTicket;
      case 'busTicket':
      case 'Otobüs Bileti':
        return l10n.busTicket;
      case 'ferryTicket':
      case 'Gemi / Feribot Bileti':
        return l10n.ferryTicket;
      case 'trainTicket':
      case 'Tren Bileti':
        return l10n.trainTicket;
      case 'otherTransport':
      case 'Diğer Ulaşım':
      default:
        return l10n.otherTransport;
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedCategory =
        widget.initialCategory ??
        (widget.isCategoryLocked ? 'Passport' : 'Ticket');
    _selectedSubCategory = widget.initialSubCategory;
    _isSubCategoryExpanded = widget.initialSubCategory != null;
    _selectedTripId = widget.initialTripId;
  }

  bool _isDefaultCategoryTitle(String text, AppLocalizations l10n) {
    final t = text.trim().toLowerCase();
    if (t.isEmpty) return true;
    final defaultTitles = [
      l10n.tickets.toLowerCase(),
      l10n.myPassport.toLowerCase(),
      l10n.hotelBooking.toLowerCase(),
      l10n.healthAndInsurance.toLowerCase(),
      l10n.privatePhotos.toLowerCase(),
      l10n.otherDocuments.toLowerCase(),
      l10n.flightTicket.toLowerCase(),
      l10n.busTicket.toLowerCase(),
      l10n.ferryTicket.toLowerCase(),
      l10n.trainTicket.toLowerCase(),
      l10n.otherTransport.toLowerCase(),
      'tickets',
      'ticket',
      'biletler',
      'bilet',
      'passport',
      'my passport',
      'pasaport',
      'pasaportum',
      'hotel booking',
      'booking',
      'otel rezervasyonu',
      'rezervasyon',
      'accommodation',
      'konaklama',
      'health & insurance',
      'insurance',
      'sağlık & sigorta',
      'sigorta',
      'sağlık',
      'private photos',
      'private photo',
      'private',
      'özel resimler',
      'özel resim',
      'özel fotoğraflar',
      'other documents',
      'other document',
      'other',
      'diğer belgeler',
      'diğer',
    ];
    return defaultTitles.contains(t);
  }

  String _getDefaultTitleForCategory(
    String category,
    AppLocalizations l10n, {
    String? subCategory,
  }) {
    switch (category) {
      case 'Passport':
        return l10n.myPassport;
      case 'Booking':
        return l10n.hotelBooking;
      case 'Insurance':
        return l10n.healthAndInsurance;
      case 'PrivatePhotos':
        return l10n.privatePhotos;
      case 'Other':
        return l10n.otherDocuments;
      case 'Ticket':
      default:
        if (subCategory != null) {
          return _getSubCategoryLabel(subCategory, l10n);
        }
        return l10n.tickets;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedTitles) {
      _initializedTitles = true;
      final l10n = AppLocalizations.of(context)!;
      if (_titleController.text.isEmpty) {
        _titleController.text = _getDefaultTitleForCategory(
          _selectedCategory,
          l10n,
          subCategory: _selectedSubCategory,
        );
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  static bool _isPrivateTitle(String title) {
    final t = title.toLowerCase().trim();
    if (t.isEmpty) return false;
    const keywords = [
      'private',
      'özel',
      'ozel',
      'الصور الخاصة',
      'private fotos',
      'προσωπικ',
      'fotos privadas',
      'foto privada',
      'photos privées',
      'photo privée',
      'निजी',
      'foto pribadi',
      'foto private',
      'プライベート',
      '비공개',
      'privéfoto',
      'prywatne',
      'личные',
      'privata foton',
      'ส่วนตัว',
      'riêng tư',
      '隐私',
    ];
    for (final kw in keywords) {
      if (t.contains(kw)) return true;
    }
    return false;
  }

  void _pickAndSaveImage(ImageSource source) {
    if (_formKey.currentState?.validate() ?? false) {
      final title = _titleController.text.trim();
      var category = widget.isCategoryLocked
          ? (widget.initialCategory ?? 'Passport')
          : _selectedCategory;
      if (!widget.isCategoryLocked &&
          category == 'Ticket' &&
          _isPrivateTitle(title)) {
        category = 'PrivatePhotos';
      }
      final subCategory = category == 'Ticket' ? _selectedSubCategory : null;
      final notes = _notesController.text.trim().isNotEmpty
          ? _notesController.text.trim()
          : null;

      if (widget.oldDocumentIdToReplace == null) {
        final isPro = ref.read(proSubscriptionProvider).isPro;
        final docs = ref
            .read(vaultControllerProvider)
            .documents
            .where((d) => !d.isDeleted)
            .toList();
        if (!isPro && docs.length >= ProFeatureGate.kFreeMaxVaultDocs) {
          Navigator.of(context).pop();
          PaywallSheet.show(
            context,
            triggerSource: 'vault_limit',
            highlightFeature: 'vault_limit',
          );
          return;
        }
      }

      Navigator.of(context).pop();

      if (widget.oldDocumentIdToReplace != null) {
        ref
            .read(vaultControllerProvider.notifier)
            .deleteDocument(widget.oldDocumentIdToReplace!);
      }

      ref
          .read(vaultControllerProvider.notifier)
          .pickAndAddDocument(
            source: source,
            title: title,
            category: category,
            subCategory: subCategory,
            tripId: _selectedTripId,
            notes: notes,
            expiryDate: _expiryDate,
          );
    }
  }

  void _pickAndSaveFile() {
    if (_formKey.currentState?.validate() ?? false) {
      final title = _titleController.text.trim();
      var category = widget.isCategoryLocked
          ? (widget.initialCategory ?? 'Passport')
          : _selectedCategory;
      if (!widget.isCategoryLocked &&
          category == 'Ticket' &&
          _isPrivateTitle(title)) {
        category = 'PrivatePhotos';
      }
      final subCategory = category == 'Ticket' ? _selectedSubCategory : null;
      final notes = _notesController.text.trim().isNotEmpty
          ? _notesController.text.trim()
          : null;

      if (widget.oldDocumentIdToReplace == null) {
        final isPro = ref.read(proSubscriptionProvider).isPro;
        final docs = ref
            .read(vaultControllerProvider)
            .documents
            .where((d) => !d.isDeleted)
            .toList();
        if (!isPro && docs.length >= ProFeatureGate.kFreeMaxVaultDocs) {
          Navigator.of(context).pop();
          PaywallSheet.show(
            context,
            triggerSource: 'vault_limit',
            highlightFeature: 'vault_limit',
          );
          return;
        }
      }

      Navigator.of(context).pop();

      if (widget.oldDocumentIdToReplace != null) {
        ref
            .read(vaultControllerProvider.notifier)
            .deleteDocument(widget.oldDocumentIdToReplace!);
      }

      ref
          .read(vaultControllerProvider.notifier)
          .pickAndAddFileDocument(
            title: title,
            category: category,
            subCategory: subCategory,
            tripId: _selectedTripId,
            notes: notes,
            expiryDate: _expiryDate,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentLocale = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tripState = ref.watch(tripControllerProvider);

    final categories = [
      {
        'key': 'Ticket',
        'label': l10n.tickets,
        'icon': Icons.confirmation_number_outlined,
        'color': AppColors.secondaryLight,
      },
      {
        'key': 'Booking',
        'label': l10n.accommodation,
        'icon': Icons.hotel_outlined,
        'color': AppColors.warningPastel,
      },
      {
        'key': 'Passport',
        'label': l10n.idAndPassport,
        'icon': Icons.badge_outlined,
        'color': AppColors.primaryLight,
      },
      {
        'key': 'Insurance',
        'label': l10n.healthAndInsurance,
        'icon': Icons.health_and_safety_outlined,
        'color': AppColors.errorPastel,
      },
      {
        'key': 'PrivatePhotos',
        'label': l10n.privatePhotos,
        'icon': Icons.lock_outline_rounded,
        'color': const Color(0xFFE11D48),
      },
      {
        'key': 'Other',
        'label': l10n.otherDocuments,
        'icon': Icons.folder_open_rounded,
        'color': theme.colorScheme.outline,
      },
    ];

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.90,
        ),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
          borderRadius: AppRadius.sheetRadius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 24,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Title Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.12,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        widget.isCategoryLocked &&
                                (widget.initialCategory == 'Passport' ||
                                    widget.initialCategory == null)
                            ? Icons.menu_book_rounded
                            : Icons.shield_outlined,
                        color: theme.colorScheme.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.isCategoryLocked &&
                                (widget.initialCategory == 'Passport' ||
                                    widget.initialCategory == null)
                            ? (widget.oldDocumentIdToReplace != null
                                  ? '${l10n.passport} ${l10n.change}'
                                  : l10n.saveYourPassport)
                            : l10n.addDocument,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Document Name (No autofocus to avoid animation lag)
                TextFormField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.words,
                  autofocus: false,
                  onChanged: (val) {
                    if (!widget.isCategoryLocked &&
                        _selectedCategory == 'Ticket' &&
                        _isPrivateTitle(val)) {
                      setState(() {
                        _selectedCategory = 'PrivatePhotos';
                        _selectedSubCategory = null;
                        _isSubCategoryExpanded = false;
                      });
                    }
                  },
                  decoration: InputDecoration(
                    labelText: l10n.documentName,
                    hintText: l10n.documentNameHint,
                    prefixIcon: const Icon(
                      Icons.description_outlined,
                      size: 20,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? l10n.documentName
                      : null,
                ),
                const SizedBox(height: 14),

                // Main Category Selector
                Text(
                  l10n.mainCategory,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                if (widget.isCategoryLocked)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(
                        alpha: isDark ? 0.15 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.35,
                        ),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.badge_outlined,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.idAndPassport,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.15,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.lock_rounded,
                                size: 10,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                l10n.pinnedBadge,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: categories.map((cat) {
                        final isSelected = _selectedCategory == cat['key'];
                        final color = cat['color'] as Color;

                        return Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: FilterChip(
                            selected: isSelected,
                            avatar: Icon(
                              cat['icon'] as IconData,
                              size: 16,
                              color: isSelected ? Colors.white : color,
                            ),
                            label: Text(cat['label'] as String),
                            selectedColor: color,
                            checkmarkColor: Colors.white,
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Colors.white
                                  : theme.colorScheme.onSurface,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: isSelected
                                    ? Colors.transparent
                                    : theme.colorScheme.outlineVariant,
                              ),
                            ),
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  final newCat = cat['key'] as String;
                                  final shouldUpdateTitle =
                                      _isDefaultCategoryTitle(
                                        _titleController.text,
                                        l10n,
                                      );
                                  _selectedCategory = newCat;
                                  if (_selectedCategory != 'Ticket') {
                                    _selectedSubCategory = null;
                                    _isSubCategoryExpanded = false;
                                  }
                                  if (shouldUpdateTitle) {
                                    _titleController.text =
                                        _getDefaultTitleForCategory(
                                          newCat,
                                          l10n,
                                          subCategory: _selectedSubCategory,
                                        );
                                  }
                                });
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                const SizedBox(height: 12),

                // Sub-category selector (Only shown for Biletler / Ticket category, compact & collapsible)
                if (!widget.isCategoryLocked &&
                    _selectedCategory == 'Ticket') ...[
                  _buildSubCategorySection(
                    theme: theme,
                    isDark: isDark,
                    l10n: l10n,
                    currentLocale: currentLocale,
                  ),
                  const SizedBox(height: 14),
                ],

                // Trip Association Dropdown
                if (tripState.trips.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: _selectedTripId,
                    isExpanded: true,
                    menuMaxHeight: 280,
                    borderRadius: BorderRadius.circular(16),
                    decoration: InputDecoration(
                      labelText: l10n.documentScope,
                      prefixIcon: const Icon(Icons.luggage_outlined, size: 20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(
                          l10n.generalDocumentAllTrips,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ...tripState.trips.map((trip) {
                        return DropdownMenuItem<String?>(
                          value: trip.id,
                          child: Text(
                            '✈️ ${trip.title} (${trip.destination})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }),
                    ],
                    onChanged: (val) {
                      setState(() => _selectedTripId = val);
                    },
                  ),
                  const SizedBox(height: 14),
                ],

                // Notes Input Field
                TextFormField(
                  controller: _notesController,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l10n.documentNotesLabel,
                    hintText: l10n.documentNotesHint,
                    prefixIcon: const Icon(Icons.note_alt_outlined, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Optional expiry date (drives the expiry badge and offline reminders)
                DocumentExpiryField(
                  value: _expiryDate,
                  onChanged: (date) => setState(() => _expiryDate = date),
                ),
                const SizedBox(height: 14),

                // Legal Compliance & Cloud Backup Notice
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.2),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.cloud_done_outlined,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.vaultCloudBackupNotice,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Source Options: Camera, Gallery, PDF/File
                Text(
                  l10n.uploadDocumentPrompt,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),

                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Camera
                      Expanded(
                        child: InkWell(
                          onTap: () => _pickAndSaveImage(ImageSource.camera),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.surfaceVariantDark
                                  : AppColors.surfaceVariantLight,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDark
                                    ? AppColors.outlineDark
                                    : AppColors.outlineLight,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.camera_alt_outlined,
                                  size: 20,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(height: 6),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    l10n.camera,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: theme.colorScheme.primary,
                                      fontWeight: FontWeight.w700,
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
                      const SizedBox(width: 8),

                      // Gallery
                      Expanded(
                        child: InkWell(
                          onTap: () => _pickAndSaveImage(ImageSource.gallery),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.surfaceVariantDark
                                  : AppColors.surfaceVariantLight,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDark
                                    ? AppColors.outlineDark
                                    : AppColors.outlineLight,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.photo_library_outlined,
                                  size: 20,
                                  color: theme.colorScheme.secondary,
                                ),
                                const SizedBox(height: 6),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    l10n.gallery,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: theme.colorScheme.secondary,
                                      fontWeight: FontWeight.w700,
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
                      const SizedBox(width: 8),

                      // PDF / Document File
                      Expanded(
                        child: InkWell(
                          onTap: _pickAndSaveFile,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: theme.colorScheme.primary.withValues(
                                    alpha: 0.3,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.picture_as_pdf_rounded,
                                  size: 20,
                                  color: Colors.white,
                                ),
                                const SizedBox(height: 6),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    l10n.pdfOrFile,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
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
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubCategorySection({
    required ThemeData theme,
    required bool isDark,
    required AppLocalizations l10n,
    required String currentLocale,
  }) {
    final hasSelection = _selectedSubCategory != null;

    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E293B).withValues(alpha: 0.6)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasSelection
              ? theme.colorScheme.primary.withValues(alpha: 0.35)
              : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Compact Header Bar (tappable to expand/collapse)
            InkWell(
              onTap: () {
                setState(() {
                  _isSubCategoryExpanded = !_isSubCategoryExpanded;
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.alt_route_rounded,
                      size: 18,
                      color: hasSelection
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              text: l10n.ticketTypeSubCategory,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface,
                              ),
                              children: [
                                TextSpan(
                                  text: ' ${_getOptionalSuffix(currentLocale)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: theme.colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.75),
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (!_isSubCategoryExpanded && !hasSelection) ...[
                            const SizedBox(height: 1),
                            Text(
                              _getNoneSubCategoryLabel(currentLocale),
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (hasSelection) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.25,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _getSubCategoryIcon(_selectedSubCategory!),
                              size: 13,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _getSubCategoryLabel(_selectedSubCategory!, l10n),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(width: 5),
                            GestureDetector(
                              key: const Key('clear_subcategory_button'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                setState(() {
                                  final shouldUpdateTitle =
                                      _isDefaultCategoryTitle(
                                        _titleController.text,
                                        l10n,
                                      );
                                  _selectedSubCategory = null;
                                  if (shouldUpdateTitle) {
                                    _titleController.text = l10n.tickets;
                                  }
                                });
                              },
                              child: Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    AnimatedRotation(
                      turns: _isSubCategoryExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Animated Collapsible Sub-category Selection Panel
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOutCubic,
              alignment: Alignment.topCenter,
              child: _isSubCategoryExpanded
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: isDark
                              ? Colors.white10
                              : const Color(0xFFE2E8F0),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              // Unspecified / General Option (Explicitly clears subcategory)
                              ChoiceChip(
                                avatar: Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 14,
                                  color: _selectedSubCategory == null
                                      ? Colors.white
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                                label: Text(
                                  _getNoneSubCategoryLabel(currentLocale),
                                ),
                                selected: _selectedSubCategory == null,
                                selectedColor: isDark
                                    ? const Color(0xFF334155)
                                    : const Color(0xFF64748B),
                                labelStyle: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _selectedSubCategory == null
                                      ? Colors.white
                                      : theme.colorScheme.onSurface,
                                ),
                                onSelected: (val) {
                                  if (val) {
                                    setState(() {
                                      final shouldUpdateTitle =
                                          _isDefaultCategoryTitle(
                                            _titleController.text,
                                            l10n,
                                          );
                                      _selectedSubCategory = null;
                                      if (shouldUpdateTitle) {
                                        _titleController.text = l10n.tickets;
                                      }
                                    });
                                  }
                                },
                              ),

                              // Ticket types
                              ..._ticketSubCategories.map((sub) {
                                final isSubSelected =
                                    _selectedSubCategory == sub;
                                return ChoiceChip(
                                  avatar: Icon(
                                    _getSubCategoryIcon(sub),
                                    size: 14,
                                    color: isSubSelected
                                        ? theme.colorScheme.onPrimary
                                        : theme.colorScheme.primary,
                                  ),
                                  label: Text(_getSubCategoryLabel(sub, l10n)),
                                  selected: isSubSelected,
                                  selectedColor: theme.colorScheme.primary,
                                  labelStyle: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: isSubSelected
                                        ? theme.colorScheme.onPrimary
                                        : theme.colorScheme.onSurface,
                                  ),
                                  onSelected: (val) {
                                    setState(() {
                                      _selectedSubCategory = val ? sub : null;
                                      final shouldUpdateTitle =
                                          _isDefaultCategoryTitle(
                                            _titleController.text,
                                            l10n,
                                          );
                                      if (shouldUpdateTitle) {
                                        if (val) {
                                          _titleController.text =
                                              _getSubCategoryLabel(sub, l10n);
                                        } else {
                                          _titleController.text = l10n.tickets;
                                        }
                                      }
                                    });
                                  },
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
