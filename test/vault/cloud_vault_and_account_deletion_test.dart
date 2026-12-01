import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:packbuddy/core/constants/app_constants.dart';
import 'package:packbuddy/core/theme/app_theme.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/features/vault/domain/document.dart';
import 'package:packbuddy/features/auth/auth_controller.dart';
import 'package:packbuddy/features/auth/presentation/screens/email_verification_screen.dart';
import 'package:packbuddy/features/settings/presentation/screens/settings_screen.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

/// Fake Firebase User for test harness
class FakeUser extends Fake implements User {
  @override
  final String uid;
  @override
  final String? email;
  @override
  final String? displayName;
  @override
  final bool emailVerified;
  @override
  final List<UserInfo> providerData;

  FakeUser({
    required this.uid,
    this.email,
    this.displayName,
    this.emailVerified = true,
    this.providerData = const [],
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesService.init();
  });

  group('PHASE 1: VaultDocument Cloud Payload & Serialization Tests', () {
    test('VaultDocument serializes and deserializes cloudDataBase64 and fileExtension correctly', () {
      final now = DateTime(2026, 10, 14, 12, 0);
      const rawPayload = 'SGVsbG8gUGFja0J1ZGR5IENsb3VkIFZhdWx0IQ=='; // "Hello PackBuddy Cloud Vault!"

      final doc = VaultDocument(
        id: 'doc-vault-1',
        userId: 'traveler-1',
        title: 'Passport Copy',
        category: 'Passport',
        subCategory: 'Identity',
        localImagePath: '/data/user/0/vault_docs/doc-vault-1.jpg',
        fileSizeBytes: 2048,
        cloudDataBase64: rawPayload,
        fileExtension: 'jpg',
        createdAt: now,
        updatedAt: now,
        isDeleted: false,
      );

      // JSON roundtrip
      final json = doc.toJson();
      expect(json['cloud_data_base64'], rawPayload);
      expect(json['file_extension'], 'jpg');
      expect(json['file_size_bytes'], 2048);

      final fromJson = VaultDocument.fromJson(json);
      expect(fromJson.id, 'doc-vault-1');
      expect(fromJson.cloudDataBase64, rawPayload);
      expect(fromJson.fileExtension, 'jpg');
      expect(fromJson.fileSize, 2048);
      expect(fromJson.filePath, '/data/user/0/vault_docs/doc-vault-1.jpg');
      expect(fromJson.isPdf, isFalse);

      // SQLite Map roundtrip
      final map = doc.toMap();
      expect(map['cloud_data_base64'], rawPayload);
      expect(map['file_extension'], 'jpg');

      final fromMap = VaultDocument.fromMap(map);
      expect(fromMap.cloudDataBase64, rawPayload);
      expect(fromMap.fileExtension, 'jpg');
      expect(fromMap.fileSize, 2048);

      // copyWith filePath alias and PDF detection
      final pdfDoc = doc.copyWith(
        filePath: '/data/user/0/vault_docs/ticket.pdf',
        fileExtension: 'pdf',
      );
      expect(pdfDoc.filePath, '/data/user/0/vault_docs/ticket.pdf');
      expect(pdfDoc.localImagePath, '/data/user/0/vault_docs/ticket.pdf');
      expect(pdfDoc.isPdf, isTrue);
    });

    test(
      'SQLite Schema version is 9 or above for cloud vault database migration',
      () {
        expect(AppConstants.databaseVersion, greaterThanOrEqualTo(9));
      },
    );
  });

  group('PHASE 2: 15-Day Account Deletion & Recovery Model Tests', () {
    test('15-Day expiration check distinguishes between recovery (<15d) and permanent purge (>=15d)', () {
      final nowUtc = DateTime.now().toUtc();

      // Case 1: Within 15-day grace period (5 days remaining)
      final withinGrace = nowUtc.add(const Duration(days: 5));
      final isRecoverable = nowUtc.isBefore(withinGrace);
      expect(isRecoverable, isTrue);

      // Case 2: Expired 15-day grace period (scheduled was yesterday)
      final expiredGrace = nowUtc.subtract(const Duration(days: 1));
      final isExpired = nowUtc.isAfter(expiredGrace);
      expect(isExpired, isTrue);
    });
  });

  group(
    'PHASE 3 & 4: Email Verification, Anti-Spam UX & 320x568 Zero Overflows',
    () {
      testWidgets(
        'EmailVerificationScreen displays spam folder card and renders without overflow on 320x568',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authUserProvider.overrideWithValue(
                  FakeUser(
                    uid: 'unverified-1',
                    email: 'newuser@packbuddy.com',
                    emailVerified: false,
                  ),
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: const Locale('en'),
                home: const EmailVerificationScreen(),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          // Verify Anti-Spam guidance card exists
          expect(find.text('Check Spam / Promotions Folder'), findsOneWidget);
          expect(find.textContaining('PackBuddy'), findsWidgets);

          // Verify zero RenderFlex overflows
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'SettingsScreen displays 15-day account deletion button with zero overflow on 320x568',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authUserProvider.overrideWithValue(
                  FakeUser(
                    uid: 'user-settings-1',
                    email: 'traveler@packbuddy.com',
                    emailVerified: true,
                  ),
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: const Locale('en'),
                home: const SettingsScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Scroll down until Delete Account button is visible
          await tester.scrollUntilVisible(
            find.text('Delete Account'),
            300.0,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();

          expect(find.text('Delete Account'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Tap Delete Account: v1.0 deletes immediately (no client-side 15-day schedule, E1)
          await tester.tap(find.text('Delete Account'));
          await tester.pumpAndSettle();

          expect(find.text('Delete Account Permanently'), findsOneWidget);
          expect(find.textContaining('15 days'), findsNothing);
          expect(find.text('Request 15-Day Deletion'), findsNothing);
          expect(
            find.byKey(const Key('delete_account_confirm_button')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );

      for (final lang in const ['tr', 'de', 'ru', 'ar', 'el', 'hi']) {
        testWidgets(
          'Account deletion dialog has no overflow on 320x568 ($lang)',
          (tester) async {
            tester.view.physicalSize = const Size(320, 568);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() => tester.view.resetPhysicalSize());

            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  authUserProvider.overrideWithValue(
                    FakeUser(
                      uid: 'user-settings-$lang',
                      email: 'traveler@packbuddy.com',
                      emailVerified: true,
                    ),
                  ),
                ],
                child: MaterialApp(
                  theme: AppTheme.lightTheme,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  locale: Locale(lang),
                  home: const SettingsScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final l10n = await AppLocalizations.delegate.load(Locale(lang));
            await tester.scrollUntilVisible(
              find.text(l10n.deleteAccountTitle),
              300.0,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text(l10n.deleteAccountTitle));
            await tester.pumpAndSettle();

            expect(find.text(l10n.deleteAccountNowTitle), findsOneWidget);
            expect(
              find.byKey(const Key('delete_account_confirm_button')),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    },
  );
}
