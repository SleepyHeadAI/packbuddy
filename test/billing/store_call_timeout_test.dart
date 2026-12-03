import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:packbuddy/core/services/preferences_service.dart';
import 'package:packbuddy/features/settings/data/mock_revenuecat_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A Play Billing client that never answers, as on a sideloaded APK with a stuck Play service.
class _SilentStore implements InAppPurchase {
  int queries = 0;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) {
    queries++;
    return Completer<ProductDetailsResponse>().future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final originalTimeout = BillingSubscriptionNotifier.storeCallTimeout;
  final originalTestMode =
      BillingSubscriptionNotifier.enableTestPurchasesForUnitTests;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await PreferencesService.init();
    BillingSubscriptionNotifier.storeCallTimeout = const Duration(
      milliseconds: 50,
    );
    BillingSubscriptionNotifier.enableTestPurchasesForUnitTests = false;
  });

  tearDown(() {
    BillingSubscriptionNotifier.storeCallTimeout = originalTimeout;
    BillingSubscriptionNotifier.enableTestPurchasesForUnitTests =
        originalTestMode;
  });

  test(
    'a product query that never answers gives up after storeCallTimeout',
    () async {
      final store = _SilentStore();
      final notifier = BillingSubscriptionNotifier(
        PreferencesService.instance,
        store,
      );
      addTearDown(notifier.dispose);

      final stopwatch = Stopwatch()..start();
      await notifier.queryProductDetails().timeout(
        const Duration(seconds: 5),
        onTimeout: () => fail('queryProductDetails kept waiting for the store'),
      );

      expect(store.queries, 1);
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
      expect(notifier.state.products, isEmpty);
    },
  );

  test('the production timeout stays short enough for the paywall', () {
    expect(originalTimeout, lessThanOrEqualTo(const Duration(seconds: 10)));
  });
}
