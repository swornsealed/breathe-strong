import 'dart:convert';

import 'package:breathe_strong_recorder/remind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 17, 9, 41);
  String msg(
    Duration ahead, {
    Object? title = 'Airway routine',
    Object? body,
  }) => jsonEncode({
    'at': now.add(ahead).millisecondsSinceEpoch,
    'title': title,
    'body': body,
  });

  test('a reminder in fifteen minutes is accepted', () {
    final r = parseRemind(
      msg(const Duration(minutes: 15), body: '12 min · Breathe Strong'),
      now: now,
    )!;
    expect(r.seconds, 15 * 60);
    expect(r.title, 'Airway routine');
    expect(r.body, '12 min · Breathe Strong');
  });

  test('it must be between a minute and a day ahead', () {
    expect(parseRemind(msg(const Duration(seconds: 59)), now: now), isNull);
    expect(parseRemind(msg(const Duration(minutes: -5)), now: now), isNull);
    expect(parseRemind(msg(const Duration(minutes: 1)), now: now), isNotNull);
    expect(parseRemind(msg(const Duration(hours: 24)), now: now), isNotNull);
    expect(
      parseRemind(msg(const Duration(hours: 24, seconds: 1)), now: now),
      isNull,
    );
  });

  test('text is tidied and capped', () {
    final r = parseRemind(
      msg(
        const Duration(hours: 1),
        title: '  Airway \n routine  ',
        body: 'x' * 500,
      ),
      now: now,
    )!;
    expect(r.title, 'Airway routine');
    expect(r.body.length, 140);
    expect(r.body.endsWith('…'), isTrue);
  });

  test('anything else is refused', () {
    expect(parseRemind('cancel', now: now), isNull);
    expect(parseRemind('[1,2]', now: now), isNull);
    expect(parseRemind('{"at":"soon","title":"x"}', now: now), isNull);
    expect(
      parseRemind(msg(const Duration(hours: 1), title: ''), now: now),
      isNull,
    );
    expect(
      parseRemind(msg(const Duration(hours: 1), title: 7), now: now),
      isNull,
    );
  });
}
