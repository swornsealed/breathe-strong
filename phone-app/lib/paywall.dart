import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'bs_theme.dart';
import 'subscription.dart';

const termsUrl =
    'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';
const privacyUrl = 'https://breathestrong.com.au/privacy';

/// What stands between a new user and the program: what he gets, what it
/// costs, the free trial, and a way back in for someone already subscribed.
/// Apple requires the price, the period, the trial terms, Restore, and links
/// to the terms and the privacy policy, all on this screen.
class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key, required this.subscription});

  final Subscription subscription;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  String? _chosen;

  Subscription get s => widget.subscription;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: BS.mut);
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final plans = s.plans;
        final chosen = plans.where((p) => p.details.id == _chosen).firstOrNull ??
            plans.firstOrNull;
        final trial = chosen?.trial ?? false;
        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              children: [
                Text('BREATHE STRONG',
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(color: BS.acc)),
                const SizedBox(height: 6),
                Text('A year-long plan for men who snore',
                    style: theme.textTheme.titleLarge),
                const SizedBox(height: 18),
                for (final line in const [
                  'Airway, breathing and strength sessions, every day',
                  'A recorder that scores your snoring each night',
                  'Your trend, week by week, against your own baseline',
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2, right: 10),
                          child: Icon(Icons.check_circle, color: BS.acc, size: 24),
                        ),
                        Expanded(
                            child:
                                Text(line, style: theme.textTheme.bodyLarge)),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                if (plans.isEmpty && s.problem == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                for (final p in plans)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _PlanTile(
                      plan: p,
                      selected: p.details.id == chosen?.details.id,
                      onTap: () => setState(() => _chosen = p.details.id),
                    ),
                  ),
                if (s.problem != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(s.problem!,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: BS.amb)),
                  ),
                const SizedBox(height: 6),
                if (chosen != null)
                  SizedBox(
                    height: 60,
                    child: FilledButton(
                      onPressed: s.busy ? null : () => s.buy(chosen),
                      child: BsCaps(s.busy
                          ? 'One moment...'
                          : trial
                              ? 'Start $trialDays days free'
                              : 'Subscribe'),
                    ),
                  )
                else if (s.problem != null)
                  SizedBox(
                    height: 56,
                    child: FilledButton.tonal(
                      style: BS.quiet,
                      onPressed: s.loadPlans,
                      child: const Text('Try again'),
                    ),
                  ),
                if (chosen != null) ...[
                  const SizedBox(height: 10),
                  Text(
                      trial
                          ? 'Free for $trialDays days, then ${chosen.details.price} a '
                              '${chosen.period}. Cancel any time in the trial '
                              'and you pay nothing.'
                          : '${chosen.details.price} a ${chosen.period}. Cancel '
                              'any time.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium),
                ],
                const SizedBox(height: 6),
                TextButton(
                  onPressed: s.busy ? null : s.restore,
                  child: const Text('Restore purchases'),
                ),
                const SizedBox(height: 8),
                Text(
                    'Payment is taken from your Apple ID when the trial ends, '
                    'or at once if you have had a trial. The subscription '
                    'renews by itself until you cancel, at least 24 hours '
                    'before the period ends. Manage or cancel it in Settings, '
                    'under your name, then Subscriptions.',
                    style: muted),
                const SizedBox(height: 4),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () => launchUrl(Uri.parse(termsUrl),
                          mode: LaunchMode.externalApplication),
                      child: const Text('Terms of use'),
                    ),
                    TextButton(
                      onPressed: () => launchUrl(Uri.parse(privacyUrl),
                          mode: LaunchMode.externalApplication),
                      child: const Text('Privacy policy'),
                    ),
                  ],
                ),
                Text(
                    'Breathe Strong is a fitness and wellness app. It is not '
                    'a medical device and does not diagnose or treat any '
                    'condition.',
                    textAlign: TextAlign.center,
                    style: muted),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile(
      {required this.plan, required this.selected, required this.onTap});

  final Plan plan;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: BS.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: selected ? BS.acc : BS.line, width: selected ? 2.5 : 1),
          ),
          child: Row(
            children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: selected ? BS.acc : BS.dim, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.yearly ? 'Yearly' : 'Monthly',
                        style: theme.textTheme.titleMedium),
                    Text(plan.line,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: BS.mut)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
