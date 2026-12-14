import 'package:breathe_strong_recorder/shell.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a night is named by the evening it began', () {
    expect(nightDateOf(DateTime(2026, 3, 14, 22, 40)), '2026-03-14');
    // Started after midnight: still the night of the 14th.
    expect(nightDateOf(DateTime(2026, 3, 15, 0, 30)), '2026-03-14');
    expect(nightDateOf(DateTime(2026, 1, 1, 1, 5)), '2025-12-31');
  });

  test('the Apple sign-in nonce is random and hashed with SHA-256', () {
    final a = newAppleNonce(), b = newAppleNonce();
    expect(a.length, 32);
    expect(a, isNot(b));
    expect(RegExp(r'^[0-9A-Za-z._-]+$').hasMatch(a), isTrue);
    // SHA-256 of "abc", the standard test value.
    expect(appleNonceHash('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
  });

  test('only the whole program page is kept for opening offline', () {
    final page = '<html><div id="bnav"></div>${'x' * 120000}</html>\n';
    expect(looksLikeProgram(page), isTrue);
    // An error page, a cut-off download and a page without the menu.
    expect(looksLikeProgram('<html>404 Not Found</html>'), isFalse);
    expect(looksLikeProgram(page.substring(0, page.length - 9)), isFalse);
    expect(looksLikeProgram(page.replaceFirst('bnav', 'other')), isFalse);
  });

  test('with no program page loaded the score is not sent', () async {
    expect(await ProgramBridge().sendScore(DateTime(2026, 3, 14, 22), 12),
        'none');
  });
}
