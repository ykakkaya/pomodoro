import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// Immutable snapshot of the user's Pro subscription entitlement and the store
/// state needed to drive the paywall.
@immutable
class ProState {
  const ProState({
    this.isPro = false,
    this.storeAvailable = false,
    this.product,
    this.purchasePending = false,
  });

  /// Whether the Pro entitlement is unlocked (timer durations editable).
  final bool isPro;

  /// Whether the platform store is reachable (false → can't buy/restore).
  final bool storeAvailable;

  /// The Pro subscription product loaded from the store (recurring price,
  /// title). Null until loaded.
  final ProductDetails? product;

  /// True while a purchase/restore flow is in progress.
  final bool purchasePending;

  /// Localised recurring price string (e.g. "₺29,99"), or null when the
  /// product hasn't loaded yet. The billing period ("/ month") is appended in
  /// the UI via translations.
  String? get price => product?.price;

  ProState copyWith({
    bool? isPro,
    bool? storeAvailable,
    ProductDetails? product,
    bool? purchasePending,
  }) {
    return ProState(
      isPro: isPro ?? this.isPro,
      storeAvailable: storeAvailable ?? this.storeAvailable,
      product: product ?? this.product,
      purchasePending: purchasePending ?? this.purchasePending,
    );
  }
}
