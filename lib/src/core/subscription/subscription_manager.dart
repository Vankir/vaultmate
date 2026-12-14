import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:logger/logger.dart';
import 'package:obsi/src/core/subscription/subscription_price.dart';

enum SubscriptionStatus {
  unknown,
  active,
  expired,
  pending,
  canceled,
}

class SubscriptionManager extends ChangeNotifier {
  static SubscriptionManager? _instance;
  static SubscriptionManager get instance {
    _instance ??= SubscriptionManager._();
    return _instance!;
  }

  SubscriptionManager._();

  final InAppPurchase _inAppPurchase = InAppPurchase.instance;
  late StreamSubscription<List<PurchaseDetails>> _subscription;
  final Logger _logger = Logger();

  // Product IDs for your subscription tiers
  //
  // The monthly plan used to be `obsi_monthly_premium`, a *prepaid* base plan:
  // the user paid for one month up front and nothing renewed. Google Play does
  // not allow free trials or offers on prepaid plans, and a prepaid monthly
  // reads as a one-off purchase at checkout. It was replaced by
  // `obsi_monthly_auto` (auto-renewing, with a 7-day free trial); the old plan
  // is INACTIVE in Play but existing buyers must keep their entitlement, so its
  // id stays in [_entitlementIds] even though it is no longer queried.
  static const String monthlySubscriptionId = 'obsi_monthly_auto';
  static const String legacyPrepaidMonthlyId = 'obsi_monthly_premium';
  static const String yearlySubscriptionId = 'obsi_yearly_premium';
  static const String lifetimeSubscriptionId = 'obsi_lifetime_premium';

  // Set of product IDs queried from the store and shown on the paywall
  static const Set<String> _productIds = {
    monthlySubscriptionId,
    yearlySubscriptionId,
    lifetimeSubscriptionId,
  };

  // Set of product IDs that grant Premium, including retired ones.
  static const Set<String> _entitlementIds = {
    ..._productIds,
    legacyPrepaidMonthlyId,
  };

  bool _isAvailable = false;
  List<ProductDetails> _allProducts = [];
  List<PurchaseDetails> _purchases = [];
  SubscriptionStatus _subscriptionStatus = SubscriptionStatus.unknown;
  bool _hasActiveSubscription = false;

  // Debug flag to bypass subscription checks during development
  // Set to false before releasing to production!
  static const bool _debugUnlockPremium =
      kDebugMode; // Automatically true in debug builds

  /// True when a purchase of [productId] (including retired products that
  /// old customers still hold) grants Premium.
  static bool isEntitledProductId(String productId) =>
      _entitlementIds.contains(productId);

  bool get isAvailable => _isAvailable;

  /// Google Play returns one [ProductDetails] per base plan *and per offer*, so
  /// a subscription that has a free trial arrives twice: once for the base plan
  /// and once for the trial offer. Showing both would put two identical cards
  /// on the paywall (one of them priced €0), and purchasing `first` would pick
  /// whichever offer Play happened to list first - usually the one *without*
  /// the trial.
  ///
  /// Collapse them to one entry per product, preferring the offer that starts
  /// with a free trial, and dropping entries that carry no paid phase at all
  /// (a subscription is never free forever, so that is a malformed response —
  /// showing it would put a `Free` card next to a full-price charge).
  /// Everything the UI shows and buys goes through here.
  List<ProductDetails> get products => collapseOffers(_allProducts);

  /// One entry per product id, preferring the offer that starts with a real
  /// free trial. Extracted from [products] so it can be tested without a live
  /// store.
  static List<ProductDetails> collapseOffers(Iterable<ProductDetails> offers) {
    final byId = <String, ProductDetails>{};
    for (final product in offers) {
      if (!_isSellable(product)) continue;
      final current = byId[product.id];
      if (current == null || (!hasFreeTrial(current) && hasFreeTrial(product))) {
        byId[product.id] = product;
      }
    }
    return byId.values.toList();
  }

