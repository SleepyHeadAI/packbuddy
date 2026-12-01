// Phase 7: Google Play in-app updates driven by Remote Config thresholds — immediate below
// `update_min_build`, flexible below `update_recommended_build`, fail-open everywhere else.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:packbuddy/core/services/app_update_service.dart';
import 'package:packbuddy/core/services/remote_config_service.dart';
import 'package:packbuddy/core/widgets/app_update_gate.dart';
import 'package:packbuddy/l10n/app_localizations.dart';

class _FakePlay extends PlayUpdateClient {
  _FakePlay({
    this.build = 100,
    this.availability = UpdateAvailability.updateAvailable,
    this.immediateAllowed = true,
    this.flexibleAllowed = true,
    this.immediateResult = AppUpdateResult.success,
    this.flexibleResult = AppUpdateResult.success,
    this.checkError,
  });

  final int build;
  final UpdateAvailability availability;
  final bool immediateAllowed;
  final bool flexibleAllowed;
  final AppUpdateResult immediateResult;
  final AppUpdateResult flexibleResult;
  final Object? checkError;
  final calls = <String>[];

  @override
  Future<int> currentBuild() async => build;

  @override
  Future<AppUpdateInfo> checkForUpdate() async {
    calls.add('check');
    if (checkError != null) throw checkError!;
    return AppUpdateInfo(
      updateAvailability: availability,
      immediateUpdateAllowed: immediateAllowed,
      immediateAllowedPreconditions: null,
      flexibleUpdateAllowed: flexibleAllowed,
      flexibleAllowedPreconditions: null,
      availableVersionCode: 200,
      installStatus: InstallStatus.unknown,
      packageName: PlayUpdateClient.packageName,
      clientVersionStalenessDays: 1,
      updatePriority: 0,
    );
  }

  @override
  Future<AppUpdateResult> performImmediateUpdate() async {
    calls.add('immediate');
    return immediateResult;
  }

  @override
  Future<AppUpdateResult> startFlexibleUpdate() async {
    calls.add('flexible');
    return flexibleResult;
  }

  @override
  Future<void> completeFlexibleUpdate() async => calls.add('complete');

  @override
  Future<void> openStore() async => calls.add('store');
}

class _FixedController extends AppUpdateController {
  _FixedController(AppUpdateStatus status, _FakePlay play)
    : super(client: play, isAndroid: false) {
    state = status;
  }
}

