import 'package:flutter/material.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/core/theme/app_icons.dart';

/// Helper and metadata resolver for baggage / luggage tags
class PackingTagHelper {
  static const String tagCarryOn = 'CARRY-ON';
  static const String tagCabinOnly = 'CABIN ONLY';
  static const String tagCheckIn = 'CHECK-IN';
  static const String tagEssential = 'ESSENTIAL';

  static const List<String> standardTags = [
    tagCarryOn,
    tagCabinOnly,
    tagCheckIn,
    tagEssential,
  ];

  /// Full localized label for dropdown menus and item dialogs
  static String getLocalizedTag(String rawTag, String langCode) {
    final code = langCode.toLowerCase();
    final isTr = code.startsWith('tr');
    final isDe = code.startsWith('de');
    final isFr = code.startsWith('fr');
    final isEs = code.startsWith('es');
    final isRu = code.startsWith('ru');
    final isIt = code.startsWith('it');
    final isPt = code.startsWith('pt');
    final isNl = code.startsWith('nl');
    final isPl = code.startsWith('pl');
    final isSv = code.startsWith('sv');
    final isAr = code.startsWith('ar');
    final isJa = code.startsWith('ja');
    final isKo = code.startsWith('ko');
    final isZh = code.startsWith('zh');
    final isHi = code.startsWith('hi');
    final isId = code.startsWith('id');
    final isTh = code.startsWith('th');
    final isVi = code.startsWith('vi');
    final isEl = code.startsWith('el');

    final normalized = rawTag.trim().toUpperCase();

    if (normalized == tagCarryOn ||
        normalized == 'CARRY_ON' ||
        normalized == 'CABIN' ||
        normalized == 'KABIN') {
      if (isTr) return 'Kabin Bagajı';
      if (isDe) return 'Handgepäck';
      if (isFr) return 'Bagage Cabine';
      if (isEs) return 'Equipaje de Mano';
      if (isIt) return 'Bagaglio a Mano';
      if (isRu) return 'Ручная кладь';
      if (isPt) return 'Bagagem de Mão';
      if (isNl) return 'Handbagage';
      if (isPl) return 'Bagaż Podręczny';
      if (isSv) return 'Handbagage';
      if (isAr) return 'حقيبة المقصورة';
      if (isJa) return '機内持ち込み手荷物';
      if (isKo) return '기내 수하물';
      if (isZh) return '随身登机箱';
      if (isHi) return 'केबिन बैगेज';
      if (isId) return 'Bagasi Kabin';
      if (isTh) return 'สัมภาระถือขึ้นเครื่อง';
      if (isVi) return 'Hành lý xách tay';
      if (isEl) return 'Χειραποσκευή Καμπίνας';
      return 'Carry-On (Cabin)';
    }

    if (normalized == tagCabinOnly ||
        normalized == 'PERSONAL' ||
        normalized == 'KIŞISEL' ||
        normalized == 'KISISEL') {
      if (isTr) return 'Kişisel Eşya';
      if (isDe) return 'Persönlicher Gegenstand';
      if (isFr) return 'Accessoire Personnel';
      if (isEs) return 'Artículo Personal';
      if (isIt) return 'Oggetto Personale';
      if (isRu) return 'Личная вещь';
      if (isPt) return 'Item Pessoal';
      if (isNl) return 'Persoonlijk Item';
      if (isPl) return 'Przedmiot Osobisty';
      if (isSv) return 'Personlig Sak';
      if (isAr) return 'أغراض شخصية';
      if (isJa) return '身の回り品';
      if (isKo) return '개인 소지품';
      if (isZh) return '随身小包';
      if (isHi) return 'व्यक्तिगत वस्तु';
      if (isId) return 'Barang Pribadi';
      if (isTh) return 'ของใช้ส่วนตัว';
      if (isVi) return 'Đồ dùng cá nhân';
      if (isEl) return 'Προσωπικό Αντικείμενο';
      return 'Personal Item';
    }

    if (normalized == tagCheckIn ||
        normalized == 'CHECK_IN' ||
        normalized == 'CHECKED' ||
        normalized == 'CARGO' ||
        normalized == 'UÇAK ALTI') {
      if (isTr) return 'Uçak Altı (Kargo Bagajı)';
      if (isDe) return 'Aufgabegepäck (Kargo)';
      if (isFr) return 'Bagage en Soute';
      if (isEs) return 'Equipaje Facturado';
      if (isIt) return 'Bagaglio da Stiva';
      if (isRu) return 'Регистрируемый багаж';
      if (isPt) return 'Bagagem de Porão';
      if (isNl) return 'Ruimbagage (Inchecken)';
      if (isPl) return 'Bagaż Rejestrowany';
      if (isSv) return 'Incheckat bagage';
      if (isAr) return 'أمتعة مسجلة (شحن)';
      if (isJa) return '受託手荷物（預け入れ）';
      if (isKo) return '위탁 수하물 (화물)';
      if (isZh) return '托运行李';
      if (isHi) return 'चेक-इन सामान';
      if (isId) return 'Bagasi Terdaftar (Kargo)';
      if (isTh) return 'สัมภาระโหลดใต้เครื่อง';
      if (isVi) return 'Hành lý ký gửi';
      if (isEl) return 'Παραδοτέα Αποσκευή';
      return 'Checked Baggage (Cargo)';
    }

    if (normalized == tagEssential ||
        normalized == 'ÖNEMLI' ||
        normalized == 'ONEMLI') {
      if (isTr) return 'Önemli / Yanına Al';
      if (isDe) return 'Wichtig / Immer dabei';
      if (isFr) return 'Essentiel / Sur soi';
      if (isEs) return 'Esencial / Conmigo';
      if (isIt) return 'Essenziale / Con sé';
      if (isRu) return 'Важное / С собой';
      if (isPt) return 'Essencial / Sempre comigo';
      if (isNl) return 'Belangrijk / Bij de hand';
      if (isPl) return 'Niezbędne / Przy sobie';
      if (isSv) return 'Viktigt / Alltid med';
      if (isAr) return 'مهم / دائمًا معي';
      if (isJa) return '重要 / 常時携帯';
      if (isKo) return '중요 / 필수 소지';
      if (isZh) return '重要 / 随身携带';
      if (isHi) return 'महत्वपूर्ण / हमेशा साथ रखें';
      if (isId) return 'Penting / Selalu Dibawa';
      if (isTh) return 'จำเป็น / พกติดตัวเสมอ';
      if (isVi) return 'Quan trọng / Luôn mang theo';
      if (isEl) return 'Σημαντικό / Πάντα μαζί';
      return 'Essential / Always With Me';
    }

    return rawTag;
  }