  /// True when Play's pricing phases describe the product well enough to put
  /// it on the paywall. Products without phases (iOS, one-time purchases) are
  /// always sellable — we have nothing else to judge them by.
  static bool _isSellable(ProductDetails product) =>
      subscriptionPriceFor(product).sellable;

  /// True when the offer starts with a free phase **and** continues with a
  /// paid one, i.e. the user gets a trial and then pays a known price.
  static bool hasFreeTrial(ProductDetails product) {
    final price = subscriptionPriceFor(product);
    if (price.trialLine != null) return true;
    // Platforms without pricing phases: keep the legacy check.
    return product is! GooglePlayProductDetails && startsWithFreeTrial(product);
  }

  /// True when the offer's first pricing phase costs nothing, i.e. the user
  /// starts with a free trial before the first charge.
  static bool startsWithFreeTrial(ProductDetails product) =>
      product.rawPrice == 0 || product.price.trim().toLowerCase() == 'free';

  List<PurchaseDetails> get purchases => _purchases;
  SubscriptionStatus get subscriptionStatus => _subscriptionStatus;
  bool get hasActiveSubscription =>
      _debugUnlockPremium || _hasActiveSubscription;

  /// Opaque purchase-verification token for an active monthly or yearly
  /// purchase, or null if there isn't one. Deliberately excludes the
  /// lifetime tier — a one-time purchase doesn't fund the managed
  /// DeepSeek option's ongoing per-request cost (see spec Clarifications,
  /// FR-010/FR-011). The receiving server — not this getter — is the one
  /// that actually verifies this token; this only decides whether the
  /// client believes it's worth sending.
  String? get recurringEntitlementProof {
    for (final purchase in _purchases) {
      if (purchase.productID == monthlySubscriptionId ||
          purchase.productID == legacyPrepaidMonthlyId ||
          purchase.productID == yearlySubscriptionId) {
        return purchase.verificationData.localVerificationData;
      }
    }
    return null;
  }

  bool get hasRecurringSubscription => recurringEntitlementProof != null;

  Future<void> initialize() async {
    try {
      // Check if in-app purchases are available
      _isAvailable = await _inAppPurchase.isAvailable();

      if (!_isAvailable) {
        _logger.w('In-app purchases not available');
        return;
      }

      // Listen to purchase updates
      _subscription = _inAppPurchase.purchaseStream.listen(
        _onPurchaseUpdate,
        onDone: () => _logger.i('Purchase stream closed'),
        onError: (error) => _logger.e('Purchase stream error: $error'),
      );

      // Load products
      await _loadProducts();

      // Restore previous purchases
      final restored = await restorePurchases();

      // If Play answered and nothing is owned, say so explicitly. Leaving the
      // status at `unknown` would let the status cached in the settings decide
      // entitlement, which is how a cancelled subscription kept Premium.
      if (restored) {
        Future.delayed(_restoreGracePeriod, _demoteIfNothingOwned);
      }

      _logger.i('SubscriptionManager initialized successfully');
    } catch (e) {
      _logger.e('Failed to initialize SubscriptionManager: $e');
    }
  }

  Future<void> _loadProducts() async {
    try {
      final ProductDetailsResponse response =
          await _inAppPurchase.queryProductDetails(_productIds);

      if (response.notFoundIDs.isNotEmpty) {
        _logger.w('Products not found: ${response.notFoundIDs}');
      }

      _allProducts = response.productDetails;
      notifyListeners();

      _logger.i('Loaded ${_allProducts.length} product offers '
          '(${products.length} distinct products)');
    } catch (e) {
      _logger.e('Failed to load products: $e');
    }
  }

  Future<bool> purchaseSubscription(String productId) async {
    if (!_isAvailable) {
      _logger.w('In-app purchases not available');
      return false;
    }

    final ProductDetails? product =
        products.where((p) => p.id == productId).firstOrNull;

    if (product == null) {
      _logger.w('Product not found: $productId');
      return false;
    }

    try {
      final PurchaseParam purchaseParam =
          PurchaseParam(productDetails: product);
      final bool success = await _inAppPurchase.buyNonConsumable(
        purchaseParam: purchaseParam,
      );

      _logger.i('Purchase initiated for $productId: $success');
      return success;
    } catch (e) {
      _logger.e('Failed to purchase $productId: $e');
      return false;
    }
  }

