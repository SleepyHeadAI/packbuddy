import 'package:flutter/material.dart';
import 'package:packbuddy/core/theme/app_colors.dart';
import 'package:packbuddy/features/budget/presentation/screens/widgets/budget_analytics_card.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

Color expenseCategoryColor(String category) {
  return BudgetAnalyticsCard.getCategoryColor(category);
}

IconData expenseCategoryIcon(String category) {
  return BudgetAnalyticsCard.getCategoryIcon(category);
}

String canonicalExpenseCategoryKey(String category) {
  final cat = category.toLowerCase().trim();
  if (cat.contains('food') || cat.contains('yemek')) return 'Food';
  if (cat.contains('transport') || cat.contains('ulaşım')) return 'Transport';
  if (cat.contains('accommodation') ||
      cat.contains('konaklama') ||
      cat.contains('otel')) {
    return 'Accommodation';
  }
  if (cat.contains('entertainment') ||
      cat.contains('eğlence') ||
      cat.contains('aktivite')) {
    return 'Entertainment';
  }
  if (cat.contains('shopping') || cat.contains('alışveriş')) {
    return 'Shopping';
  }
  if (cat == 'other' || cat == 'diğer') return 'Other';
  return category.isNotEmpty ? category : 'Other';
}

String canonicalPaymentMethodKey(String? method) {
  if (method == null || method.trim().isEmpty) return 'Other';
  final m = method.toLowerCase().replaceAll(' ', '');
  if (m.contains('credit') || m.contains('kredi')) return 'CreditCard';
  if (m.contains('cash') || m.contains('nakit')) return 'Cash';
  if (m.contains('debit') || m.contains('banka')) return 'DebitCard';
  if (m.contains('wallet') || m.contains('cüzdan')) return 'DigitalWallet';
  if (m.contains('online')) return 'Online';
  if (m == 'other' || m == 'diğer') return 'Other';
  return method;
}

Color paymentMethodColor(String? method) {
  final m = method?.toLowerCase().replaceAll(' ', '') ?? '';
  if (m.contains('credit') || m.contains('kredi')) {
    return const Color(0xFF0EA5E9); // Sky blue
  } else if (m.contains('cash') || m.contains('nakit')) {
    return AppColors.primaryAmber; // Amber
  } else if (m.contains('debit') || m.contains('banka')) {
    return const Color(0xFF10B981); // Emerald
  } else if (m.contains('wallet') || m.contains('cüzdan')) {
    return const Color(0xFF8B5CF6); // Purple
  } else if (m.contains('online')) {
    return const Color(0xFF06B6D4); // Cyan
  } else {
    return const Color(0xFF64748B); // Slate
  }
}

IconData paymentMethodIcon(String? method) {
  final m = method?.toLowerCase().replaceAll(' ', '') ?? '';
  if (m.contains('credit') || m.contains('kredi')) {
    return Icons.credit_card_rounded;
  } else if (m.contains('cash') || m.contains('nakit')) {
    return Icons.payments_outlined;
  } else if (m.contains('debit') || m.contains('banka')) {
    return Icons.account_balance_wallet_outlined;
  } else if (m.contains('wallet') || m.contains('cüzdan')) {
    return Icons.contactless_outlined;
  } else if (m.contains('online')) {
    return Icons.language_rounded;
  } else {
    return Icons.payment_rounded;
  }
}

String formatPaymentMethod(String? method, AppLocalizations l10n) {
  if (method == null || method.trim().isEmpty) return l10n.other;
  final m = method.toLowerCase().replaceAll(' ', '');
  if (m.contains('credit') || m.contains('kredi')) {
    return l10n.creditCard;
  } else if (m.contains('cash') || m.contains('nakit')) {
    return l10n.cash;
  } else if (m.contains('debit') || m.contains('banka')) {
    return l10n.debitCard;
  } else if (m.contains('wallet') || m.contains('cüzdan')) {
    return l10n.digitalWallet;
  } else if (m.contains('online')) {
    return l10n.onlinePayment;
  } else if (m == 'other' || m == 'diğer') {
    return l10n.other;
  } else {
    return method;
  }
}

String formatExpenseCountLabel(int count, BuildContext context) {
  final lang = Localizations.localeOf(context).languageCode;
  switch (lang) {
    case 'tr':
      return '$count harcama';
    case 'de':
      return '$count ${count == 1 ? 'Ausgabe' : 'Ausgaben'}';
    case 'fr':
      return '$count ${count == 1 ? 'dépense' : 'dépenses'}';
    case 'es':
      return '$count ${count == 1 ? 'gasto' : 'gastos'}';
    case 'it':
      return '$count ${count == 1 ? 'spesa' : 'spese'}';
    case 'pt':
      return '$count ${count == 1 ? 'despesa' : 'despesas'}';
    case 'ru':
      return '$count ${count == 1 ? 'расход' : 'расходов'}';
    case 'nl':
      return '$count ${count == 1 ? 'uitgave' : 'uitgaven'}';
    case 'sv':
      return '$count ${count == 1 ? 'utgift' : 'utgifter'}';
    case 'pl':
      return '$count ${count == 1 ? 'wydatek' : 'wydatków'}';
    case 'id':
      return '$count pengeluaran';
    case 'vi':
      return '$count khoản chi';
    case 'el':
      return '$count έξοδα';
    case 'ar':
      return '$count مصاريف';
    case 'zh':
      return '$count 笔支出';
    case 'ja':
      return '$count 件の支出';
    case 'ko':
      return '$count건 지출';
    case 'hi':
      return '$count खर्च';
    case 'th':
      return '$count รายการ';
    case 'en':
    default:
      return '$count ${count == 1 ? 'expense' : 'expenses'}';
  }
}
