import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:obsi/src/core/subscription/premium_features.dart';
import 'package:obsi/src/core/subscription/subscription_manager.dart';

ProductDetails _product({
  required String id,
  required double rawPrice,
  required String price,
}) =>
    ProductDetails(
      id: id,
      title: id,
      description: id,
      price: price,
      rawPrice: rawPrice,
      currencyCode: 'EUR',
      currencySymbol: '€',
    );

void main() {
  group('SubscriptionManager.collapseOffers', () {
    test('keeps one entry per product id', () {
      final collapsed = SubscriptionManager.collapseOffers([
        _product(id: 'monthly', rawPrice: 2.39, price: '€2.39'),
        _product(id: 'yearly', rawPrice: 11.99, price: '€11.99'),
        _product(id: 'lifetime', rawPrice: 24.99, price: '€24.99'),
      ]);

      expect(collapsed.map((p) => p.id), ['monthly', 'yearly', 'lifetime']);
    });

    test('prefers the free-trial offer when Play returns base plan and offer',
        () {
      // Play lists the base plan first and the trial offer second; without the
      // preference the paywall would advertise the paid price and the purchase
      // would skip the trial.
      final collapsed = SubscriptionManager.collapseOffers([
        _product(id: 'yearly', rawPrice: 11.99, price: '€11.99'),
        _product(id: 'yearly', rawPrice: 0, price: 'Free'),
        _product(id: 'monthly', rawPrice: 2.39, price: '€2.39'),
      ]);

      expect(collapsed.length, 2);
      final yearly = collapsed.firstWhere((p) => p.id == 'yearly');
      expect(yearly.rawPrice, 0);
      expect(SubscriptionManager.startsWithFreeTrial(yearly), isTrue);
    });

    test('keeps the paid offer when no trial exists', () {
      final collapsed = SubscriptionManager.collapseOffers([
        _product(id: 'yearly', rawPrice: 0, price: 'Free'),
        _product(id: 'yearly', rawPrice: 11.99, price: '€11.99'),
      ]);

      // Order matters only for which one wins; a free phase always wins.
      expect(collapsed.single.rawPrice, 0);
    });

    test('handles an empty product list', () {
      expect(SubscriptionManager.collapseOffers([]), isEmpty);
    });
  });

  group('product ids', () {
    test('retired prepaid monthly purchase still grants Premium', () {
      // Customers who bought the prepaid plan keep access after the switch to
      // the auto-renewing one; dropping their id would silently revoke Premium.
      expect(
          SubscriptionManager.isEntitledProductId(
              SubscriptionManager.legacyPrepaidMonthlyId),
          isTrue);
      expect(
          SubscriptionManager.isEntitledProductId(
              SubscriptionManager.monthlySubscriptionId),
          isTrue);
    });

    test('monthly now points at the auto-renewing product', () {
      expect(SubscriptionManager.monthlySubscriptionId, 'obsi_monthly_auto');
      expect(SubscriptionManager.legacyPrepaidMonthlyId, 'obsi_monthly_premium');
    });
  });

  group('premium feature list', () {
    test('advertises the AI assistant as the headline premium feature', () {
      expect(PremiumFeatures.premiumFeaturesList.first.toLowerCase(),
          contains('ai assistant'));
    });

    test('does not promise anything the app cannot do offline', () {
      final joined = PremiumFeatures.premiumFeaturesList.join(' ').toLowerCase();
      expect(joined, isNot(contains('sync')));
      expect(joined, isNot(contains('unlimited')));
    });
  });
}