void main() {
  final config = RemoteConfigService.instance;
  tearDown(() => config.setRemoteValuesForTesting({}));

  void thresholds({int min = 0, int recommended = 0}) =>
      config.setRemoteValuesForTesting({
        'update_min_build': '$min',
        'update_recommended_build': '$recommended',
      });

  Future<(AppUpdateStatus, List<String>)> run(
    _FakePlay play, {
    bool isAndroid = true,
  }) async {
    final controller = AppUpdateController(client: play, isAndroid: isAndroid);
    addTearDown(controller.dispose);
    await controller.check();
    return (controller.state, play.calls);
  }

  group('updateRequirementFor', () {
    test(
      'immediate below the minimum, flexible below the recommended build',
      () {
        UpdateRequirement need(int build) => updateRequirementFor(
          build: build,
          minBuild: 10,
          recommendedBuild: 20,
        );
        expect(need(9), UpdateRequirement.immediate);
        expect(need(10), UpdateRequirement.flexible);
        expect(need(19), UpdateRequirement.flexible);
        expect(need(20), UpdateRequirement.none);
        expect(
          need(0),
          UpdateRequirement.none,
          reason: 'unknown build (debug / tests) never updates',
        );
        expect(
          updateRequirementFor(build: 5, minBuild: 0, recommendedBuild: 0),
          UpdateRequirement.none,
        );
      },
    );
  });

  group(
    'fail-open: the app is never blocked without a confirmed Play update',
    () {
      test(
        'default thresholds (offline first launch) skip Play entirely',
        () async {
          final (status, calls) = await run(_FakePlay(build: 1));
          expect(status, AppUpdateStatus.idle);
          expect(calls, isEmpty);
        },
      );

      test('non-Android platforms never check', () async {
        thresholds(min: 500);
        final (status, calls) = await run(
          _FakePlay(build: 1),
          isAndroid: false,
        );
        expect(status, AppUpdateStatus.idle);
        expect(calls, isEmpty);
      });

      for (final error in [
        PlatformException(
          code: 'ERROR_API_NOT_AVAILABLE',
          message: 'Google Play is not available',
        ),
        MissingPluginException('no plugin in tests'),
        TimeoutException('offline'),
      ]) {
        test(
          'no Play / offline (${error.runtimeType}) keeps the app usable',
          () async {
            thresholds(min: 500);
            final (status, _) = await run(
              _FakePlay(build: 1, checkError: error),
            );
            expect(status, AppUpdateStatus.idle);
          },
        );
      }

      test(
        'Play has no update for this device yet (staged rollout): no block',
        () async {
          thresholds(min: 500);
          final (status, calls) = await run(
            _FakePlay(
              build: 1,
              availability: UpdateAvailability.updateNotAvailable,
            ),
          );
          expect(status, AppUpdateStatus.idle);
          expect(calls, ['check']);
        },
      );

      test('a build at or above both thresholds never asks Play', () async {
        thresholds(min: 100, recommended: 100);
        final (status, calls) = await run(_FakePlay(build: 100));
        expect(status, AppUpdateStatus.idle);
        expect(calls, isEmpty);
      });
    },
  );

  group('immediate update below update_min_build', () {
    setUp(() => thresholds(min: 500, recommended: 600));

    test(
      'the Play immediate flow runs; success leaves the app to Play',
      () async {
        final (status, calls) = await run(_FakePlay(build: 400));
        expect(calls, ['check', 'immediate']);
        expect(status, AppUpdateStatus.idle);
      },
    );

    test('declined or failed: the blocking screen appears', () async {
      for (final result in [
        AppUpdateResult.userDeniedUpdate,
        AppUpdateResult.inAppUpdateFailed,
      ]) {
        final (status, _) = await run(
          _FakePlay(build: 400, immediateResult: result),
        );
        expect(status, AppUpdateStatus.required, reason: '$result');
      }
    });

    test(
      'immediate not allowed by Play: blocked with the store as the way out',
      () async {
        final (status, calls) = await run(
          _FakePlay(build: 400, immediateAllowed: false),
        );
        expect(status, AppUpdateStatus.required);
        expect(calls, ['check']);
      },
    );

    test(
      '"Update now" retries Play, then falls back to the store listing',
      () async {
        final denied = _FakePlay(
          build: 400,
          immediateResult: AppUpdateResult.userDeniedUpdate,
        );
        await AppUpdateController(client: denied, isAndroid: true).updateNow();
        expect(denied.calls, ['check', 'immediate', 'store']);

        final noPlay = _FakePlay(
          build: 400,
          checkError: PlatformException(code: 'x'),
        );
        await AppUpdateController(client: noPlay, isAndroid: true).updateNow();
        expect(noPlay.calls, ['check', 'store']);

        final accepted = _FakePlay(build: 400);
        await AppUpdateController(
          client: accepted,
          isAndroid: true,
        ).updateNow();
        expect(accepted.calls, ['check', 'immediate']);
      },
    );
  });

  group('flexible update below update_recommended_build', () {
    setUp(() => thresholds(min: 100, recommended: 600));

    test('download completes: the restart banner is offered', () async {
      final (status, calls) = await run(_FakePlay(build: 400));
      expect(calls, ['check', 'flexible']);
      expect(status, AppUpdateStatus.ready);
    });

    test('declined or not allowed: nothing is shown', () async {
      expect(
        (await run(
          _FakePlay(
            build: 400,
            flexibleResult: AppUpdateResult.userDeniedUpdate,
          ),
        )).$1,
        AppUpdateStatus.idle,
      );
      expect(
        (await run(_FakePlay(build: 400, flexibleAllowed: false))).$1,
        AppUpdateStatus.idle,
      );
    });

    test('restart installs the downloaded update', () async {
      final play = _FakePlay(build: 400);
      final controller = AppUpdateController(client: play, isAndroid: true);
      await controller.check();
      await controller.restartToUpdate();
      expect(play.calls.last, 'complete');
    });
  });

  group('AppUpdateGate UI: 20 languages, 320x568, RTL', () {
    Future<_FakePlay> pump(
      WidgetTester tester,
      Locale locale,
      AppUpdateStatus status,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final play = _FakePlay(
        build: 400,
        immediateResult: AppUpdateResult.userDeniedUpdate,
      );
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(), // fresh overrides per pump
          overrides: [
            appUpdateControllerProvider.overrideWith(
              (ref) => _FixedController(status, play),
            ),
          ],
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => AppUpdateGate(child: child!),
            home: const Scaffold(body: Center(child: Text('home'))),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return play;
    }

    testWidgets(
      'blocking screen renders without overflow and covers the app in every language',
      (tester) async {
        for (final locale in AppLocalizations.supportedLocales) {
          await pump(tester, locale, AppUpdateStatus.required);
          final l10n = lookupAppLocalizations(locale);
          expect(
            find.text(l10n.updateRequiredTitle),
            findsOneWidget,
            reason: '$locale',
          );
          expect(
            find.text(l10n.updateNowButton),
            findsOneWidget,
            reason: '$locale',
          );
          expect(
            find.text('home').hitTestable(),
            findsNothing,
            reason: 'the app behind is not reachable',
          );
          expect(tester.takeException(), isNull, reason: '$locale');
        }
      },
    );

    testWidgets(
      'restart banner renders without overflow and keeps the app usable in every language',
      (tester) async {
        for (final locale in AppLocalizations.supportedLocales) {
          await pump(tester, locale, AppUpdateStatus.ready);
          final l10n = lookupAppLocalizations(locale);
          expect(
            find.text(l10n.updateReadyMessage),
            findsOneWidget,
            reason: '$locale',
          );
          expect(
            find.text(l10n.updateRestartButton),
            findsOneWidget,
            reason: '$locale',
          );
          expect(
            find.text('home').hitTestable(),
            findsOneWidget,
            reason: 'flexible updates never block',
          );
          expect(tester.takeException(), isNull, reason: '$locale');
        }
      },
    );

    testWidgets('Arabic lays the screen out right-to-left', (tester) async {
      await pump(tester, const Locale('ar'), AppUpdateStatus.ready);
      final l10n = lookupAppLocalizations(const Locale('ar'));
      expect(
        Directionality.of(tester.element(find.text(l10n.updateReadyMessage))),
        TextDirection.rtl,
      );
      final textX = tester.getCenter(find.text(l10n.updateReadyMessage)).dx;
      final buttonX = tester.getCenter(find.text(l10n.updateRestartButton)).dx;
      expect(
        buttonX,
        lessThan(textX),
        reason: 'the action sits on the left in RTL',
      );
    });

    testWidgets('buttons call the update actions; idle shows nothing', (
      tester,
    ) async {
      var play = await pump(
        tester,
        const Locale('en'),
        AppUpdateStatus.required,
      );
      await tester.tap(find.text('Update now'));
      await tester.pumpAndSettle();
      expect(play.calls, contains('store'));

      play = await pump(tester, const Locale('en'), AppUpdateStatus.ready);
      await tester.tap(find.text('Restart'));
      await tester.pumpAndSettle();
      expect(play.calls, ['complete']);

      await pump(tester, const Locale('en'), AppUpdateStatus.idle);
      expect(find.text('Update now'), findsNothing);
      expect(find.text('Restart'), findsNothing);
    });
  });
}
