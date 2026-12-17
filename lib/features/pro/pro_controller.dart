import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../core/providers.dart';
import '../../core/services/purchase_service.dart';
import 'pro_state.dart';

/// Owns the Pro entitlement for the monthly subscription: subscribes to the
/// store's purchase stream, maps active subscriptions to [ProState.isPro],
/// caches the unlock locally, and exposes buy/restore actions for the paywall.
///
/// Unlike a one-time purchase, a subscription can lapse (cancel / expire), so a
/// persisted "true" flag can only be a launch-time **cache** to avoid UI
/// flicker — not the source of truth. On every launch we call
/// `restorePurchases()` and reconcile: if the store reports no active Pro
/// subscription, we downgrade. (Client-side only — see the note in the plan;
/// fully reliable expiry handling would need server-side receipt validation.)
class ProController extends Notifier<ProState> {
  StreamSubscription<List<PurchaseDetails>>? _sub;

  /// True while a launch reconciliation pass is running; used to decide whether
  /// an empty restore result should downgrade the cached entitlement.
  bool _reconciling = false;

  /// Set when an active Pro subscription is seen during the current pass.
  bool _sawActiveSub = false;

  @override
  ProState build() {
    final cachedUnlocked = ref.read(initialProProvider);

    final service = ref.read(purchaseServiceProvider);
    _sub = service.purchaseStream.listen(
      _onPurchaseUpdates,
      onError: (_) {
        /* keep current state; surfaced via UI elsewhere */
      },
    );
    ref.onDispose(() => _sub?.cancel());

    // Discover the store and re-validate the subscription without blocking the
    // first build.
    Future.microtask(_initStore);

    return ProState(isPro: cachedUnlocked);
  }

  Future<void> _initStore() async {
    final service = ref.read(purchaseServiceProvider);
    final available = await service.isAvailable();
    if (!available) {
      state = state.copyWith(storeAvailable: false);
      return;
    }
    final product = await service.loadProProduct();
    state = state.copyWith(storeAvailable: true, product: product);

    // Reconcile the cached entitlement against the store's active purchases.
    await _reconcile();
  }

  /// Re-validates the subscription on launch. Active purchases are re-delivered
  /// on [PurchaseService.purchaseStream] as [PurchaseStatus.restored]; if none
  /// match our product by the time the restore completes, we downgrade.
  Future<void> _reconcile() async {
    _reconciling = true;
    _sawActiveSub = false;
    try {
      await ref.read(purchaseServiceProvider).restore();
      // restorePurchases() resolves once the platform has dispatched the
      // restored purchases onto the stream; give those events a beat to land.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (!_sawActiveSub && state.isPro) {
        // Cached as Pro, but the store reports no active subscription → lapse.
        state = state.copyWith(isPro: false);
        await ref.read(prefsServiceProvider).savePro(false);
      }
    } catch (_) {
      // Network/store hiccup: keep the optimistic cached value for this launch.
    } finally {
      _reconciling = false;
    }
  }

  /// Starts the purchase flow. No-op if already Pro or the product is missing.
  Future<void> buy() async {
    if (state.isPro || state.product == null) return;
    state = state.copyWith(purchasePending: true);
    try {
      await ref.read(purchaseServiceProvider).buy(state.product!);
    } catch (_) {
      state = state.copyWith(purchasePending: false);
    }
  }

  /// Manually asks the store to re-deliver previous purchases (e.g. on a new
  /// device). Reuses the same reconciliation pass.
  Future<void> restore() async {
    state = state.copyWith(purchasePending: true);
    try {
      await _reconcile();
    } finally {
      state = state.copyWith(purchasePending: false);
    }
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> purchases) async {
    final service = ref.read(purchaseServiceProvider);
    for (final purchase in purchases) {
      final isProProduct =
          purchase.productID == PurchaseService.proSubscriptionId;
      switch (purchase.status) {
        case PurchaseStatus.pending:
          state = state.copyWith(purchasePending: true);
        case PurchaseStatus.error:
        case PurchaseStatus.canceled:
          state = state.copyWith(purchasePending: false);
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (isProProduct) {
            if (_reconciling) _sawActiveSub = true;
            await _unlockPro();
          }
          state = state.copyWith(purchasePending: false);
      }
      // Acknowledge so the store stops re-delivering this purchase.
      if (purchase.pendingCompletePurchase) {
        await service.complete(purchase);
      }
    }
  }

  Future<void> _unlockPro() async {
    if (!state.isPro) {
      state = state.copyWith(isPro: true);
      await ref.read(prefsServiceProvider).savePro(true);
    }
  }
}

final proProvider = NotifierProvider<ProController, ProState>(
  ProController.new,
);
