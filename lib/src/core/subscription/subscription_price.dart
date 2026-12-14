import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

/// One pricing phase of a Google Play subscription offer.
///
/// Kept free of plugin types so the pricing rules can be unit-tested without
/// a live store: the plugin classes have private constructors.
class SubscriptionPricePhase {
  const SubscriptionPricePhase({
    required this.amountMicros,
    required this.formattedPrice,
    required this.billingPeriod,
  });

  /// Price of this phase in micro-units (1 000 000 = one currency unit).
  final int amountMicros;

  /// Price as Play formatted it for the user's locale, e.g. `2,39 €`.
  final String formattedPrice;

  /// ISO 8601 duration, e.g. `P7D`, `P1M`.
  final String billingPeriod;
}

/// What the paywall should show for one product, derived from its phases.
class SubscriptionPrice {
  const SubscriptionPrice({
    required this.price,
    this.trialLine,
    required this.sellable,
  });

  /// The recurring charge: the **last** phase, not the first one.
  final String price;

  /// `7 days free, then 2,39 €` when the offer starts with a free phase and
  /// continues with a paid one; null otherwise.
  final String? trialLine;

  /// False when the phases carry no paid phase at all. A subscription cannot
  /// be free forever, so such an entry is a malformed store response; it must
  /// not become a card that reads `Free`.
  final bool sellable;

  static SubscriptionPrice resolve(
    List<SubscriptionPricePhase> phases, {
    required String fallbackPrice,
  }) {
    if (phases.isEmpty) {
      return SubscriptionPrice(price: fallbackPrice, sellable: true);
    }

    final last = phases.last;
    final sellable = last.amountMicros > 0;

    String? trialLine;
    final first = phases.first;
    if (sellable && phases.length >= 2 && first.amountMicros == 0) {
      trialLine =
          '${_trialLength(first.billingPeriod)} free, then ${last.formattedPrice}';
    }

    return SubscriptionPrice(
      price: last.formattedPrice,
      trialLine: trialLine,
      sellable: sellable,
    );
  }

  static String _trialLength(String isoPeriod) {
    final match = RegExp(r'^P(\d+)([DWM])$').firstMatch(isoPeriod.trim());
    if (match == null) return 'Free trial';
    final count = int.parse(match.group(1)!);
    final unit = match.group(2)!;
    if (unit == 'W') {
      final days = count * 7;
      return days == 1 ? '1 day' : '$days days';
    }
    if (unit == 'M') {
      return count == 1 ? '1 month' : '$count months';
    }
    return count == 1 ? '1 day' : '$count days';
  }
}

/// Price information for [product], read from its Google Play pricing phases.
///
/// The plugin builds one [GooglePlayProductDetails] per offer entry and puts
/// the **first** phase into `price` — a free trial therefore arrives as `Free`
/// with the real charge hidden in the later phases. Products from other
/// platforms (and one-time purchases) carry no phases; they fall back to
/// [ProductDetails.price] unchanged.
SubscriptionPrice subscriptionPriceFor(ProductDetails product) {
  if (product is GooglePlayProductDetails) {
    final index = product.subscriptionIndex;
    final offers = product.productDetails.subscriptionOfferDetails;
    if (index != null && offers != null && index < offers.length) {
      final phases = offers[index]
          .pricingPhases
          .map((phase) => SubscriptionPricePhase(
                amountMicros: phase.priceAmountMicros,
                formattedPrice: phase.formattedPrice,
                billingPeriod: phase.billingPeriod,
              ))
          .toList();
      return SubscriptionPrice.resolve(phases, fallbackPrice: product.price);
    }
  }
  return SubscriptionPrice(price: product.price, sellable: true);
}
