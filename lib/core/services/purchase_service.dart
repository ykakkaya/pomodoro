import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

/// Thin wrapper around [InAppPurchase] for the "Nova Pro" entitlement.
///
/// The store product is an **auto-renewing monthly subscription** that unlocks
/// the ability to customise the timer durations. All higher-level logic
/// (mapping purchase updates to the `isPro` flag, re-validating the active
/// subscription on launch, caching) lives in the Pro controller; this class
/// only talks to the platform billing API.
class PurchaseService {
  PurchaseService([InAppPurchase? iap])
      : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;

  /// Store product identifier for the monthly subscription. Must match the
  /// product configured in App Store Connect (auto-renewable subscription) and
  /// Google Play Console (subscription with a single monthly base plan).
  static const String proSubscriptionId = 'nova_pomodoro_pro_monthly';

  /// Stream of purchase updates, including ones delivered asynchronously or
  /// carried over from a previous app session.
  Stream<List<PurchaseDetails>> get purchaseStream => _iap.purchaseStream;

  /// Whether the underlying store is reachable on this device.
  Future<bool> isAvailable() => _iap.isAvailable();

  /// Loads the Pro subscription [ProductDetails] (recurring price, title, …)
  /// from the store. Returns `null` when the product is missing or the store
  /// is unavailable.
  Future<ProductDetails?> loadProProduct() async {
    final response = await _iap.queryProductDetails({proSubscriptionId});
    if (response.productDetails.isEmpty) return null;
    return response.productDetails.first;
  }

  /// Starts the native purchase flow. Results arrive on [purchaseStream].
  ///
  /// Subscriptions are purchased through [InAppPurchase.buyNonConsumable]; with
  /// a single monthly base plan and no extra offers, Android needs no explicit
  /// offer token.
  Future<bool> buy(ProductDetails product) {
    return _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: product),
    );
  }

  /// Re-delivers the user's active purchases on [purchaseStream]. This is the
  /// primary mechanism for re-validating the subscription on each launch.
  Future<void> restore() => _iap.restorePurchases();

  /// Acknowledges a purchase so the store stops re-delivering it.
  Future<void> complete(PurchaseDetails purchase) =>
      _iap.completePurchase(purchase);
}
