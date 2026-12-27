import 'package:material_ui/material_ui.dart';

import 'analysis/night_report.dart';
import 'bs_theme.dart';

import 'storage/night_store.dart';

/// The calendar day a night belongs to: the date it began, counting a start
/// after midnight as part of the evening before.
DateTime nightDay(DateTime started) {
  final d = started.subtract(const Duration(hours: 12));
  return DateTime(d.year, d.month, d.day);
}

const scoreBandNames = ['Quiet', 'Light', 'Moderate', 'Heavy'];

/// One month of nights. Each recorded night shows its score on its day,
/// shaded by how heavy the snoring was; tapping the day opens that night.
class NightCalendar extends StatelessWidget {
  const NightCalendar({
    super.key,
    required this.nights,
    required this.month,
    required this.onMonth,
    required this.onOpen,
    this.today,
  });

  final List<Night> nights;

  /// Any date inside the month to show.
  final DateTime month;
  final void Function(DateTime month) onMonth;
  final void Function(Night night) onOpen;
  final DateTime? today;

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  /// The nights of [month], keyed by day of the month. Where a day has more
  /// than one recording, the longest is the one shown.
  static Map<int, Night> byDay(List<Night> nights, DateTime month) {
    final out = <int, Night>{};
    for (final n in nights) {
      final s = n.started;
      if (s == null) continue;
      final d = nightDay(s);
      if (d.year != month.year || d.month != month.month) continue;
      final has = out[d.day];
      final mins = (n.stats['recorded_minutes'] ?? 0) as int;
      if (has == null || mins > ((has.stats['recorded_minutes'] ?? 0) as int)) {
        out[d.day] = n;
      }
    }
    return out;
  }

  /// One hue, light to strong: air green, the colour of sleep data.
  static Color bandFill(ColorScheme c, int band) =>
      BS.data.withValues(alpha: const [0.12, 0.28, 0.5, 0.9][band]);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final first = DateTime(month.year, month.month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = (first.weekday + 6) % 7; // Monday first
    final nightsByDay = byDay(nights, month);
    final now = today ?? DateTime.now();
    final scores = [
      for (final n in nightsByDay.values)
        if (!n.inProgress && n.stats['score'] is int) n.stats['score'] as int
    ];
    final muted = theme.textTheme.bodySmall?.copyWith(color: c.onSurfaceVariant);

    Widget cell(int day) {
      final night = nightsByDay[day];
      // A night still being recorded has only a rough running score: no
      // number is shown until it has its real one.
      final score =
          night == null || night.inProgress ? null : night.stats['score'];
      final isToday =
          now.year == month.year && now.month == month.month && now.day == day;
      final band = score is int ? scoreBand(score) : null;
      final ink = band == 3 ? BS.bg : c.onSurface;
      return Semantics(
        button: night != null,
        label: night == null
            ? '$day ${_months[month.month - 1]}, no recording'
            : '$day ${_months[month.month - 1]}, score ${score ?? 'not available'}'
                '${band == null ? '' : ', ${scoreBandNames[band]}'}',
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: night == null ? null : () => onOpen(night),
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: band == null
                  ? (night == null ? null : BS.card)
                  : bandFill(c, band),
              borderRadius: BorderRadius.circular(10),
              border: isToday ? Border.all(color: c.onSurface, width: 1.5) : null,
            ),
            child: Stack(
              children: [
                Positioned(
                  left: 6,
                  top: 4,
                  child: Text('$day',
                      style: theme.textTheme.labelSmall?.copyWith(
                          color: night == null
                              ? c.onSurfaceVariant
                              : ink.withValues(alpha: 0.8))),
                ),
                if (night != null)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(score is int ? '$score' : '–',
                          style: theme.textTheme.titleMedium?.copyWith(
                              color: ink, fontWeight: FontWeight.w600)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Earlier month',
              onPressed: () => onMonth(DateTime(month.year, month.month - 1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text('${_months[month.month - 1]} ${month.year}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium),
            ),
            IconButton(
              tooltip: 'Later month',
              onPressed: () => onMonth(DateTime(month.year, month.month + 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final d in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
              Expanded(
                  child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(d, textAlign: TextAlign.center, style: muted),
              )),
          ],
        ),
        for (var row = 0; row * 7 < lead + days; row++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: (row * 7 + col < lead || row * 7 + col >= lead + days)
                        ? const SizedBox()
                        : cell(row * 7 + col - lead + 1),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (var b = 0; b < 4; b++)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                      color: bandFill(c, b),
                      borderRadius: BorderRadius.circular(4)),
                ),
                const SizedBox(width: 5),
                Text(scoreBandNames[b], style: muted),
              ]),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          scores.isEmpty
              ? 'No nights recorded this month.'
              : '${scores.length} night${scores.length == 1 ? '' : 's'} · '
                  'average score ${(scores.reduce((a, b) => a + b) / scores.length).round()} · '
                  'tap a day to open it',
          style: muted,
        ),
      ],
    );
  }
}