  /// Compact short label for mini badges inside packing list item tiles
  static String getShortTag(String rawTag, String langCode) {
    final code = langCode.toLowerCase();
    final isTr = code.startsWith('tr');
    final isDe = code.startsWith('de');
    final isFr = code.startsWith('fr');
    final isEs = code.startsWith('es');
    final isRu = code.startsWith('ru');
    final isIt = code.startsWith('it');
    final isPt = code.startsWith('pt');
    final isNl = code.startsWith('nl');
    final isPl = code.startsWith('pl');
    final isSv = code.startsWith('sv');
    final isAr = code.startsWith('ar');
    final isJa = code.startsWith('ja');
    final isKo = code.startsWith('ko');
    final isZh = code.startsWith('zh');
    final isHi = code.startsWith('hi');
    final isId = code.startsWith('id');
    final isTh = code.startsWith('th');
    final isVi = code.startsWith('vi');
    final isEl = code.startsWith('el');

    final normalized = rawTag.trim().toUpperCase();

    if (normalized == tagCarryOn ||
        normalized == 'CARRY_ON' ||
        normalized == 'CABIN' ||
        normalized == 'KABIN') {
      if (isTr) return 'Kabin';
      if (isDe) return 'Kabine';
      if (isFr) return 'Cabine';
      if (isEs) return 'Cabina';
      if (isIt) return 'Cabina';
      if (isRu) return 'Кабина';
      if (isPt) return 'Cabine';
      if (isNl) return 'Handbagage';
      if (isPl) return 'Kabina';
      if (isSv) return 'Kabin';
      if (isAr) return 'المقصورة';
      if (isJa) return '機内';
      if (isKo) return '기내';
      if (isZh) return '登机';
      if (isHi) return 'केबिन';
      if (isId) return 'Kabin';
      if (isTh) return 'ถือขึ้นเครื่อง';
      if (isVi) return 'Xách tay';
      if (isEl) return 'Καμπίνα';
      return 'Cabin';
    }

    if (normalized == tagCabinOnly ||
        normalized == 'PERSONAL' ||
        normalized == 'KIŞISEL' ||
        normalized == 'KISISEL') {
      if (isTr) return 'Kişisel';
      if (isDe) return 'Persönlich';
      if (isFr) return 'Personnel';
      if (isEs) return 'Personal';
      if (isIt) return 'Personale';
      if (isRu) return 'Личное';
      if (isPt) return 'Pessoal';
      if (isNl) return 'Persoonlijk';
      if (isPl) return 'Osobisty';
      if (isSv) return 'Personlig';
      if (isAr) return 'شخصي';
      if (isJa) return '身の回り品';
      if (isKo) return '개인';
      if (isZh) return '随身';
      if (isHi) return 'व्यक्तिगत';
      if (isId) return 'Pribadi';
      if (isTh) return 'ส่วนตัว';
      if (isVi) return 'Cá nhân';
      if (isEl) return 'Προσωπικό';
      return 'Personal';
    }

    if (normalized == tagCheckIn ||
        normalized == 'CHECK_IN' ||
        normalized == 'CHECKED' ||
        normalized == 'CARGO' ||
        normalized == 'UÇAK ALTI') {
      if (isTr) return 'Uçak Altı';
      if (isDe) return 'Aufgabe';
      if (isFr) return 'En Soute';
      if (isEs) return 'Facturado';
      if (isIt) return 'Stiva';
      if (isRu) return 'Багаж';
      if (isPt) return 'Porão';
      if (isNl) return 'Ruim';
      if (isPl) return 'Rejestrowany';
      if (isSv) return 'Incheckat';
      if (isAr) return 'الأمتعة';
      if (isJa) return '受託';
      if (isKo) return '위탁';
      if (isZh) return '托运';
      if (isHi) return 'चेक-इन';
      if (isId) return 'Bagasi';
      if (isTh) return 'โหลดใต้เครื่อง';
      if (isVi) return 'Ký gửi';
      if (isEl) return 'Αποσκευή';
      return 'Checked';
    }

    if (normalized == tagEssential ||
        normalized == 'ÖNEMLI' ||
        normalized == 'ONEMLI') {
      if (isTr) return 'Önemli';
      if (isDe) return 'Wichtig';
      if (isFr) return 'Essentiel';
      if (isEs) return 'Esencial';
      if (isIt) return 'Essenziale';
      if (isRu) return 'Важно';
      if (isPt) return 'Essencial';
      if (isNl) return 'Belangrijk';
      if (isPl) return 'Ważne';
      if (isSv) return 'Viktigt';
      if (isAr) return 'مهم';
      if (isJa) return '重要';
      if (isKo) return '중요';
      if (isZh) return '重要';
      if (isHi) return 'महत्वपूर्ण';
      if (isId) return 'Penting';
      if (isTh) return 'สำคัญ';
      if (isVi) return 'Quan trọng';
      if (isEl) return 'Σημαντικό';
      return 'Essential';
    }

    return rawTag;
  }

