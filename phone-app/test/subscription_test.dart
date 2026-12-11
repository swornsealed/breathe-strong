import 'package:breathe_strong_recorder/bs_theme.dart';
import 'package:breathe_strong_recorder/paywall.dart';
import 'package:breathe_strong_recorder/subscription.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';

ProductDetails product(String id, String price) => ProductDetails(
    id: id,
    title: id,
    description: '',
    price: price,
    rawPrice: 1,
    currencyCode: 'AUD');

void main() {
  final now = DateTime(2027, 1, 10, 9);

  group('access', () {
    test('a running subscription or trial opens the app', () {
      expect(
          hasAccess([
            (productId: yearlyId, expires: now.add(const Duration(days: 3)))
          ], now),
          isTrue);
      expect(hasAccess([(productId: monthlyId, expires: null)], now), isTrue);
    });

    test('one that has run out, another app\'s product, or nothing does not',
        () {
      expect(
          hasAccess([
            (productId: yearlyId, expires: now.subtract(const Duration(minutes: 1)))
          ], now),
          isFalse);
      expect(hasAccess([(productId: 'com.other.app.yearly', expires: null)], now),
          isFalse);
      expect(hasAccess([], now), isFalse);
    });

    test('a build without the paywall switch is open to everyone', () {
      expect(paywallOn, isFalse);
      expect(Subscription().access, Access.open);
    });
  });

  test('the price line states the trial only to someone who will get it', () {
    expect(planLine('\$59.99', 'year', trial: true),
        '7 days free, then \$59.99 a year');
    expect(planLine('\$9.99', 'month', trial: false), '\$9.99 a month');
  });

  group('paywall', () {
    Future<Subscription> show(WidgetTester t, {bool trial = true}) async {
      final s = Subscription()
        ..access = Access.closed
        ..plans = [
          Plan(product(yearlyId, '\$59.99'), period: 'year', trial: trial),
          Plan(product(monthlyId, '\$9.99'), period: 'month', trial: trial),
        ];
      t.view.physicalSize = const Size(390 * 2, 3200 * 2);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
          theme: BS.theme(), home: PaywallScreen(subscription: s)));
      return s;
    }

    testWidgets('shows what Apple requires: price, period, trial terms, '
        'Restore, terms and privacy', (t) async {
      await show(t);
      expect(find.text('7 days free, then \$59.99 a year'), findsOneWidget);
      expect(find.text('7 days free, then \$9.99 a month'), findsOneWidget);
      expect(find.text('START 7 DAYS FREE'), findsOneWidget);
      expect(
          find.textContaining('Free for 7 days, then \$59.99 a year'),
          findsOneWidget); // the year is chosen first
      expect(find.textContaining('renews by itself until you cancel'),
          findsOneWidget);
      expect(find.text('Restore purchases'), findsOneWidget);
      expect(find.text('Terms of use'), findsOneWidget);
      expect(find.text('Privacy policy'), findsOneWidget);
      expect(find.textContaining('not a medical device'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('choosing the month changes the terms shown', (t) async {
      await show(t);
      await t.tap(find.text('Monthly'));
      await t.pump();
      expect(find.textContaining('Free for 7 days, then \$9.99 a month'),
          findsOneWidget);
    });

    testWidgets('someone who has had the trial is not promised another',
        (t) async {
      await show(t, trial: false);
      expect(find.textContaining('days free'), findsNothing);
      expect(find.text('SUBSCRIBE'), findsOneWidget);
      expect(find.text('\$59.99 a year'), findsOneWidget);
    });

    testWidgets('a problem is said in words, with a way to try again',
        (t) async {
      final s = await show(t);
      s
        ..plans = []
        ..problem = 'The subscription could not be loaded. Check your '
            'connection and try again.'
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        ..notifyListeners();
      await t.pump();
      expect(find.textContaining('could not be loaded'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Restore purchases'), findsOneWidget);
    });
  });
}
