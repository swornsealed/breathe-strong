import 'package:breathe_strong_recorder/reminders.dart';
import 'package:flutter_test/flutter_test.dart';

ReminderState state({
  bool on = true,
  String core = '07:30',
  String night = '21:30',
  String day = '2026-12-14',
  bool started = true,
  bool coreDone = false,
}) =>
    ReminderState.parse(
      '{"on":$on,"core":"$core","night":"$night","day":"$day",'
      '"started":$started,"coreDone":$coreDone,"coreMin":20}',
    )!;

void main() {
  group('what the program says', () {
    test('is read, with the times as minutes after midnight', () {
      final s = state(core: '06:05', night: '22:45');
      expect(s.on, isTrue);
      expect(s.core, 6 * 60 + 5);
      expect(s.night, 22 * 60 + 45);
      expect(s.coreMin, 20);
    });

    test('is refused when it is empty, broken or has a wrong time', () {
      expect(ReminderState.parse(null), isNull);
      expect(ReminderState.parse(''), isNull);
      expect(ReminderState.parse('nonsense'), isNull);
      expect(ReminderState.parse('[1]'), isNull);
      expect(
        ReminderState.parse('{"on":true,"core":"25:00","night":"21:30","day":"x"}'),
        isNull,
      );
      expect(
        ReminderState.parse('{"on":true,"core":"7:30","night":"21:30","day":"x"}'),
        isNull,
      );
    });
  });

  group('the week of reminders', () {
    final six = DateTime(2026, 12, 14, 6);

    test('nothing when they are off or the program has not started', () {
      expect(planReminders(state(on: false), six), isEmpty);
      expect(planReminders(state(started: false), six), isEmpty);
    });

    test('a core and a bedtime reminder for each of seven days', () {
      final plan = planReminders(state(), six);
      expect(plan, hasLength(14));
      expect(plan.every((r) => r.id.startsWith('bs-')), isTrue);
      expect(plan.map((r) => r.id).toSet(), hasLength(14));
      expect(plan.first.id, 'bs-core-0');
      expect(plan.first.at, DateTime(2026, 12, 14, 7, 30));
      expect(plan[1].id, 'bs-night-0');
      expect(plan[1].at, DateTime(2026, 12, 14, 21, 30));
      expect(plan.last.at, DateTime(2026, 12, 20, 21, 30));
    });

    test('a time already past today is left out', () {
      final plan = planReminders(state(), DateTime(2026, 12, 14, 12));
      expect(plan, hasLength(13));
      expect(plan.first.id, 'bs-night-0');
      expect(plan[1].at, DateTime(2026, 12, 15, 7, 30));
    });

    test('today’s core reminder goes once the core is done', () {
      final plan = planReminders(state(coreDone: true), six);
      expect(plan.any((r) => r.id == 'bs-core-0'), isFalse);
      expect(plan.any((r) => r.id == 'bs-core-1'), isTrue);
      expect(plan, hasLength(13));
    });

    test('a core done on another day does not hide today’s reminder', () {
      final plan = planReminders(
        state(coreDone: true, day: '2026-12-13'),
        six,
      );
      expect(plan.any((r) => r.id == 'bs-core-0'), isTrue);
    });

    test('tonight’s bedtime reminder goes while a recording is running', () {
      final plan = planReminders(state(), six, recording: true);
      expect(plan.any((r) => r.id == 'bs-night-0'), isFalse);
      expect(plan.any((r) => r.id == 'bs-night-1'), isTrue);
    });

    test('from the fourth day the core reminder asks him back', () {
      final plan = planReminders(state(), six);
      final core = [for (final r in plan) if (r.id.startsWith('bs-core')) r];
      expect(core[2].title, 'Your 20-minute core');
      expect(core[3].title, 'Back to it today?');
      expect(core[3].body, contains('20 minutes'));
    });

    test('no reminder mentions snoring: they show on a locked screen', () {
      for (final r in planReminders(state(), six)) {
        expect('${r.title} ${r.body}'.toLowerCase(), isNot(contains('snor')));
      }
    });

    test('the week runs across a month end', () {
      final plan = planReminders(state(), DateTime(2026, 12, 29, 6));
      expect(plan.last.at, DateTime(2027, 1, 4, 21, 30));
    });
  });
}