  static IconData getTagIcon(String rawTag) {
    final normalized = rawTag.trim().toUpperCase();
    if (normalized == tagCarryOn ||
        normalized == 'CARRY_ON' ||
        normalized == 'CABIN' ||
        normalized == 'KABIN') {
      return AppIcons.luggage;
    }
    if (normalized == tagCabinOnly ||
        normalized == 'PERSONAL' ||
        normalized == 'KIŞISEL' ||
        normalized == 'KISISEL') {
      return AppIcons.backpack;
    }
    if (normalized == tagCheckIn ||
        normalized == 'CHECK_IN' ||
        normalized == 'CHECKED' ||
        normalized == 'CARGO' ||
        normalized == 'UÇAK ALTI') {
      return AppIcons.flightTakeoff;
    }
    if (normalized == tagEssential ||
        normalized == 'ÖNEMLI' ||
        normalized == 'ONEMLI') {
      return AppIcons.star;
    }
    return AppIcons.checklist;
  }

  static Color getTagColor(String rawTag, bool isDark) {
    final normalized = rawTag.trim().toUpperCase();
    if (normalized == tagCarryOn ||
        normalized == 'CARRY_ON' ||
        normalized == 'CABIN' ||
        normalized == 'KABIN') {
      return isDark ? AppColors.primaryAmber : AppColors.primaryLight;
    }
    if (normalized == tagCabinOnly ||
        normalized == 'PERSONAL' ||
        normalized == 'KIŞISEL' ||
        normalized == 'KISISEL') {
      return isDark ? const Color(0xFF94A3B8) : AppColors.tertiaryLight;
    }
    if (normalized == tagCheckIn ||
        normalized == 'CHECK_IN' ||
        normalized == 'CHECKED' ||
        normalized == 'CARGO' ||
        normalized == 'UÇAK ALTI') {
      return isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    }
    if (normalized == tagEssential ||
        normalized == 'ÖNEMLI' ||
        normalized == 'ONEMLI') {
      return isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
    }
    return isDark ? AppColors.primaryAmber : AppColors.primaryLight;
  }