  /// How long Play gets to deliver restored purchases before an empty answer is
  /// taken as "nothing owned".
  static const Duration _restoreGracePeriod = Duration(seconds: 3);

  void _demoteIfNothingOwned() {
    if (_purchases.isNotEmpty || _hasActiveSubscription) return;
    if (_subscriptionStatus != SubscriptionStatus.unknown) return;
    _logger.i('Play reports no owned subscription, clearing entitlement');
    _subscriptionStatus = SubscriptionStatus.expired;
    notifyListeners();
  }

  Future<bool> restorePurchases() async {
    try {
      await _inAppPurchase.restorePurchases();
      _logger.i('Purchases restored');
      return true;
    } catch (e) {
      _logger.e('Failed to restore purchases: $e');
      return false;
    }
  }

  void _onPurchaseUpdate(List<PurchaseDetails> purchaseDetailsList) {
    for (final PurchaseDetails purchaseDetails in purchaseDetailsList) {
      _handlePurchase(purchaseDetails);
    }
  }

  Future<void> _handlePurchase(PurchaseDetails purchaseDetails) async {
    _logger.i(
        'Handling purchase: ${purchaseDetails.productID}, status: ${purchaseDetails.status}');

    switch (purchaseDetails.status) {
      case PurchaseStatus.pending:
        _subscriptionStatus = SubscriptionStatus.pending;
        break;

      case PurchaseStatus.purchased:
      case PurchaseStatus.restored:
        // Verify the purchase (implement server-side validation in production)
        if (await _verifyPurchase(purchaseDetails)) {
          _subscriptionStatus = SubscriptionStatus.active;
          _hasActiveSubscription = true;

          // Add to purchases list if not already present
          if (!_purchases
              .any((p) => p.purchaseID == purchaseDetails.purchaseID)) {
            _purchases.add(purchaseDetails);
          }
        }

        // Complete the purchase
        if (purchaseDetails.pendingCompletePurchase) {
          await _inAppPurchase.completePurchase(purchaseDetails);
        }
        break;

      case PurchaseStatus.error:
        _logger.e('Purchase error: ${purchaseDetails.error}');
        _subscriptionStatus = SubscriptionStatus.unknown;
        break;

      case PurchaseStatus.canceled:
        _logger.i('Purchase canceled');
        _subscriptionStatus = SubscriptionStatus.canceled;
        break;
    }

    notifyListeners();
  }

  Future<bool> _verifyPurchase(PurchaseDetails purchaseDetails) async {
    // TODO: Implement server-side purchase verification
    // For now, we'll do basic client-side verification

    try {
      // Check if the product ID is valid
      if (!_entitlementIds.contains(purchaseDetails.productID)) {
        _logger.w('Invalid product ID: ${purchaseDetails.productID}');
        return false;
      }

      // Check if we have verification data
      if (purchaseDetails.verificationData.localVerificationData.isEmpty) {
        _logger.w('No verification data available');
        return false;
      }

      // In production, send verification data to your server
      // and verify with Apple/Google servers

      _logger.i('Purchase verified: ${purchaseDetails.productID}');
      return true;
    } catch (e) {
      _logger.e('Purchase verification failed: $e');
      return false;
    }
  }

  ProductDetails? getProduct(String productId) {
    return products.where((p) => p.id == productId).firstOrNull;
  }

  bool isSubscriptionActive() {
    return _debugUnlockPremium ||
        (_hasActiveSubscription &&
            _subscriptionStatus == SubscriptionStatus.active);
  }

  void checkSubscriptionExpiration() {
    // TODO: Implement subscription expiration checking
    // This should check with your server or platform stores
    // to verify if the subscription is still active
  }

  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
