import 'package:breathe_strong_recorder/shell.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a night is named by the evening it began', () {
    expect(nightDateOf(DateTime(2026, 3, 14, 22, 40)), '2026-03-14');
    // Started after midnight: still the night of the 14th.
    expect(nightDateOf(DateTime(2026, 3, 15, 0, 30)), '2026-03-14');
    expect(nightDateOf(DateTime(2026, 1, 1, 1, 5)), '2025-12-31');
  });

  test('with no program page loaded the score is not sent', () async {
    expect(await ProgramBridge().sendScore(DateTime(2026, 3, 14, 22), 12),
        isFalse);
  });
}