  static Color getTagBgColor(String rawTag, bool isDark) {
    final normalized = rawTag.trim().toUpperCase();
    if (normalized == tagCarryOn ||
        normalized == 'CARRY_ON' ||
        normalized == 'CABIN' ||
        normalized == 'KABIN') {
      return isDark
          ? AppColors.primaryContainerDark.withValues(alpha: 0.35)
          : AppColors.primaryContainerLight.withValues(alpha: 0.35);
    }
    if (normalized == tagCabinOnly ||
        normalized == 'PERSONAL' ||
        normalized == 'KIŞISEL' ||
        normalized == 'KISISEL') {
      return isDark
          ? Colors.white.withValues(alpha: 0.05)
          : const Color(0xFFF1F5F9);
    }
    if (normalized == tagCheckIn ||
        normalized == 'CHECK_IN' ||
        normalized == 'CHECKED' ||
        normalized == 'CARGO' ||
        normalized == 'UÇAK ALTI') {
      return isDark
          ? const Color(0xFF0369A1).withValues(alpha: 0.22)
          : const Color(0xFFF0F9FF);
    }
    if (normalized == tagEssential ||
        normalized == 'ÖNEMLI' ||
        normalized == 'ONEMLI') {
      return isDark
          ? const Color(0xFFDC2626).withValues(alpha: 0.15)
          : const Color(0xFFFEE2E2);
    }
    return isDark
        ? AppColors.surfaceVariantDark
        : AppColors.surfaceVariantLight;
  }

  static Color getTagBorderColor(String rawTag, bool isDark) {
    final normalized = rawTag.trim().toUpperCase();
    if (normalized == tagCarryOn ||
        normalized == 'CARRY_ON' ||
        normalized == 'CABIN' ||
        normalized == 'KABIN') {
      return isDark
          ? AppColors.primaryDark.withValues(alpha: 0.5)
          : AppColors.primaryLight.withValues(alpha: 0.35);
    }
    if (normalized == tagCabinOnly ||
        normalized == 'PERSONAL' ||
        normalized == 'KIŞISEL' ||
        normalized == 'KISISEL') {
      return isDark ? AppColors.outlineDark : AppColors.outlineLight;
    }
    if (normalized == tagCheckIn ||
        normalized == 'CHECK_IN' ||
        normalized == 'CHECKED' ||
        normalized == 'CARGO' ||
        normalized == 'UÇAK ALTI') {
      return isDark
          ? const Color(0xFF38BDF8).withValues(alpha: 0.4)
          : const Color(0xFFBAE6FD);
    }
    if (normalized == tagEssential ||
        normalized == 'ÖNEMLI' ||
        normalized == 'ONEMLI') {
      return isDark
          ? const Color(0xFFDC2626).withValues(alpha: 0.5)
          : const Color(0xFFDC2626).withValues(alpha: 0.35);
    }
    return isDark ? AppColors.outlineDark : AppColors.outlineLight;
  }
}
