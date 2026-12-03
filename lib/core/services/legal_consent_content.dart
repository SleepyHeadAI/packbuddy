import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Representation of a summarized data & permission category
class LegalSummaryCategory {
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final List<String> bulletPoints;

  const LegalSummaryCategory({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.bulletPoints,
  });
}

class LegalArticle {
  final int number;
  final String title;
  final String content;

  const LegalArticle({
    required this.number,
    required this.title,
    required this.content,
  });
}

/// The consent screen's summary categories and full legal articles (texts live in the ARB files).
class LegalConsentContent {
  LegalConsentContent._();

  static const String privacyPolicyUrl = 'https://packbuddy.app/privacy';
  static const String termsOfServiceUrl = 'https://packbuddy.app/terms';

  static List<LegalSummaryCategory> categories(AppLocalizations l) => [
    LegalSummaryCategory(
      icon: Icons.badge_outlined,
      accentColor: const Color(0xFF2563EB),
      title: l.legalCategory1Title,
      subtitle: l.legalCategory1Subtitle,
      bulletPoints: [
        l.legalCategory1Bullet1,
        l.legalCategory1Bullet2,
        l.legalCategory1Bullet3,
      ],
    ),
    LegalSummaryCategory(
      icon: Icons.luggage_outlined,
      accentColor: const Color(0xFF0D9488),
      title: l.legalCategory2Title,
      subtitle: l.legalCategory2Subtitle,
      bulletPoints: [
        l.legalCategory2Bullet1,
        l.legalCategory2Bullet2,
        l.legalCategory2Bullet3,
        l.legalCategory2Bullet4,
      ],
    ),
    LegalSummaryCategory(
      icon: Icons.lock_outline_rounded,
      accentColor: const Color(0xFFD97706),
      title: l.legalCategory3Title,
      subtitle: l.legalCategory3Subtitle,
      bulletPoints: [
        l.legalCategory3Bullet1,
        l.legalCategory3Bullet2,
        l.legalCategory3Bullet3,
        l.legalCategory3Bullet4,
      ],
    ),
    LegalSummaryCategory(
      icon: Icons.fingerprint_rounded,
      accentColor: const Color(0xFF10B981),
      title: l.legalCategory4Title,
      subtitle: l.legalCategory4Subtitle,
      bulletPoints: [
        l.legalCategory4Bullet1,
        l.legalCategory4Bullet2,
        l.legalCategory4Bullet3,
      ],
    ),
    LegalSummaryCategory(
      icon: Icons.perm_device_information_rounded,
      accentColor: const Color(0xFF6366F1),
      title: l.legalCategory5Title,
      subtitle: l.legalCategory5Subtitle,
      bulletPoints: [
        l.legalCategory5Bullet1,
        l.legalCategory5Bullet2,
        l.legalCategory5Bullet3,
        l.legalCategory5Bullet4,
      ],
    ),
    LegalSummaryCategory(
      icon: Icons.language_rounded,
      accentColor: const Color(0xFF8B5CF6),
      title: l.legalCategory6Title,
      subtitle: l.legalCategory6Subtitle,
      bulletPoints: [l.legalCategory6Bullet1, l.legalCategory6Bullet2],
    ),
    LegalSummaryCategory(
      icon: Icons.analytics_outlined,
      accentColor: const Color(0xFFEC4899),
      title: l.legalCategory7Title,
      subtitle: l.legalCategory7Subtitle,
      bulletPoints: [
        l.legalCategory7Bullet1,
        l.legalCategory7Bullet2,
        l.legalCategory7Bullet3,
      ],
    ),
    LegalSummaryCategory(
      icon: Icons.security_update_good_rounded,
      accentColor: const Color(0xFF059669),
      title: l.legalCategory8Title,
      subtitle: l.legalCategory8Subtitle,
      bulletPoints: [
        l.legalCategory8Bullet1,
        l.legalCategory8Bullet2,
        l.legalCategory8Bullet3,
      ],
    ),
  ];

  static List<LegalArticle> articles(AppLocalizations l) => [
    LegalArticle(
      number: 1,
      title: l.legalArticle1Title,
      content: l.legalArticle1Content,
    ),
    LegalArticle(
      number: 2,
      title: l.legalArticle2Title,
      content: l.legalArticle2Content,
    ),
    LegalArticle(
      number: 3,
      title: l.legalArticle3Title,
      content: l.legalArticle3Content,
    ),
    LegalArticle(
      number: 4,
      title: l.legalArticle4Title,
      content: l.legalArticle4Content,
    ),
    LegalArticle(
      number: 5,
      title: l.legalArticle5Title,
      content: l.legalArticle5Content,
    ),
    LegalArticle(
      number: 6,
      title: l.legalArticle6Title,
      content: l.legalArticle6Content,
    ),
    LegalArticle(
      number: 7,
      title: l.legalArticle7Title,
      content: l.legalArticle7Content,
    ),
    LegalArticle(
      number: 8,
      title: l.legalArticle8Title,
      content: l.legalArticle8Content,
    ),
    LegalArticle(
      number: 9,
      title: l.legalArticle9Title,
      content: l.legalArticle9Content,
    ),
    LegalArticle(
      number: 10,
      title: l.legalArticle10Title,
      content: l.legalArticle10Content,
    ),
  ];
}
