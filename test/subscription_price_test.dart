import 'package:flutter_test/flutter_test.dart';
import 'package:obsi/src/core/subscription/subscription_price.dart';

SubscriptionPricePhase _phase(int micros, String formatted, String period) =>
    SubscriptionPricePhase(
      amountMicros: micros,
      formattedPrice: formatted,
      billingPeriod: period,
    );

void main() {
  group('SubscriptionPrice.resolve', () {
    test('uses the only phase as the price', () {
      final price = SubscriptionPrice.resolve(
        [_phase(2390000, '2,39 €', 'P1M')],
        fallbackPrice: 'x',
      );

      expect(price.price, '2,39 €');
      expect(price.trialLine, isNull);
      expect(price.sellable, isTrue);
    });

    test('reads the recurring charge from the last phase, not the free first',
        () {
      final price = SubscriptionPrice.resolve(
        [
          _phase(0, 'Free', 'P7D'),
          _phase(2390000, '2,39 €', 'P1M'),
        ],
        fallbackPrice: 'Free',
      );

      expect(price.price, '2,39 €',
          reason: 'the card must never show Free as the price');
      expect(price.trialLine, '7 days free, then 2,39 €');
      expect(price.sellable, isTrue);
    });

    test('keeps only the last phase of a multi-step offer', () {
      final price = SubscriptionPrice.resolve(
        [
          _phase(0, 'Free', 'P7D'),
          _phase(990000, '0,99 €', 'P1M'),
          _phase(2390000, '2,39 €', 'P1M'),
        ],
        fallbackPrice: 'Free',
      );

      expect(price.price, '2,39 €');
      expect(price.trialLine, '7 days free, then 2,39 €');
    });

    test('a single zero phase is not sellable', () {
      final price = SubscriptionPrice.resolve(
        [_phase(0, 'Free', 'P1M')],
        fallbackPrice: 'Free',
      );

      expect(price.sellable, isFalse,
          reason: 'a subscription cannot be free forever; a lone zero phase '
              'means the store response is broken and the card must be '
              'dropped rather than promise Free');
    });

    test('falls back to the plugin price when no phases are available', () {
      final price = SubscriptionPrice.resolve([], fallbackPrice: '€11.99');

      expect(price.price, '€11.99');
      expect(price.trialLine, isNull);
      expect(price.sellable, isTrue);
    });

    test('formats week and month trials', () {
      final weekly = SubscriptionPrice.resolve(
        [
          _phase(0, 'Free', 'P1W'),
          _phase(2390000, '2,39 €', 'P1M'),
        ],
        fallbackPrice: 'Free',
      );
      final monthly = SubscriptionPrice.resolve(
        [
          _phase(0, 'Free', 'P1M'),
          _phase(11990000, '11,99 €', 'P1Y'),
        ],
        fallbackPrice: 'Free',
      );

      expect(weekly.trialLine, '7 days free, then 2,39 €');
      expect(monthly.trialLine, '1 month free, then 11,99 €');
    });
  });
}
