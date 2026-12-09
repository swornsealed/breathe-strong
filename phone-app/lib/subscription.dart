import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

/// Whether this build asks for a subscription at all. Off unless the build
/// is made with `--dart-define=PAYWALL=on`, so a build cannot lock anyone
/// out before the subscription exists in App Store Connect.
const paywallOn = String.fromEnvironment('PAYWALL') == 'on';

/// The subscriptions, exactly as they are named in App Store Connect.
const yearlyId = 'com.breathestrong.app.yearly';
const monthlyId = 'com.breathestrong.app.monthly';
const productIds = {yearlyId, monthlyId};

/// The free trial set on both subscriptions in App Store Connect. Apple
/// gives it once per customer; the app only describes it.
const trialDays = 7;

enum Access {
  /// Still asking the phone.
  checking,

  /// A subscription or its free trial is running.
  open,

  /// None found.
  closed,
}

/// One plan as the paywall shows it.
class Plan {
  Plan(this.details, {required this.period, required this.trial});
  final ProductDetails details;

  /// 'year' or 'month'.
  final String period;

  /// Whether Apple will give this customer the free trial.
  final bool trial;

  bool get yearly => details.id == yearlyId;

  /// "7 days free, then $59.99 a year", or "$59.99 a year" for someone who
  /// has had the trial.
  String get line => planLine(details.price, period, trial: trial);
}

String planLine(String price, String period, {required bool trial}) =>
    '${trial ? '$trialDays days free, then ' : ''}$price a $period';

/// True when any of [entitlements] is one of ours and has not run out.
/// The phone only lists entitlements that are current, so the date is a
/// second check, not the main one.
bool hasAccess(Iterable<({String productId, DateTime? expires})> entitlements,
        DateTime now) =>
    entitlements.any((e) =>
        productIds.contains(e.productId) &&
        (e.expires == null || e.expires!.isAfter(now)));

/// Knows whether the user has a running subscription, and buys or restores
/// one. Everything is asked of the phone itself (StoreKit 2): there is no
/// server, and it works without a connection once the phone has the answer.
class Subscription extends ChangeNotifier {
  Access access = paywallOn && Platform.isIOS ? Access.checking : Access.open;
  List<Plan> plans = [];

  /// A message for the user when something did not work.
  String? problem;
  bool busy = false;

  StreamSubscription<List<PurchaseDetails>>? _sub;

  Future<void> start() async {
    if (access == Access.open) return; // no paywall in this build
    _sub = InAppPurchase.instance.purchaseStream.listen(_onPurchases,
        onError: (Object e) => debugPrint('purchase stream: $e'));
    await refresh();
    if (access == Access.closed) await loadPlans();
  }

  /// Asks the phone what the user is entitled to right now.
  Future<void> refresh() async {
    try {
      final list = await SK2Transaction.currentEntitlements();
      final ok = hasAccess([
        for (final t in list)
          (productId: t.productId, expires: _date(t.expirationDate))
      ], DateTime.now());
      access = ok ? Access.open : Access.closed;
    } catch (e) {
      debugPrint('entitlements: $e');
      // The phone could not say. Keep him out of nothing he already had
      // open; otherwise show the paywall, where Restore asks again.
      if (access != Access.open) access = Access.closed;
    }
    notifyListeners();
  }

  static DateTime? _date(String? s) => s == null ? null : DateTime.tryParse(s);

  Future<void> loadPlans() async {
    try {
      final r = await InAppPurchase.instance.queryProductDetails(productIds);
      final out = <Plan>[];
      for (final d in r.productDetails) {
        var period = d.id == yearlyId ? 'year' : 'month';
        var trial = false;
        if (d is AppStoreProduct2Details) {
          final unit = d.sk2Product.subscription?.subscriptionPeriod.unit;
          if (unit == SK2SubscriptionPeriodUnit.year) period = 'year';
          if (unit == SK2SubscriptionPeriodUnit.month) period = 'month';
          try {
            trial = await SK2Product.isIntroductoryOfferEligible(d.id);
          } catch (_) {}
        }
        out.add(Plan(d, period: period, trial: trial));
      }
      // The year first: it is the better price.
      out.sort((a, b) => (b.yearly ? 1 : 0) - (a.yearly ? 1 : 0));
      plans = out;
      problem = out.isEmpty
          ? 'The subscription could not be loaded. Check your connection '
              'and try again.'
          : null;
    } catch (e) {
      debugPrint('products: $e');
      problem = 'The subscription could not be loaded. Check your connection '
          'and try again.';
    }
    notifyListeners();
  }

  Future<void> buy(Plan plan) async {
    if (busy) return;
    busy = true;
    problem = null;
    notifyListeners();
    try {
      await InAppPurchase.instance.buyNonConsumable(
          purchaseParam: PurchaseParam(productDetails: plan.details));
      // The result arrives on the purchase stream.
    } catch (e) {
      debugPrint('buy: $e');
      busy = false;
      problem = 'The purchase could not be started. Please try again.';
      notifyListeners();
    }
  }

  /// For someone who subscribed before, on this or another iPhone.
  Future<void> restore() async {
    if (busy) return;
    busy = true;
    problem = null;
    notifyListeners();
    try {
      await InAppPurchase.instance.restorePurchases();
    } catch (e) {
      debugPrint('restore: $e');
    }
    await refresh();
    busy = false;
    if (access != Access.open) {
      problem = 'No subscription was found for this Apple ID.';
    }
    notifyListeners();
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      if (p.status == PurchaseStatus.pending) continue;
      if (p.status == PurchaseStatus.error) {
        problem = 'The purchase did not go through. You have not been '
            'charged.';
      }
      // Tell the App Store the purchase has been dealt with.
      if (p.pendingCompletePurchase) {
        try {
          await InAppPurchase.instance.completePurchase(p);
        } catch (_) {}
      }
    }
    busy = false;
    await refresh();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final subscription = Subscription();
