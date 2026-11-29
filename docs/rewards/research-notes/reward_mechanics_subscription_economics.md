# Reward and retention mechanics and subscription economics for a snoring-reduction app (men 50+)

Research date: 28 November 2026. Every figure carries the year of the data or report. "RevenueCat 2026" means the State of Subscription Apps 2026 report (115,000+ apps, $16B+ revenue; published 2026, data largely from the preceding 12 months, which is my reading and not stated on the pages I read). "Adapty 2026" means the State of In-App Subscriptions 2026 report (2025 data). Where a figure came from a search-result summary and I did not open the primary page, I say so.

Confidence labels used below: **[primary]** = company-published or benchmark-dataset figure; **[peer-reviewed]**; **[vendor/secondary]** = growth blog, agency, or aggregator; **[opinion]**.

No weight-loss framing is used. Where a source studied step counts, calorie apps or weight-related products, it is cited only for the transferable mechanic and flagged.

---

## 1. Benchmarks for health & fitness (H&F) subscription apps, 2024-2026

### Takeaway
A typical H&F subscription app turns roughly 7 of every 100 downloads into a free trial and roughly 3 of 100 into a payer within five weeks; about 35-40% of trial starters pay, most revenue comes from annual plans priced around $40/year, and only 20-40% of annual subscribers are still paying after the first renewal date. The biggest leak is very early: about 82% of trial starts happen on the day of install, and 35% of all annual-plan cancellations (turning off auto-renew) happen in the first month.

### Cited Findings

**Plain-language glossary (for the non-marketer reader)**
- *Download-to-trial (trial start rate)* = share of people who install the app and then start a free trial. *Trial-to-paid conversion* = share of free-trial users who become paying. *Download-to-paid* = share of installers who pay at all. *D1/D7/D30 retention* = share of new users who open the app again 1/7/30 days after install. *First renewal rate* = share of payers who pay a second time (month 2 for monthly plans, year 2 for annual). *Churn* = cancelling. *Hard paywall* = you must start a trial or pay before using anything; *freemium* = part of the app is free forever. *RPI (revenue per install)* = total revenue divided by total downloads. *LTV (lifetime value)* = total money a payer brings in before they leave. *Win-back/reactivation* = a cancelled subscriber paying again.

