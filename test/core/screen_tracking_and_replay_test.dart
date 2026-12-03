import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:packbuddy/core/services/telemetry_service.dart';
import 'package:packbuddy/shared/widgets/replay_privacy_guard.dart';

void main() {
  final telemetry = TelemetryService.instance;

  tearDown(() async {
    await telemetry.applyConsent(false);
    telemetry.currentTab = null;
  });

  test('root route reports the open tab, only with consent and once', () async {
    telemetry.currentTab = AppScreens.packingList;
    expect(telemetry.routeScreenName(const RouteSettings(name: '/')), isNull);

    await telemetry.applyConsent(true);
    expect(
      telemetry.routeScreenName(const RouteSettings(name: '/')),
      AppScreens.packingList,
    );
    // Same screen again (e.g. a dialog closed over it) is not re-sent.
    expect(telemetry.routeScreenName(const RouteSettings(name: '/')), isNull);
    expect(
      telemetry.routeScreenName(
        const RouteSettings(name: AppScreens.tripDetail),
      ),
      AppScreens.tripDetail,
    );

    telemetry.currentTab = null; // shell not mounted (auth screens)
    expect(telemetry.routeScreenName(const RouteSettings(name: '/')), isNull);
  });

  test('re-selecting the open tab sends no duplicate screen event', () async {
    await telemetry.applyConsent(true);
    telemetry.clearTestHistory();

    telemetry.logTab(AppScreens.settings);
    telemetry.logTab(AppScreens.settings);
    telemetry.logTab(AppScreens.map);

    final screens = telemetry.testHistory
        .where((e) => e.name == r'$screen')
        .map((e) => e.properties!['screen_name'])
        .toList();
    expect(screens, [AppScreens.settings, AppScreens.map]);
    expect(telemetry.currentTab, AppScreens.map);
  });

  testWidgets('session replay pauses while a sensitive screen is mounted', (
    tester,
  ) async {
    await telemetry.applyConsent(true);
    expect(telemetry.isReplayAllowed, isTrue);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: ReplayPrivacyGuard(
          child: ReplayPrivacyGuard(child: Text('vault')),
        ),
      ),
    );
    expect(telemetry.isReplayAllowed, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(telemetry.isReplayAllowed, isTrue);

    await telemetry.applyConsent(false);
    expect(telemetry.isReplayAllowed, isFalse);
  });
}
