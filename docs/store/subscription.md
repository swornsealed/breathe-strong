# Subscription with a 7-day free trial

How the paid side works, and what has to be set up in App Store Connect before it can be switched on.

## What the app does

- A build made with the paywall on asks the phone (StoreKit 2) whether the Apple ID has a running subscription or
  free trial. If it has, the program opens. If not, the paywall is shown.
- The paywall shows both plans with their prices from the App Store, the trial terms, Start, Restore purchases,
  and links to the terms of use (Apple's standard licence) and the privacy policy.
- There is no server and no third-party purchase service. Apple holds the subscription; the app only asks.
- The whole app is behind the paywall. Nothing is free except the trial.
- Android has no paywall yet.

Code: `phone-app/lib/subscription.dart`, `phone-app/lib/paywall.dart`. Tests: `phone-app/test/subscription_test.dart`.

## Set up in App Store Connect (owner)

1. **Business:** the Paid Apps agreement must be Active (agreement accepted, bank account and both tax forms in).
   Subscriptions cannot be loaded by the app until it is.
2. **Your app > Monetization > Subscriptions:** create one subscription group, for example "Breathe Strong".
3. In the group, create two subscriptions with exactly these Product IDs:

   | Reference name | Product ID | Duration |
   |---|---|---|
   | Yearly | `com.breathestrong.app.yearly` | 1 year |
   | Monthly | `com.breathestrong.app.monthly` | 1 month |

   A Product ID cannot be changed or reused once saved, so copy them exactly.
4. For each: set the **price** with the United States as the base country (owner's decision, 12 December 2026,
   matching the website):
   - Monthly: **US$9.99**
   - Yearly: **US$79** if Apple's price list offers it, otherwise **US$79.99** (then the website must say US$79.99).
   - Apple works out every other country's price from the US price. The Australian price will come out higher
     than A$9.99; it can be set by hand for Australia if wanted.

   Then under **Subscription Prices > Introductory Offers** add **Free**, **1 week**,
   for all countries, for new subscribers. The app describes the trial as 7 days; if this is changed, the
   `trialDays` number in `subscription.dart` must change too.
5. For each: add the **localization** (display name and a one-line description) and a **review screenshot** (a
   picture of the paywall).
6. The first subscriptions are submitted **with the app version**: on the version page, under In-App Purchases
   and Subscriptions, select both before sending it for review.

## Switch the paywall on

In GitHub: Settings > Secrets and variables > Actions > **Variables** tab > New repository variable, name
`PAYWALL`, value `on`. The next iPhone build then has the paywall. Remove the variable, or set it to `off`, to
make builds without it.

Do this only after steps 1 to 5, or the build will show a paywall with nothing to buy.

## Testing before release

- In TestFlight, purchases are free and renew quickly (a year lasts about an hour), so the whole path can be
  tried: start the trial, close and reopen the app, cancel, let it lapse, Restore.
- Check: the prices and "7 days free" show; Start opens Apple's purchase sheet; after buying, the program opens;
  after reinstalling, Restore purchases opens it again; with no subscription, the paywall stays.

## Known gaps

- The program is also reachable in a web browser at its web address, with no paywall there.
- Someone whose subscription lapses is shown the paywall again; their data stays on the phone or in their account.
- The paywall shows whatever prices are set in App Store Connect, in the buyer's own currency. No price is written into the app.