**Funnel conversion (H&F unless stated)**
- Download-to-trial within 30 days: 6.9% median, the highest of the categories named (Education 6.5%, Utilities 6.5%) — RevenueCat 2026 [primary] — [RevenueCat State of Subscription Apps 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- All-category download-to-trial: 6.2% median, top 10% of apps 20.3% (2025 report); 10.9% average install-to-trial (Adapty 2026, a different dataset and method) — [RevenueCat 2025](https://www.revenuecat.com/state-of-subscription-apps-2025/); [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)
- Trial-to-paid, H&F: 37.7% median, top quartile above 51.4% (RevenueCat 2026); 39.9% median, top 10% 68.3% (RevenueCat 2025); 35.0%, the highest of any category, vs a 25.6% all-category average (Adapty 2026) — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/); [RevenueCat 2025](https://www.revenuecat.com/state-of-subscription-apps-2025/); [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)
- Download-to-paid by day 35, H&F: 2.9% median, top quartile above 6.2%; all-category 2.0% (RevenueCat 2026) — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- Revenue per install, H&F: $0.48 at day 14 and $0.66 at day 60 (2026 report) vs all-category $0.23 and $0.34; the 2025 report gave H&F $0.44 (D14) and $0.63 (D60), top 10% $4.19 at D60 — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/); [RevenueCat 2025](https://www.revenuecat.com/state-of-subscription-apps-2025/)
- 82.1% of H&F trial starts happen on day 0 (install day); about 50.6% of all paid conversions across categories happen on day 0 (RevenueCat 2026). Adapty's figure is 89.4% of trial starts on day 0 across categories — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/); [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)

**Price and plan mix**
- H&F median prices (RevenueCat 2026): $9.99/month, $39.94/year, $4.99/week. All-category: about $10/month, $34.80/year (up from $31.60), $5.99/week. Adapty's 2025 all-category medians: $12.99/month, $38.42/year, $7.48/week — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/); [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)
- H&F is the most annual-heavy category: yearly plans were 67% of H&F subscriptions sold (RevenueCat 2025); annual is 60.6% of H&F revenue and H&F is the only category where annual dominates (Adapty 2026). RevenueCat 2026 gives both 68% and 59% for H&F annual share in different sections and in one place mislabels H&F as "monthly-heavy (68%)" — an internal inconsistency in the page text I read — [RevenueCat 2025](https://www.revenuecat.com/state-of-subscription-apps-2025/); [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026); [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- Across all categories weekly plans have taken over revenue share (weekly 55.5%, monthly 11.7%, annual 22.5%, one-time 10.3% in 2025), which makes H&F's annual dominance unusual — [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)
- H&F paywalls: highest share of two-plan paywalls (60%), highest annual-plan presence (44%), highest use of introductory offers (14.0%) with the shallowest median intro discount (-47%) (RevenueCat 2026) — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- Monthly realised LTV after one month, H&F: $24.23 median (top quartile above $39). Yearly realised LTV after year 1, H&F: $35.64 median vs $23 all-category (RevenueCat 2026) — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)

**Retention and renewal of payers**
- 12 months after first payment, all categories (RevenueCat 2026): 20-40% of yearly subscribers still subscribed (top quartile 32-59%), 6-14% of monthly (top quartile 11-25%), 1-2% of weekly. Year-on-year these fell: yearly 31% to 28%, monthly 10% to 8% — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- Older comparison (RevenueCat 2025, all categories): 44.1% of annual and 17.0% of monthly subscribers retained after 12 months — [RevenueCat 2025](https://www.revenuecat.com/state-of-subscription-apps-2025/)
- First renewal, all categories (RevenueCat 2026): monthly 53-61%, yearly 23-40%, weekly 35-58%. Once past the first renewal, later renewals are 18-30 percentage points better (monthly 2nd renewal 65-77%, yearly 2nd renewal 44-64%) — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- H&F first-renewal retention: 30.3%, the lowest of any category (Utilities highest at 58.1%) (Adapty 2026) — [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)
- Day-380 retention by plan, all categories (Adapty 2026): annual-with-trial 19.9%, monthly 14.2%, weekly 5.5%. Subscribers who came through a trial retain 1.4-1.7x better than those who bought directly — [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)
- Cheaper annual plans retain better: low-priced yearly 36% retained at 12 months vs mid 26% vs high 23%; first renewal for yearly is 37% (low price) vs 24% (high price) (RevenueCat 2026) — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- When annual subscribers cancel (turn off auto-renew): 35% of all annual cancellations happen in month 1 (23-50% by category), 8-10% in month 2, 3-7% in each of months 3-11, 9-14% in month 12 (RevenueCat 2026). About 72% of annual subscribers cancel at some point in year 1, up from about 56% in the 2025 report — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/); [RevenueCat 2026 trends blog](https://www.revenuecat.com/blog/growth/subscription-app-trends-benchmarks-2026)
- "Active yearly renewal rate": H&F 86.4%, the highest category (all-category 83.4% yearly, 39.2% monthly, 18.7% weekly). This sits oddly beside the 20-40% twelve-month figure; the page text I read did not define the metric — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- Why people cancel (Google Play exit survey, RevenueCat 2026): cost 25-45%, "not enough usage" 26-40%, technical issues 3-7%. Billing failures (card declined, not a choice) are 15.2% of App Store and 32.2% of Google Play cancellations — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- Trial-period behaviour: 55.4% of cancellations of 3-day trials happen on day 0 and 84% by day 1; trials of 17-32 days convert at a 42.5% median vs 25.5% for trials under 4 days (all categories, RevenueCat 2026) — [RevenueCat 2026 trends blog](https://www.revenuecat.com/blog/growth/subscription-app-trends-benchmarks-2026)
- H&F trial length: 54% of H&F trials are 5-9 days (RevenueCat 2026); over 80% of H&F trials were 5-9 days or longer in the 2025 report — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/); [RevenueCat 2025](https://www.revenuecat.com/state-of-subscription-apps-2025/)

**Refunds**
- H&F refund rate 4.71%, second highest after Education at 4.86% (RevenueCat 2025). In the 2026 report category medians run 2.5% to 4.7%, most at 3-4%, with outliers at 9-18%; North America 3.4%; high-priced products 4.5% vs low-priced 2.7% — [RevenueCat 2025](https://www.revenuecat.com/state-of-subscription-apps-2025/); [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)

**Win-back (reactivation within a year of cancelling)**
- Monthly subscribers who come back on their own: 20.1% (2026 report), up from 13.7% (2025 report); annual 4-6%; weekly 7-10%. H&F: about 12% for a mid-range monthly app — [RevenueCat reactivation analysis](https://www.revenuecat.com/blog/growth/20-of-your-churned-users-will-come-back-but-are-you-ready)

**App-usage retention (all installers, not just payers)**
- Figures conflict between vendors. H&F D30 retention is reported as 3% (2023) by Business of Apps, and as 27% on D1 falling to 8% on D30 by Adjust (via the same Business of Apps page; I could not open it, 403) — [Business of Apps](https://www.businessofapps.com/data/health-fitness-app-benchmarks/)
- A UXCam-based summary (2026) gives a fitness median of D1 25% / D7 10% / D30 5%, strong performers D1 35-45% / D7 15-22% / D30 8-12%; a Sendbird-based guide gives D1 20-27% / D7 about 7% / D30 about 3% [vendor/secondary] — [UXCam](https://uxcam.com/blog/mobile-app-retention-benchmarks/); [Lovable guide citing Sendbird](https://lovable.dev/guides/what-is-a-good-retention-rate-for-an-app)

**Size of the market for a small app**
- Median subscription app earns $492/month; 59.3% earn under $1,000 in total; top 10% capture 94.5% of revenue; apps that run pricing/paywall experiments earn 40x more than those that do not (correlation, Adapty 2026) — [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)

### Inferences
- A workable planning baseline for this app (not a forecast): of 1,000 installs, about 70 start a trial, about 25-30 pay, about two-thirds of those on an annual plan near $40, and of the annual payers roughly 25-35% renew for year 2. The commercial prize from rewards is therefore concentrated in three places: (a) getting the trial started on day 0, (b) preventing the month-1 "I'm not using this" cancellation, and (c) lifting the year-2 renewal.
- "Not enough usage" is the cancellation reason a reward system can actually address (26-40% of stated reasons); cost (25-45%) is addressed by price and plan design, and billing failures by payment-retry settings, not rewards.
- H&F's low first-renewal figure in Adapty (30.3%) is probably largely a plan-mix effect: H&F sells mostly annual plans and annual first renewals are structurally low (23-40%). It is not proof that H&F users are less loyal month to month.
- Because 35% of annual cancellations occur in month 1 while the subscriber has 11 paid months left, the reward system has almost a full year to win those users back to "auto-renew on" before any revenue is actually lost.

### Gaps
- No benchmark source I found breaks any of these numbers down by user age. RevenueCat and Adapty do not hold age data.
- Could not open the Business of Apps or AppsFlyer primary pages (403); the D1/D7/D30 figures are vendor summaries that disagree by a factor of 2-3 at D30.
- H&F-specific 12-month retention by plan and H&F-specific first-renewal by plan were not in the RevenueCat page text I could read (charts only).
- Sensor Tower, Superwall, Mixpanel and Amplitude benchmark figures were not retrieved.
- A widely repeated "digital fitness app churn about 7.2% a month in 2025, down from 8.9% in 2023" figure appeared only in an unsourced blog and is not relied on.

---

## 2. Streaks

### Takeaway
Streaks are the best-documented retention mechanic in consumer apps, but the published effects of individual streak features are small single-digit lifts that compound, and the main proven risk is the broken streak: seeing a broken streak measurably reduces the chance of continuing unless the app offers forgiveness or repair. Forgiving designs (freeze, weekend protection, "x of 7 days") have improved retention every time Duolingo has published a result.

### Cited Findings

**Duolingo (company-published) [primary]**
- Duolingo's former CPO reports that daily active users grew 4.5x over four years, that "current user retention rate" (share of last week's active users who come back) rose 21%, and that the share of daily users with a streak of 7+ days rose almost 3x to more than half of daily users. In their growth model this retention metric had 5x the impact on daily users of the next-best lever — [Lenny's Newsletter, Jorge Mazal](https://www.lennysnewsletter.com/p/how-duolingo-reignited-user-growth)
- Streak wager (bet in-app currency that you will keep a 7-day streak; doubles if you succeed): statistically significant lifts in D1, D7 and D14 retention, largest at D7 with +14% (2017) — [Duolingo blog, 2017](https://blog.duolingo.com/how-streaks-keep-duolingo-learners-committed-to-their-language-goals)
- Weekend amulet (streak protected over the weekend): users 4% more likely to return a week later and 5% less likely to lose their streak; motivated by daily users falling 5-10% at weekends (2017) — [Duolingo blog, 2017](https://blog.duolingo.com/how-streaks-keep-duolingo-learners-committed-to-their-language-goals)
- Allowing two streak freezes instead of one: +0.38% daily active learners. New streak-extension animation for brand-new learners: +1.7% likelihood of still using the app 7 days later. Over 6 million people on a 7+ day streak (January 2022). Learners who reach a 7-day streak are 3.6x more likely to complete their course (a correlation, not an experiment) — [Duolingo blog, 2022](https://blog.duolingo.com/how-duolingo-streak-builds-habit)
- Separating the streak from the daily goal (so that any one lesson keeps the streak): D14 retention +3.3%, daily active learners +1%, share of daily learners on a streak +10.5% (figures from a search summary of the post; not opened directly) — [Duolingo blog, "Improving the streak"](https://blog.duolingo.com/improving-the-streak)
- Duolingo has run 600+ streak experiments; its streak lead says retention is most fragile in the first seven days, and that changing a button from "continue" to "commit to my goal" and letting users choose their own streak goal each "significantly increased retention" (no magnitudes published) — [Lenny's Newsletter, Jackson Shuttleworth](https://www.lennysnewsletter.com/p/duolingo-streaks)

**Peer-reviewed evidence on broken streaks**
- Silverman & Barasch, Journal of Consumer Research 2023 (seven studies): an intact streak shown in a log raises later engagement relative to a broken one, independent of how much the person actually did. In an exercise-app study 66.2% with an intact streak chose to continue vs 57.9% with a broken one. The damage is larger when users blame themselves for the break and smaller when the app lets them "repair" it; participants would pay a cost (for example watch an advert) to repair — [INSEAD Knowledge](https://knowledge.insead.edu/marketing/consumer-streaks-are-motivating-key-keeping-them-alive); [Psychology Today summary](https://www.psychologytoday.com/us/blog/ulterior-motives/202306/how-broken-streaks-sap-motivation); [Colorado Leeds](https://www.colorado.edu/business/faculty-research/2023/04/19/or-track-how-broken-streaks-affect-consumer-decisions)
- The same authors' practical advice: avoid highlighting broken streaks — [INSEAD Knowledge](https://knowledge.insead.edu/marketing/consumer-streaks-are-motivating-key-keeping-them-alive)
- UCL-led analysis (2025) of 58,881 social-media posts about five fitness and calorie-counting apps: difficulty staying within app targets, "e.g. losing a 'streak' or not meeting their daily goal", appeared to contribute to avoidant behaviour (transferable finding only; the study includes calorie apps) — [UCL News, Oct 2025](https://www.ucl.ac.uk/news/2025/oct/emotional-strain-fitness-and-calorie-counting-apps-revealed)

**Forgiveness / "slack" designs**
- Sharif & Shu "emergency reserves": a goal framed as "7 days a week with 2 emergency skip days" produces more persistence after a miss than "5 days a week", across five studies; in a five-week field study participants with reserves took up to 20% more steps and hit their goal on up to 40% more days ("up to" = maximum, not average; step study, not weight) — [UCLA Anderson Review](https://anderson-review.ucla.edu/emergency-reserves/); [Penn CHIBE](https://chibe.upenn.edu/publications/nudging-persistence-after-failure-through-emergency-reserves/)
- Peloton runs daily and weekly streaks in parallel; the weekly streak survives as long as there is one workout in any 7 days, and long weekly streaks earn bonus loyalty points (double points for 52 weeks). No effect data published — [Peloton blog](https://www.onepeloton.com/blog/secret-to-workout-streaks); [Club Peloton](https://www.onepeloton.com/blog/what-is-club-peloton)

### Inferences
- For a 50+ audience doing a 5-10 minute daily exercise, the lowest-risk design combines: a daily streak that any completed session keeps alive; one or two automatic "rest day" freezes (framed as emergency reserves rather than purchases); a parallel weekly streak ("5 of 7 days"); and silent handling of breaks (show "best streak" and "days practised this month" rather than a reset-to-zero screen).
- The Duolingo numbers are relative lifts on a very large base with highly optimised copy; a small app should expect to detect only the direction, not the size, of such effects.
- Streak wagers are the single largest published streak effect (+14% D7), which suggests commitment ("I will do 7 days") matters more than the counter itself. A non-gambling version is a one-tap pledge at the end of the first session.
- The snore score should not be part of the streak rule: a streak must depend only on something entirely within the user's control (see section 5).

### Gaps
- No published isolated holdout of "streak vs no streak" from Duolingo; all figures are increments to an existing streak system.
- Could not verify figures for Duolingo "Streak Society", Snapchat streaks, Apple Fitness streak awards, Headspace or Calm "run streaks"; no primary retention data found for any of them. Third-party claims of very large Duolingo streak effects (for example "350% DAU increase") were unsourced and are excluded.
- No study found of streak mechanics specifically in users over 50.
- No independent replication of Silverman & Barasch found.

---

## 3. Badges, levels, milestones, certificates, progress bars, programme "graduation"

### Takeaway
Gamification as a bundle has a real but small-to-moderate short-term effect on health behaviour that shrinks by roughly two-thirds once the novelty or programme ends; evidence for badges alone is thin, and Duolingo's own record shows cosmetic gamification can do nothing while progress/competition mechanics can do a lot. Milestones tied to genuine progress and symbolic recognition early in the user's life have the best support.

### Cited Findings
- Meta-analysis of 16 randomised trials (2,407 participants; Mazeas et al., JMIR 2022): gamified interventions raise physical activity with Hedges g = 0.42 (small-to-medium); at follow-up averaging 14 weeks after the intervention ended the effect was g = 0.15 (very small). (Hedges g is a standardised effect size; 0.2 is conventionally "small", 0.5 "medium".) Physical-activity studies; cited for the durability pattern — [JMIR 2022](https://www.jmir.org/2022/1/e26779)
- Standalone gamified smartphone apps (12 apps in RCTs): standardised mean difference 0.34 on physical activity, certainty of evidence rated low (Am J Prev Med 2022) — [PubMed 34893387](https://pubmed.ncbi.nlm.nih.gov/34893387/)
- 2024 review of 36 trials (n = 10,079): gamified apps vs non-gamified added 489 steps/day, described as trivial (search-summary figure; the URL-to-paper match was not confirmed by opening the record) — [PubMed record](https://pubmed.ncbi.nlm.nih.gov/39764571/)
- Cardiovascular patients, 6 RCTs: short-term g = 0.32; maintenance effect about 2.5 months after the end g = 0.20 — [PMC11806271](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11806271/)
- Randomised field experiment in a shopping-mall app: badges lifted sales 21.5%, leaderboards 22.5%, plain coupons 31.7% during the treatment period (retail, not health; shows badges work but less than money) — [Information Systems Research](https://pubsonline.informs.org/doi/fpi/10.1287/isre.2022.1147)
- Natural field experiment on Wikipedia: a purely symbolic award to newcomers had a sizeable effect on newcomer retention that persisted over four quarters — [Management Science](https://pubsonline.informs.org/doi/pdf/10.1287/mnsc.2016.2540)
- Duolingo: leaderboards raised overall learning time 17% and tripled the number of highly engaged learners; a borrowed "moves counter" game mechanic produced no change in retention or daily users; the lesson drawn was that a mechanic must fit the product's core loop — [Lenny's Newsletter, Jorge Mazal](https://www.lennysnewsletter.com/p/how-duolingo-reignited-user-growth)
- Duolingo milestone animation: +1.7% D7 retention for brand-new learners (2022) — [Duolingo blog](https://blog.duolingo.com/how-duolingo-streak-builds-habit)
- Peloton keeps milestone, event and streak badges in a "trophy cabinet"; no effect data — [Peloton blog](https://www.onepeloton.com/blog/secret-to-workout-streaks)
- A field experiment on badge design for bicycle commuting found a significant increase only among infrequent riders shown a participation ("just take part") badge; challenge-goal badges showed no significant result (search-summary finding) — [eScholarship](https://escholarship.org/content/qt7d91p8hf/qt7d91p8hf.pdf?t=qa7z7y)

### Inferences
- Expect badges and levels to help most in the first weeks and to fade; they are worth building only if cheap. The durable variants are those that mark real progress (programme week completed, total sessions, "graduated Level 1 exercises") rather than arbitrary points.
- Participation badges beat challenge badges for low-frequency users, which matches a 50+ beginner audience: reward showing up.
- A fixed-length programme with a visible end ("8-week foundation programme, week 3 of 8") gives a natural progress bar and a "graduation" moment that can be timed to fall just before an annual-plan offer or a renewal reminder.
- Leaderboards drove Duolingo's biggest gains but are a poor fit here: snoring is private and mildly embarrassing, and the audience is not competing. This is an inference; no data on leaderboards for 50+ men were found.

### Gaps
- No published experiment isolating badges, certificates or programme graduation on paid conversion or renewal in a subscription health app.
- Hamari (2017) "Do badges increase user activity?" was located only as a citation; results not verified.
- None of the meta-analyses separates the contribution of individual elements (badges vs levels vs progress bars).

---

## 4. Variable/surprise rewards vs predictable rewards; unlockable content

### Takeaway
I found no rigorous public evidence that surprise or variable rewards outperform predictable ones for retention or conversion in health subscription apps; the support is theory and practitioner opinion. Unlockable content is better thought of as paywall design than as a reward, and the evidence there is that gating value converts better in the short term without hurting long-term retention.

### Cited Findings
- Duolingo's test of a game-style scarcity mechanic copied from a casual game produced "no change to our retention, no increase in DAU", an example of an imported game mechanic failing when it did not fit the product — [Lenny's Newsletter, Jorge Mazal](https://www.lennysnewsletter.com/p/how-duolingo-reignited-user-growth)
- Duolingo's notification system found novelty matters: messages lose effect when repeated, so the algorithm penalises recently used templates; the fix delivered +0.5% daily users and +2% new-user retention (KDD 2020). This is the best-quantified "variety beats repetition" result located — [Yancey & Settles, KDD 2020](https://research.duolingo.com/papers/yancey.kdd20.pdf)
- Gating content: hard-paywall apps convert a median 10.7% of downloads to paid by day 35 vs 2.1% for freemium, while 12-month retention of yearly subscribers is essentially the same (27% vs 28%) (RevenueCat 2026) — [RevenueCat 2026 trends blog](https://www.revenuecat.com/blog/growth/subscription-app-trends-benchmarks-2026)

### Inferences
- Variety is cheap to add in copy (rotating congratulation messages, different weekly-summary headlines) and is the only form of "variable reward" with quantified support.
- For this audience, unlocking by effort (finish week 2 to open Level 2 exercises; 14 nights tracked to open "trend analysis") doubles as a progress system and as a reason to keep the subscription. It should unlock things that are genuinely useful, not decorative.
- Slot-machine-style random rewards carry reputational risk in a health product for older men and have no evidence base here; treat as low priority. [opinion]

### Gaps
- No controlled study found comparing surprise vs fixed rewards on retention in a health or fitness app.
- No data found on unlockable levels/analytics as a driver of renewal.

---

## 5. Outcome-linked vs effort-linked rewards

### Takeaway
The clearest experimental evidence says reward inputs the person controls (doing the exercise), not outputs they cannot reliably produce (a better score): in large randomised trials, paying for inputs worked and paying for outputs did not. A nightly snore score is noisy and affected by alcohol, sleeping position, colds and so on, so it should be shown as a trend and celebrated when it improves, but never be the condition for earning a reward or keeping a streak.

### Cited Findings
- Fryer (NBER 2010; randomised trials in 250+ urban schools): incentives for inputs (attendance, reading, homework) improved achievement; incentives for outputs (grades, test scores) did not. Suggested reason: people do not know how to turn motivation into the outcome, or the outcome is unpredictable (education, not health; cited for the mechanism) — [NBER Working Paper 15898](https://www.nber.org/papers/W15898)
- Silverman & Barasch (2023): a broken streak demotivates more when the user attributes the break to themselves than to external factors — relevant because an outcome-based target will often be "failed" for reasons the user cannot see — [INSEAD Knowledge](https://knowledge.insead.edu/marketing/consumer-streaks-are-motivating-key-keeping-them-alive)
- UCL (2025): failing to meet app-set targets was linked in user posts to shame and avoidant behaviour (study covers fitness and calorie apps; transferable point is about unmet targets) — [UCL News](https://www.ucl.ac.uk/news/2025/oct/emotional-strain-fitness-and-calorie-counting-apps-revealed)
- StepBet deposit challenges (72,974 challenges, 2015-2020): targets were personalised effort targets (step counts), 73% succeeded; those who failed ended with step counts 5.3% lower than baseline (no control group) — [Internet Interventions 2023](https://pmc.ncbi.nlm.nih.gov/articles/PMC9982638)
- Oura reports about 85% weighted-average 12-month paid-member retention across about 5 million paid members (as of 30 June 2026 per trade coverage of its filing; figure counts people who cancel and return within the year as retained; I did not open the filing) and more than 94% of ring activations converting to paid membership. Oura's product is built around daily outcome scores (sleep, readiness), but bundled with hardware — [Subscription Insider](https://www.subscriptioninsider.com/blog/oura-says-more-than-94-of-ring-activations-convert-to-paid-membership); [Fortune, Feb 2026](https://fortune.com/2026/02/04/11-billion-oura-ceo-subscriptions-tom-hale-peloton-tesla-elon-musk/)

### Inferences
- Design rule: **reward effort, report outcomes.** Streaks, badges, unlocks and any discount should be earned by completed sessions and nights tracked. The snore score should be presented as a 7-night or 14-night rolling average with "personal best week" call-outs, which are positive-only: a good week is celebrated, a bad week triggers no penalty.
- Outcome-score products like Oura and WHOOP retain well, but they have a hardware purchase behind them and measure passively; their retention cannot be attributed to how they reward outcomes.
- Outcome-linked guarantees (section 6) are a separate matter: they shift risk to the company, they do not punish the user, so the demotivation risk does not apply in the same way.

### Gaps
- No experiment found that directly compares effort-based and outcome-based rewards inside a consumer health app.
- No published detail found on how WHOOP, Oura, Strava or Zwift reward personal bests and trends, or on the retention effect of those features. WHOOP is reported at 2.5M+ members (March 2026) with no retention figure — [TechCrunch](https://techcrunch.com/2026/03/27/whoop-has-lebron-now-it-wants-your-mom)

---

## 6. Monetary and quasi-monetary rewards tied to the subscription

### Takeaway
Money works while it is on the table: financial incentives roughly raise goal attainment by half in short trials, and people who put their own money down succeed about 70% of the time, but only about 6 in 10 people will agree to a deposit, loss-framing is not reliably better than gain-framing, and effects after incentives stop are poorly documented. For subscriptions specifically, the only real-world results I found are for guarantees (slightly lower conversion or higher refunds, higher revenue) and natural win-back; I found no published results for "earn a free month", adherence-earned renewal discounts, loyalty tiers or lifetime upgrades.

### Cited Findings

**Deposits / commitment contracts** (you put money down and get it back if you do the work)
- StepBet (WayBetter), 72,974 real-world challenges 2015-2020: 73% average success; succeeders raised steps 44% (+3,465/day), failers fell 5.3%; New-Year starters succeeded 77.7% vs 72.6% otherwise. Descriptive, no control group, self-selected users (step-count product; cited for the mechanic only) — [Internet Interventions 2023](https://pmc.ncbi.nlm.nih.gov/articles/PMC9982638)
- Randomised trial in a step app (de Buisonjé et al., JMIR 2022; 126 adults aged 18-30, 20 days, EUR 10): uptake was 100% when offered a reward but 62% when asked for a deposit; any incentive beat none (goal met on 13.1 vs 8.0 of 20 days); deposits were not significantly better than rewards (14.9 vs 12.1 days, p = .17); loss-framed feedback did worse than gain-framed (10.5 vs 14.7 days). Small, young sample; no follow-up after incentives ended — [JMIR 2022 / PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC11042509/)

**Loss-framed hardware/benefit schemes**
- Vitality Active Rewards with Apple Watch (you receive the watch up front and your monthly repayments depend on your activity): associated with a 34% increase in tracked activity days per month (about 4.8 extra days) vs the gain-framed scheme alone, sustained through the 24-month repayment period; quasi-experimental; South African cohort 166,573 members of whom 23,461 took the benefit; study commissioned by Vitality's parent Discovery — [PMC7371354](https://pmc.ncbi.nlm.nih.gov/articles/PMC7371354); [RAND Europe](https://www.rand.org/randeurope/research/projects/2018/assessment-of-incentives-and-physical-activity.html)

**Adherence-linked refunds ("do the programme and get money back")**
- Lingoda Sprint (language classes): attend 100% of required classes over two months (15 per month in the regular Sprint) and receive 50% cashback, up to 100% in the Super Sprint; one missed class forfeits it. Lingoda's marketing states 23k students have "won" and 10.5M paid out; no completion rate or denominator is published — [Lingoda Sprint](https://lingoda.com/sprint)

**Money-back / performance guarantees**
- Teaching.com replaced its web free trial with a 30-day money-back guarantee: conversion fell slightly, revenue and LTV rose [vendor case study] — [RevenueCat Sub Club](https://www.revenuecat.com/blog/growth/teaching-com-tim-dikun-sub-club-podcast.md)
- A single-product test reported a visible 30-day guarantee raised sales 21% with 12% of buyers requesting refunds [secondary, single anecdote, not an app] — [Quick Sprout](https://quicksprout.com/what-converts-better-free-trial-versus-money-back-guarantee)
- Neither Apple nor Google has a native "money-back guarantee" feature; an app cannot automatically approve a store refund from inside the app, so a guarantee on in-app purchases must be honoured manually or sold via web checkout — [RevenueCat, money-back guarantee guide](https://www.revenuecat.com/blog/growth/money-back-guarantee)
- Baseline refund rates to compare against: H&F 4.71% (2025); high-priced products 4.5% (2026) — [RevenueCat 2025](https://www.revenuecat.com/state-of-subscription-apps-2025/); [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)

**Win-back offers**
- About 20% of cancelled monthly subscribers and 4-6% of annual subscribers resubscribe within a year without any offer (2026); H&F about 12% for a mid-range monthly app — [RevenueCat reactivation analysis](https://www.revenuecat.com/blog/growth/20-of-your-churned-users-will-come-back-but-are-you-ready)
- A four-email escalating win-back sequence is reported to reach about 14.7% cumulative reactivation (Klaviyo 2025, cited second-hand by a vendor blog; not app-specific) — [Airbridge](https://www.airbridge.io/en/blog/subscription-app-win-back-sequence)
- Apple provides built-in win-back offers for lapsed auto-renewing subscribers, configured per product — [Apple App Store Connect Help](https://developer.apple.com/help/app-store-connect/manage-subscriptions/set-up-win-back-offers/)

**Referral**
- Duolingo's referral programme (free premium time for inviting friends) increased new users by only 3%; the team judged it a failure because the best users already had premium — [Lenny's Newsletter, Jorge Mazal](https://www.lennysnewsletter.com/p/how-duolingo-reignited-user-growth)

**Loyalty points**
- Club Peloton awards points for workouts and streaks with tiered status and bonus points for long weekly streaks; no results published — [Club Peloton](https://www.onepeloton.com/blog/what-is-club-peloton)

**Retail comparison of money vs badges**
- In a randomised mall-app experiment, coupons lifted sales 31.7% vs 21.5% for badges and 22.5% for leaderboards during treatment — [Information Systems Research](https://pubsonline.informs.org/doi/fpi/10.1287/isre.2022.1147)

### Inferences
- An **effort-conditional guarantee** ("complete at least 5 sessions a week for 8 weeks; if your average snore score has not improved, we refund you") fits the evidence best: it is gain-framed, requires no deposit (so no 38% uptake loss), makes the user do the thing that drives retention, and limits refund exposure to compliant users. Expect a slightly lower or neutral headline conversion and a refund rate above the 4-5% category norm; the Teaching.com and Quick Sprout cases suggest net revenue can still rise. It must be run through web checkout or manual refunds because the app stores do not support it natively.
- "Earn your next month free" is risky on plan economics: with H&F annual plans dominant and monthly 12-month retention at 6-14%, giving away months mostly discounts the customers who would have paid anyway. A cheaper equivalent is an **adherence-earned discount on the annual upgrade or renewal**, shown at a milestone (for example after week 4 of the programme), which pushes users toward the plan type that retains best. This is an inference; no published test was found.
- Deposit/commitment models are a niche opt-in feature at most: uptake is materially lower, regulation and store rules around stakes are complex, and loss framing underperformed in the one controlled app trial.
- Referral rewards are unlikely to be a growth engine (Duolingo +3%) and snoring is not something men readily broadcast. A **gift or "partner" angle** (the bed partner is the person who suffers and often the instigator) is plausible but untested in the sources found.

### Gaps
- No published results found for: adherence-earned renewal discounts, "earn a free month", loyalty tiers, lifetime-plan upgrades, or gift subscriptions in health apps (Fitbod, Future, Ladder, Centr, Calm, Headspace, Strava, Noom were not found to have published any).
- No data found for Beeminder, Forfeit or Sweatcoin outcomes in this session; the frequently quoted "Sweatcoin +20% activity" claim was not verified.
- No Lingoda completion rate; without it the cost of an adherence refund cannot be benchmarked.
- No evidence on what happens to adherence after a guarantee window closes.
- Patel et al. loss-framed incentive trials were not retrieved directly; a protocol document notes that only four incentive designs in that literature sustained an effect after incentives were removed (not verified at source).

---

## 7. Paywall and trial design interacting with rewards

### Takeaway
In H&F the dominant and best-converting pattern is: a long personalised onboarding quiz, a plan reveal, then a paywall offering a 5-9 day free trial with an annual plan as the default, all on the day of install. Hard paywalls convert about 5x better than freemium and retain equally well at 12 months; longer trials convert better than very short ones. Because more than 80% of trial starts and half of purchases happen on day 0, the first reward moment has to occur in the first session.

### Cited Findings
- Hard paywall vs freemium, all categories (RevenueCat 2026): 10.7% vs 2.1% of downloads paying by day 35; revenue per install at day 60 $3.09 vs $0.38; 12-month retention of yearly subscribers 27% vs 28% (no meaningful difference); refunds 2.5% vs 2.9% — [RevenueCat 2026 trends blog](https://www.revenuecat.com/blog/growth/subscription-app-trends-benchmarks-2026); [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- Hard paywalls deliver 21% higher LTV per subscriber than soft paywalls (Adapty 2026). Onboarding paywalls without a trial convert at 37.45% (of those who buy, per Adapty's framing) but produce the lowest long-term value; weekly-with-trial has the highest 12-month LTV at $49.27 — [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)
- Trial length, all categories (RevenueCat 2026): 17-32 day trials convert 42.5% vs 25.5% for trials under 4 days; 55.4% of 3-day-trial cancellations happen on day 0 — [RevenueCat 2026 trends blog](https://www.revenuecat.com/blog/growth/subscription-app-trends-benchmarks-2026)
- H&F practice (RevenueCat 2026): 54% of trials are 5-9 days; 59% of H&F apps mix trial and non-trial offers (highest of any category); only 18.3% offer no trial (lowest) — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- Subscribers acquired via a trial retain 1.4-1.7x better than direct buyers (Adapty 2026) — [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)
- Onboarding length: H&F onboarding flows run about 3x longer than Utilities flows (Adapty State of Onboarding 2026; descriptive, not causal). One dating-app test found shortening onboarding raised completion but lowered trial starts — [Adapty State of Onboarding](https://adapty.io/state-of-onboarding/report/); [RevenueCat, Everlove experiment](https://www.revenuecat.com/blog/growth/everlove-onboarding-experiment.md)
- Quiz funnels: a fitness app's head-to-head test found a web quiz funnel out-converted sending traffic straight to the App Store; an agency reports a 22-question quiz with plan reveal lifted paywall conversion from 4.1% to 9.8% for a fitness-coaching client over 8 weeks (single anecdote). H&F paywall-view-to-purchase is typically 3-7% (Adapty 2025 via the same agency) [vendor/secondary] — [RevenueCat, web-to-app funnel](https://www.revenuecat.com/blog/growth/web-to-app-onboarding-funnel); [RocketShip HQ](https://www.rocketshiphq.com/?p=5491)
- Annual pricing and retention: low-priced annual plans retain 36% at 12 months vs 23% for high-priced (RevenueCat 2026) — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)
- Monthly subscribers who lapse sometimes return and move to annual; RevenueCat recommends confirming activation and habit formation are healthy before investing in win-back — [RevenueCat reactivation analysis](https://www.revenuecat.com/blog/growth/20-of-your-churned-users-will-come-back-but-are-you-ready)

### Inferences
- Suggested structure for this app: free = first recording night(s) and the baseline snore score plus one sample exercise session (the "aha moment": seeing and hearing your own snoring quantified); paid (behind a 7-day trial) = the structured exercise programme, trend analytics and the reward system. This keeps the measurement hook free while gating the thing that needs sustained use. It is an inference from the hard-paywall and day-0 data; no test in a snoring app was found.
- A 7-day trial matches both the category norm (5-9 days) and Duolingo's finding that the first seven days are the fragile period. The reward plan for the trial week should be explicit: day-0 pledge, day-1 first score, day-3 and day-7 streak milestones, day-6 summary before billing.
- Annual uptake is helped by early wins only by inference: there is no published test of "show the annual offer after a milestone". Given 35% of annual cancellations occur in month 1, an annual buyer should immediately enter a 30-day reward schedule designed to get auto-renew turned back on or kept on.
- The exercise programme is likely to take weeks to change a snore score. That argues against very short trials and for selling annual (or a multi-month "programme" plan) rather than monthly, with effort milestones bridging the gap before results show.

### Gaps
- No public data on which paywall model converts best specifically with users over 50.
- No controlled public evidence that onboarding quizzes cause higher conversion (vendor head-to-heads only, methods undisclosed).
- No data found on "aha moment" timing for sleep or snoring apps.

---

## 8. Notifications and re-engagement

### Takeaway
Well-timed, varied reminders have a measurable but modest effect (Duolingo: +0.5% daily users, +2% new-user retention from optimising which message is sent), and whether the user grants notification permission is the gate: only about 44% of iPhone users opt in on average. Asking for permission after showing the product's value raises opt-in. I found no solid data on what over-50 users tolerate.

### Cited Findings
- Duolingo's "sleeping, recovering bandit" algorithm for choosing reminder wording: +0.5% total daily active users and +2% new-user retention over a strong baseline; repeated messages lose effect, so recently seen templates are down-weighted (KDD 2020) — [Yancey & Settles, KDD 2020](https://research.duolingo.com/papers/yancey.kdd20.pdf)
- Duolingo's notification gains came as "dozens of small- and medium-size wins"; the team treats over-notification as a real risk, citing Groupon's up-to-five-a-day emails as a cautionary case — [Lenny's Newsletter, Jorge Mazal](https://www.lennysnewsletter.com/p/how-duolingo-reignited-user-growth)
- Duolingo includes the streak in personalised reminder emails; streak-protection framing is central to its reminders (no figures) — [Duolingo blog, 2017](https://blog.duolingo.com/how-streaks-keep-duolingo-learners-committed-to-their-language-goals); [Duolingo blog, 2022](https://blog.duolingo.com/how-duolingo-streak-builds-habit)
- Push opt-in averages 67.5% overall: 91.1% Android, 43.9% iOS [vendor] — [MobiLoud](https://www.mobiloud.com/blog/push-notification-opt-in-rate)
- Asking for notification permission after onboarding screens that explain the value raised opt-in by 10% vs asking at the very start (ngrow study cited by a vendor) — [Segmentify](https://segmentify.com/blog/increase-push-notification-opt-ins/)
- The only age breakdown found is a 2017 comScore survey: about 33% of 18-34s "always" allow push; no comparable recent figure for 45+ — [Statista](https://statista.com/statistics/791005/allow-app-push-notifications-us-mobile-users-by-age-group)
- 26-40% of cancelling Google Play subscribers cite "not enough usage" (RevenueCat 2026), the churn reason reminders target — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)

### Inferences
- For a routine with a natural anchor (before bed; morning score), one reminder at a user-chosen time plus one morning "your score is ready" message is a defensible ceiling. This is judgment, not evidence.
- Because iOS opt-in is under half, a weekly email summary (sessions done, 7-night average, streak, next milestone) is a necessary second channel; older users are heavy email users, and email also survives app deletion. No retention data for weekly summaries were found, so this is inferred from the opt-in gap.
- Rotate reminder wording; it is the one notification tactic with a published effect.
- A pre-renewal reminder that shows the year's progress serves both the store's transparency expectations and the recap mechanic (section 10).

### Gaps
- No evidence found on weekly summary emails/reports and retention or renewal.
- No recent data on notification tolerance, opt-in or opt-out by age band; Airship's 2026 benchmark page was located but not read.
- No evidence on optimal reminder timing for bedtime or sleep-related routines.

---

## 9. Over-50 payer behaviour

### Takeaway
There is no public dataset showing that over-50s convert or retain better in subscription apps; the common industry belief that they do is unproven here. What the data do show: adults 50+ use many apps (about 10), are reluctant to start paying for things they get free (60% unwilling), spend less in total on subscriptions and hold fewer of them, but appear less prone to switching and say they keep a subscription when they actually use it.

### Cited Findings
- AARP 2026 Tech Trends (fielded Sept-Oct 2025): adults 50+ use about 10 apps and 14 digital services over three months; growth is in practical apps including fitness tracking; among digital health/fitness services, health-tracking apps (71%) and fitness classes (59%) lead; use of medical digital services rose from 35% (2024) to 46% (2025) (search-summary figures) — [AARP 2026 Tech Trends](https://www.aarp.org/pri/topics/technology/internet-media-devices/2026-technology-trends-older-adults/)
- AARP 2025 Tech Trends: 60% of adults 50+ are unwilling to pay for apps they currently use free; what they pay for is mostly entertainment (69% streaming video apps, 42% music) — [AARP 2025 Tech Trends](https://aarp.org/pri/topics/technology/internet-media-devices/2025-technology-trends-older-adults)
- AARP health-app survey: beyond free offerings, cost is the biggest barrier to older adults using health and wellness apps; only 20% use an app to manage a chronic condition and 60% know of such apps but choose not to use one (page returned 403; figures from search summary) — [AARP, health app users](https://www.aarp.org/pri/topics/health/prevention-wellness/health-app-users/)
- Subscription-app spend by age (Adjust survey, circa 2021, dated): 55+ spend $13.97/month vs $25.85 for 25-34s — [YouAppi citing Adjust](https://youappi.com/?p=2069)
- All subscriptions (Chargebee 2025 survey, n = 1,454): ages 55-64 spend about $90/month vs $124 for ages 26-44 — [Chargebee](https://www.chargebee.com/blog/millennials-spend-more-on-subscriptions-than-boomers/)
- Streaming evidence (not apps): younger consumers are more likely to cancel than any other age group (Ampere, 56,000 respondents, 30 markets, 2025); over-55s hold about 3 services vs 6 for 25-34s — [The Desk on Ampere](https://thedesk.net/2025/06/ampere-young-consumer-streaming-churn/); [FABRIC 2025](https://s3.amazonaws.com/media.mediapost.com/uploads/FABRIC_streaming_2025.pdf)
- Why they stay (Attest 2026, streaming): 56% of 55-64s cite usage as the main reason to keep a subscription vs 43% of 18-24s; price comparison matters to 10% of 55-64s vs 15% of 18-24s — [Attest](https://www.askattest.com/blog/research/top-streaming-subscription-retention-factors-in-2026)
- WHOOP is reported to be deliberately widening from athletes to older, health-motivated buyers ("it wants your mom") — [TechCrunch, Mar 2026](https://techcrunch.com/2026/03/27/whoop-has-lebron-now-it-wants-your-mom)

### Inferences
- The realistic reading for men 50+: harder to get the first payment (cost is the top barrier; 60% resist paying for what was free), but once paying and using, probably stickier than younger users. That makes a clear free-to-paid boundary from day one (so nothing "was free and is now charged") and visible proof of use/value especially important.
- "Usage" being the top stated reason for keeping a subscription among 55-64s supports reward mechanics that make usage visible back to the user (sessions this month, nights tracked, weekly summary) more than playful gamification.
- An annual price near the $40 category median is comfortably below this group's typical monthly total subscription spend ($90), so price level is unlikely to be the barrier; willingness to start paying is.
- Tone: evidence on streak shame (section 2) plus this group's lower appetite for games suggests understated rewards (milestones, certificates, plain-language progress) over cartoonish ones. [opinion]

### Gaps
- No RevenueCat, Adapty or Sensor Tower age-segmented conversion, LTV or churn data found. No Calm, Headspace, Peloton or hearing/sleep-app demographic payer data found.
- All retention-by-age evidence is from video streaming, not health apps.
- Nothing specific to men 50+ as distinct from all adults 50+.
- TransUnion Q4 2025 cancellation-by-generation data exist behind a Statista paywall and were not read.

---

## 10. Yearly/periodic recaps (Wrapped-style)

### Takeaway
Recaps are proven to generate attention and sharing at very large scale, but I found no published measurement of their effect on retention or renewal. For a private topic like snoring their value is more likely as a renewal-time proof of progress than as a sharing engine.

### Cited Findings
- Spotify Wrapped: nearly 60 million shares of Wrapped stories/graphics in 2021; over 156 million users engaged with it in 2022 [secondary marketing write-up]. Its December release has historically coincided with a rise in app-store ranking (correlation) — [NoGood](https://nogood.io/blog/spotify-wrapped-marketing-strategy/); [Wikipedia](https://www.wikipedia.com/wiki/Spotify_Wrapped)
- Strava made its personalised Year in Sport recap available to paying subscribers only, explicitly to clarify the benefits of subscription; no results published — [road.cc](https://road.cc/content/news/strava-year-sport-now-only-subscribers-317425)
- Many apps now copy the format (TechCrunch's 2024 round-up), and some commentary is critical of performative sharing [opinion] — [TechCrunch](https://techcrunch.com/2024/12/03/spotify-wrapped-2024-is-almost-here-its-time-to-explore-all-the-copycats/); [Substack critique](https://dasz.substack.com/p/nobody-cares-about-your-strava-year)
- Timing relevance: 9-14% of annual-plan cancellations occur in month 12 and annual first renewal is only 23-40% (RevenueCat 2026) — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)

### Inferences
- The useful version here is a personal "progress report" timed to the subscriber's own anniversary (roughly 2-4 weeks before annual renewal) and a lighter monthly version: sessions completed, nights tracked, change in average snore score from first month to latest, best streak. Strava's choice to put its recap behind the paywall indicates the company sees it as a subscription benefit.
- Sharing should be optional and aimed at the bed partner (send to one person) rather than social media. No evidence either way.
- Cost to build is low if the weekly summary (section 8) already exists; the recap is the same data over a longer window.

### Gaps
- No causal data on recaps and retention/renewal for Spotify, Strava, Oura or WHOOP. No figures at all found for Oura/WHOOP year-in-review.
- No evidence on recaps for older users.

---

## 11. Practical prioritisation: evidence-to-build-cost for a small team

### Takeaway
On the evidence found, the order for a small team is: (1) get the paywall/trial/annual-plan basics right, (2) a forgiving effort-based streak with milestones, (3) a programme structure with visible progress and weekly/periodic summaries, (4) an effort-conditional guarantee tested on web checkout; leaderboards, deposits, referral rewards, points economies and random rewards should wait. The ranking is my synthesis, not a published finding.

### Cited Findings
(Each item restates evidence cited in earlier sections so the table below can be traced.)
- Paywall model changes conversion about 5x (10.7% vs 2.1%) with no 12-month retention penalty — [RevenueCat 2026 trends blog](https://www.revenuecat.com/blog/growth/subscription-app-trends-benchmarks-2026)
- Apps that run paywall/pricing experiments earn 40x more than those that do not (correlation) — [Adapty 2026](https://adapty.io/state-of-in-app-subscriptions-2026)
- Streak features: +14% D7 (wager), +3.3% D14 (easier streak rule), +1.7% D7 (milestone animation), +0.38% daily users (second freeze) — [Duolingo 2017](https://blog.duolingo.com/how-streaks-keep-duolingo-learners-committed-to-their-language-goals); [Duolingo, improving the streak](https://blog.duolingo.com/improving-the-streak); [Duolingo 2022](https://blog.duolingo.com/how-duolingo-streak-builds-habit)
- Broken streaks cut continuation from 66.2% to 57.9%; repair options reduce the damage — [INSEAD Knowledge](https://knowledge.insead.edu/marketing/consumer-streaks-are-motivating-key-keeping-them-alive)
- Gamification effect shrinks from g = 0.42 to g = 0.15 after the intervention ends — [JMIR 2022](https://www.jmir.org/2022/1/e26779)
- Inputs beat outputs as the basis for rewards — [NBER 15898](https://www.nber.org/papers/W15898)
- Deposits: 62% uptake vs 100% for rewards; not significantly more effective — [JMIR 2022 / PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC11042509/)
- Referral: +3% new users at Duolingo — [Lenny's Newsletter](https://www.lennysnewsletter.com/p/how-duolingo-reignited-user-growth)
- Notification optimisation: +0.5% daily users, +2% new-user retention — [KDD 2020](https://research.duolingo.com/papers/yancey.kdd20.pdf)
- 35% of annual cancellations fall in month 1; "not enough usage" is 26-40% of stated cancellation reasons — [RevenueCat 2026](https://www.revenuecat.com/state-of-subscription-apps-2026/)

### Inferences

**How rewards translate into money (plain terms).** Rewards do not sell subscriptions directly. They raise the number of days a person uses the app; using the app is what makes a trial user decide it is worth paying for (trial-to-paid), what stops a new annual subscriber switching off auto-renew in the first month, and what makes the renewal charge feel justified a year later. The published single-feature effects are a few percent each; the money comes from stacking several along the funnel:

| Funnel stage | Benchmark (H&F, year) | Reward mechanic aimed at it | Evidence strength |
|---|---|---|---|
| Install to trial start (day 0) | 6.9% (2026) | Onboarding quiz, personalised programme reveal, first-session pledge | Vendor tests only |
| Trial to paid | 35-40% (2025-26) | 7-day trial with day-1/3/7 streak milestones, first score, pre-billing summary | Duolingo first-week data [primary]; rest inferred |
| Month-1 annual cancellation | 35% of annual cancels happen here (2026) | 30-day programme with weekly progress, forgiving streak, weekly email | Inferred from churn-reason data |
| Monthly to annual upgrade | Annual about 60-68% of H&F mix | Adherence-earned upgrade discount at a milestone | No published test |
| Year-2 renewal | 23-40% yearly first renewal, all categories (2026) | Anniversary progress report, "graduation" to next level, loyalty discount | No published test |
| Win-back | about 12% H&F monthly; 4-6% annual (2026) | Win-back offer with preserved history/streak | Benchmark only |

**Suggested build order (my ranking; evidence / build cost / note)**
1. **Paywall, 7-day trial, annual default, onboarding quiz with plan reveal** — strongest quantitative evidence, moderate cost. Not a "reward" but it sets the size of everything else.
2. **Effort-based daily streak with automatic rest-day freezes, parallel weekly "x of 7" goal, no reset-to-zero shaming, milestone moments at days 3, 7, 14, 30** — strong evidence (Duolingo experiments plus peer-reviewed work on broken streaks and slack), low-to-moderate cost.
3. **First-session commitment pledge** ("I'll do 7 days") — strongest single published streak effect, very low cost; non-monetary version untested.
4. **Structured programme with levels, progress bar and graduation; later levels and deeper analytics unlocked by effort** — moderate evidence (gamification meta-analyses; fits "inputs not outputs"), moderate cost (content).
5. **Weekly summary (email + in-app) and snore score shown as rolling trend with positive-only "personal best week"** — weak direct evidence but addresses the 44% iOS push opt-in gap and the "not enough usage" churn reason; low cost.
6. **Varied reminder copy; ask for notification permission after value is shown** — modest proven effect, low cost.
7. **Effort-conditional money-back guarantee, tested on web checkout** — limited evidence (two vendor anecdotes), low engineering cost but operational/refund cost; high potential for a sceptical, cost-sensitive 50+ buyer.
8. **Anniversary progress report before renewal; adherence-earned renewal or annual-upgrade discount** — no direct evidence, low cost once summaries exist.
9. **Win-back offer using the stores' built-in tools** — benchmark-supported, low cost, but only matters once there is a churned base.
10. **Defer:** leaderboards and social competition (poor fit), deposit/commitment stakes (low uptake, complexity), referral rewards (+3% at Duolingo), points/coins economies and random rewards (no evidence, high cost), free-month giveaways (give margin to people who would pay anyway).

**Design constraints that follow from the evidence**
- Reward only what the user controls (sessions, nights tracked). Never make a reward or streak depend on the snore score.
- Make breaks invisible or repairable.
- Expect novelty effects to fade after 2-3 months; the programme structure and progress reporting, not the badges, have to carry months 3-12.
- No reward, badge, milestone or copy should reference weight.

### Gaps
- The ranking is not validated by any study of a snoring, sleep or 50+ app; it transfers evidence from language learning, step counting and general subscription benchmarks.
- No published data link any specific reward mechanic to trial-to-paid or renewal rates in H&F; the link is inferred through usage.
- Build-cost estimates are judgment, not sourced.
- With a small user base the founder will not be able to A/B test effects of the size Duolingo reports (0.4-3%); only large effects (paywall model, trial length, guarantee) will be measurable.
