import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import 'breathing_logo.dart';
import 'bs_theme.dart';
import 'health/health_sync.dart';
import 'main.dart';
import 'night_activity.dart';
import 'night_analysis.dart';
import 'night_sync.dart';
import 'remind.dart';
import 'storage/night_store.dart';
import 'widget_data.dart';

/// The Breathe Strong program itself: the same web app that runs in a
/// browser, shown inside the installed app.
const programUrl = 'https://swornsealed.github.io/breathe-strong/';

/// Hosts the program may move between inside the app (its own pages and the
/// sign-in pages it uses). Anything else opens in the phone's browser.
/// A one-time random string for Sign in with Apple. Apple is sent its
/// SHA-256 ([appleNonceHash]) and puts that in the ID token; the program is
/// given the string itself, so the account system can check the token was
/// made for this sign-in and is not a replayed one.
String newAppleNonce([Random? random]) {
  const chars =
      '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._';
  final r = random ?? Random.secure();
  return List.generate(32, (_) => chars[r.nextInt(chars.length)]).join();
}

String appleNonceHash(String rawNonce) =>
    sha256.convert(utf8.encode(rawNonce)).toString();

/// True when [html] is the whole program page and not an error page, a
/// sign-in wall or a cut-off download. Only such a page is kept for
/// opening with no connection.
bool looksLikeProgram(String html) =>
    html.length > 100000 &&
    html.contains('id="bnav"') &&
    html.trimRight().endsWith('</html>');

/// Whether the program was on its light page when it was last open, or null
/// if it has never said. The loading screen uses this, so it matches the
/// program even when the phone itself is set the other way.
bool? rememberedLight;
File? _themeNote;

/// Reads the remembered page colour. Called once, before the app is drawn.
Future<void> loadRememberedLight() async {
  try {
    final dir = await getApplicationSupportDirectory();
    final note = File('${dir.path}/theme');
    _themeNote = note;
    if (note.existsSync()) {
      rememberedLight = note.readAsStringSync().trim() == 'light';
    }
  } catch (_) {}
}

void rememberLight(bool light) {
  // The native screens follow the program's page.
  bsLight.value = light;
  if (rememberedLight == light) return;
  rememberedLight = light;
  try {
    _themeNote?.writeAsStringSync(light ? 'light' : 'dark');
  } catch (_) {}
}

/// Light or dark for a screen shown before the program has loaded: as the
/// program was last time, or as the phone is set if it has never opened.
bool startsLight() =>
    rememberedLight ??
    WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.light;

/// The colour behind the program: white for its white version, the app's
/// navy for the dark one.
Color shellBackground(bool light) =>
    light ? const Color(0xFFF0F2F5) : const Color(0xFF0F1115);

/// The copy of the program kept on the phone, so it opens with no
/// connection. It is replaced after each successful load, so the phone
/// always tries the live page first and only falls back to this.
class ProgramCopy {
  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/program.html');
  }

  static Future<String?> read() async {
    try {
      final f = await _file();
      if (!await f.exists()) return null;
      final html = await f.readAsString();
      return looksLikeProgram(html) ? html : null;
    } catch (_) {
      return null;
    }
  }

  /// Downloads the live page and keeps it. Any failure leaves the last
  /// good copy in place.
  static Future<void> refresh() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(programUrl));
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return;
      final html = await res.transform(utf8.decoder).join();
      if (!looksLikeProgram(html)) return;
      final f = await _file();
      final tmp = File('${f.path}.new');
      await tmp.writeAsString(html, flush: true);
      await tmp.rename(f.path);
    } catch (_) {
    } finally {
      client.close(force: true);
    }
  }
}

const _insideHosts = [
  'swornsealed.github.io',
  'firebaseapp.com',
  'accounts.google.com',
  'googleapis.com',
];

/// The night a recording belongs to: the date it began, counting anything
/// started after midnight as part of the evening before. This matches how
/// the program's log names a night.
String nightDateOf(DateTime started) {
  final d = started.subtract(const Duration(hours: 12));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

/// The phone's buzz for a moment in the program: 'heavy' for a promotion
/// landing, 'medium' for a smaller win, 'light' for a tap.
void buzz(String kind) {
  switch (kind) {
    case 'heavy':
      HapticFeedback.heavyImpact();
    case 'medium':
      HapticFeedback.mediumImpact();
    case 'light':
      HapticFeedback.lightImpact();
  }
}

/// Hands a recorded night's score to the program's nightly log.
class ProgramBridge {
  WebViewController? controller;
  bool pageReady = false;

  /// Hands a score to the program. Returns its answer: 'ok' (written),
  /// 'kept' (an automatic score left another source's entry alone), 'no'
  /// (refused, for example before set-up), or 'none' when the program page
  /// is not loaded or is an older version without the hook.
  Future<String> sendScore(
    DateTime started,
    int score, {
    bool auto = false,
    Map<String, int>? counts,
  }) async {
    final c = controller;
    if (c == null || !pageReady) return 'none';
    try {
      final result = await c.runJavaScriptReturningResult(
        "(window.bsRecorder&&window.bsRecorder.score)"
        "?window.bsRecorder.score('${nightDateOf(started)}',$score,{auto:$auto,rec:${jsonEncode(counts)}}):'none'",
      );
      final text = '$result'.replaceAll('"', '');
      return const ['ok', 'kept', 'no'].contains(text) ? text : 'none';
    } catch (_) {
      return 'none';
    }
  }

  /// Today's sessions, week and streak for the widgets, as the program's
  /// JSON text, or null when the program is not loaded or not set up.
  Future<String?> widgetState() async {
    final c = controller;
    if (c == null || !pageReady) return null;
    try {
      final result = await c.runJavaScriptReturningResult(
        "(window.bsWidget&&window.bsWidget.state)?window.bsWidget.state():''",
      );
      if (result is! String || result.isEmpty) return null;
      // Some platforms hand a string result back still wrapped in quotes.
      if (result.startsWith('"')) {
        final inner = jsonDecode(result);
        return inner is String && inner.isNotEmpty ? inner : null;
      }
      return result;
    } catch (_) {
      return null;
    }
  }

  /// Opens today's sessions in the program, for the widget's button.
  Future<bool> openSessions({bool next = false}) async {
    final c = controller;
    if (c == null || !pageReady) return false;
    try {
      await c.runJavaScript(
        "window.bsWidget&&window.bsWidget.open&&window.bsWidget.open("
        "$next && window.bsWidget.v >= 2 ? 'next' : 'session')",
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The widget's Record button. The program shows its before-bed check
  /// first when tonight's has not been answered: 'pre' means it is on screen
  /// (and opens the recorder itself when answered), 'rec' means go straight
  /// to the recorder, null means the program is not ready to be asked.
  Future<String?> beforeBed() async {
    final c = controller;
    if (c == null || !pageReady) return null;
    try {
      final result = await c.runJavaScriptReturningResult(
        "(window.bsWidget&&window.bsWidget.v>=3)?window.bsWidget.open('record'):'rec'",
      );
      return '$result'.replaceAll('"', '') == 'pre' ? 'pre' : 'rec';
    } catch (_) {
      return 'rec';
    }
  }

  /// Whether the user has switched on health data in the program.
  Future<bool> healthWanted() async {
    final c = controller;
    if (c == null || !pageReady) return false;
    try {
      final result = await c.runJavaScriptReturningResult(
        "(window.bsHealth&&window.bsHealth.want())?'yes':'no'",
      );
      return '$result'.replaceAll('"', '') == 'yes';
    } catch (_) {
      return false;
    }
  }

  /// What the user picked to see from the health store, as the program names
  /// the choices (lib/health/health_sync.dart). Empty when nothing is picked
  /// or the page is not ready. A page from before the choice existed has no
  /// list to give: everything is read then, as it was before.
  Future<Set<String>> healthPicks() async {
    final c = controller;
    if (c == null || !pageReady) return {};
    try {
      final result = await c.runJavaScriptReturningResult(
        "(window.bsHealth&&window.bsHealth.picks)?window.bsHealth.picks():'all'",
      );
      final text = '$result'.replaceAll('"', '');
      if (text == 'all') return {...allHealthPicks};
      return {
        for (final p in text.split(','))
          if (allHealthPicks.contains(p)) p,
      };
    } catch (_) {
      return {};
    }
  }

  /// Hands health summaries (JSON) to the program. Returns 'ok', 'no' (health
  /// data is switched off there) or 'none' (page not ready or too old).
  Future<String> sendHealth(String json) async {
    final c = controller;
    if (c == null || !pageReady) return 'none';
    try {
      final result = await c.runJavaScriptReturningResult(
        '(window.bsHealth&&window.bsHealth.put)?window.bsHealth.put($json):'
        "'none'",
      );
      final text = '$result'.replaceAll('"', '');
      return const ['ok', 'no'].contains(text) ? text : 'none';
    } catch (_) {
      return 'none';
    }
  }

  /// Tells the program how connecting or syncing went, so it can say so.
  Future<void> healthStatus(String status) async {
    final c = controller;
    if (c == null || !pageReady) return;
    try {
      await c.runJavaScript(
        'window.bsHealth&&window.bsHealth.status'
        '&&window.bsHealth.status(${jsonEncode(status)},'
        '${jsonEncode(healthStoreName)})',
      );
    } catch (_) {}
  }
}

final bridge = ProgramBridge();

class ProgramShell extends StatefulWidget {
  const ProgramShell({super.key});

  @override
  State<ProgramShell> createState() => _ProgramShellState();
}

class _ProgramShellState extends State<ProgramShell>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _loading = true;

  /// True once the program has been shown at least once.
  bool _opened = false;

  /// The first loading screen stays up until the bloke has finished leaning
  /// and the program is past its own waiting screen, so he is never cut
  /// short and no second loading screen shows behind him (owner, Dec 2026).
  bool _curtain = true;
  bool _curtainAsked = false;

  Future<void> _liftCurtain() async {
    if (_curtainAsked) return;
    _curtainAsked = true;
    // The page says when it is past its waiting screen (1). While its own
    // waiting screen is still showing (0) this one stays up, for as long as
    // thirty seconds on a slow start, so the two are never seen one after
    // the other (owner, Dec 2026). A page with neither (2), such as an older
    // kept copy, is not waited for.
    final up = () async {
      for (var i = 0; i < 120; i++) {
        try {
          final r = await _web.runJavaScriptReturningResult(
            "window.bsUp?1:(document.querySelector('.bslung')?0:2)",
          );
          final v = '$r';
          if (v != '0' && v != '0.0') return;
        } catch (_) {}
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }();
    await Future.wait([
      up,
      BreathingLogo.leanDone
          .timeout(const Duration(seconds: 6), onTimeout: () {})
          .then((_) => Future<void>.delayed(const Duration(milliseconds: 600))),
    ]);
    if (mounted) setState(() => _curtain = false);
  }
  bool _failed = false;

  /// True while the screen shows the copy kept on the phone, because the
  /// live page could not be reached.
  bool _offline = false;

  /// True once the kept copy has been refreshed in this run of the app.
  bool _copied = false;

  /// True while the program is showing its white version, so the strip
  /// around it (behind the clock and battery) is white too.
  /// Starts from the phone's own setting, so the first loading screen matches the
  /// launch screen and the program's own colours (the program then says which
  /// it is showing).
  bool _light = startsLight();

  /// The Garmin watch (iPhone only). The program sends 'known' to ask
  /// whether a watch has been chosen on this phone, 'choose' to open Garmin
  /// Connect and choose one, and 'open' to ask the watch to open the watch
  /// app. Answers go back to the page as bsGarmin(what, value).
  static const _garminChannel = MethodChannel('breathestrong/garmin');
  bool _garminListening = false;

  void _garminTell(String what, Object? value) {
    if (!mounted) return;
    _web.runJavaScript(
      'window.bsGarmin&&window.bsGarmin(${jsonEncode(what)},${jsonEncode(value)})',
    );
  }

  Future<void> _garmin(String what) async {
    if (!Platform.isIOS) {
      return _garminTell(what, what == 'open' ? 'nowatch' : false);
    }
    if (!_garminListening) {
      _garminListening = true;
      _garminChannel.setMethodCallHandler((call) async {
        if (call.method == 'chosen') _garminTell('chosen', call.arguments);
      });
    }
    try {
      if (what == 'known') {
        _garminTell(
          'known',
          await _garminChannel.invokeMethod<bool>('known') ?? false,
        );
      } else if (what == 'choose') {
        await _garminChannel.invokeMethod<void>('choose');
      } else if (what == 'open') {
        _garminTell(
          'open',
          await _garminChannel.invokeMethod<String>('open') ?? 'failed',
        );
      }
    } catch (_) {
      _garminTell(what, what == 'open' ? 'failed' : false);
    }
  }

  void _setLight(bool light) {
    if (light == _light) return;
    setState(() => _light = light);
    _web.setBackgroundColor(shellBackground(light));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keep the muted exercise film in the page beside the timer on iPhone.
    final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const {PlaybackMediaTypes.audio},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }
    _web = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(shellBackground(_light))
      // Its presence tells the program it is running inside the app, which
      // switches on the built-in recorder option. 'recorder' opens it.
      ..addJavaScriptChannel(
        'BSNative',
        onMessageReceived: (message) {
          if (!mounted) return;
          final m = message.message;
          if (m.startsWith('haptic:')) return buzz(m.substring(7));
          if (m.startsWith('theme:')) {
            rememberLight(m == 'theme:light');
            return _setLight(m == 'theme:light');
          }
          if (m.startsWith('garmin:')) {
            _garmin(m.substring(7));
            return;
          }
          if (m == 'recorder') _openRecorder();
          if (m == 'nights') _openNights();
          if (m.startsWith('night:')) _openNight(m.substring(6));
        },
      )
      // Its presence tells the program it can read Apple Health or Health
      // Connect. 'connect' asks for permission; 'sync' reads again now.
      ..addJavaScriptChannel(
        'BSNativeHealth',
        onMessageReceived: (message) => _health(message.message),
      )
      ..setNavigationDelegate(_delegate());
    // Google refuses to show its sign-in page inside a web view, so the app
    // signs in natively and hands the result to the program. The channel's
    // presence tells the program this is available (iPhone only for now:
    // Android needs its own Google set-up).
    if (Platform.isIOS) {
      // "Remind me" in the program: one notification for the next session.
      // The channel's presence tells the program the phone can do it.
      _web.addJavaScriptChannel(
        'BSNativeRemind',
        onMessageReceived: (message) async {
          final answer = await handleRemind(message.message);
          if (answer == null || !mounted) return;
          try {
            await _web.runJavaScript(
              "window.bsRemind&&window.bsRemind.result('$answer')",
            );
          } catch (_) {}
        },
      );
      _web.addJavaScriptChannel(
        'BSNativeAuth',
        onMessageReceived: (message) {
          if (message.message == 'google') _googleSignIn();
        },
      );
      // Sign in with Apple, which the App Store requires beside Google
      // sign-in. Its own channel, so the program only shows the button in
      // builds that have it.
      _web.addJavaScriptChannel(
        'BSNativeAuthApple',
        onMessageReceived: (message) {
          if (message.message == 'apple') _appleSignIn();
        },
      );
    }
    bridge.controller = _web;
    _load();
    widgetLink.onTap = _widgetTapped;
    widgetLink.start();
  }

  /// A widget button waiting for the program to finish loading.
  String? _widgetWants;

  /// A tap on a widget: 'record' opens the recorder, 'session' opens today's
  /// sessions, 'next' opens the next exercise's instructions, anything else
  /// just opens the app. The lock screen card of a night sends 'stop' (end the
  /// night, after asking) and 'night' (show the night just recorded).
  Future<void> _widgetTapped(String action) async {
    if (!mounted) return;
    if (action == 'stop' && recorder.isRunning) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      stopAsked.value = true;
      return _openRecorder();
    }
    if (action == 'stop' || action == 'night') {
      // The night is over (or was ended in the app): show the latest one.
      NightActivity(recorder).clear();
      if (Navigator.of(context).canPop()) return;
      return _openLatestNight();
    }
    if (action == 'record') {
      // Already on the recorder or a night: leave it where it is.
      if (Navigator.of(context).canPop()) return;
      if (recorder.isRunning) return _openRecorder();
      final ask = await bridge.beforeBed();
      if (!mounted) return;
      if (ask == null && !_failed) {
        // Still loading: ask once the program is up.
        _widgetWants = action;
        return;
      }
      if (ask == 'pre') return;
      return _openRecorder();
    }
    if (action == 'session' || action == 'next') {
      if (recorder.isRunning) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      if (!await bridge.openSessions(next: action == 'next')) {
        _widgetWants = action;
      }
    }
  }

  Future<void> _health(String m) async {
    if (m == 'connect') {
      final r = await connectHealth();
      if (r != 'ok') return bridge.healthStatus(r);
    } else if (m != 'sync') {
      return;
    }
    final r = await syncHealth(force: true);
    await bridge.healthStatus(r == 'ok' ? 'synced' : r);
  }

  bool _googleReady = false;
  bool _googleBusy = false;

  Future<void> _googleSignIn() async {
    if (_googleBusy) return;
    _googleBusy = true;
    try {
      if (!_googleReady) {
        await GoogleSignIn.instance.initialize();
        _googleReady = true;
      }
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) throw 'Google returned no sign-in token';
      await _web.runJavaScript(
        'window.bsAuth&&window.bsAuth.google(${jsonEncode(token)})',
      );
    } on GoogleSignInException catch (e) {
      // Closing the sheet is not an error worth a message.
      if (e.code != GoogleSignInExceptionCode.canceled) {
        await _authFailed('Google sign-in didn’t finish (${e.code.name}).');
      }
    } catch (e) {
      await _authFailed('Google sign-in didn’t finish. Try again.');
    } finally {
      _googleBusy = false;
    }
  }

  bool _appleBusy = false;

  Future<void> _appleSignIn() async {
    if (_appleBusy) return;
    _appleBusy = true;
    try {
      final rawNonce = newAppleNonce();
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [AppleIDAuthorizationScopes.email],
        nonce: appleNonceHash(rawNonce),
      );
      final token = credential.identityToken;
      if (token == null) throw 'Apple returned no sign-in token';
      await _web.runJavaScript(
        'window.bsAuth&&window.bsAuth.apple'
        '&&window.bsAuth.apple(${jsonEncode(token)},${jsonEncode(rawNonce)})',
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      // Closing the sheet is not an error worth a message.
      if (e.code != AuthorizationErrorCode.canceled) {
        await _authFailed('Apple sign-in didn’t finish (${e.code.name}).');
      }
    } catch (e) {
      await _authFailed('Apple sign-in didn’t finish. Try again.');
    } finally {
      _appleBusy = false;
    }
  }

  Future<void> _authFailed(String message) async {
    try {
      await _web.runJavaScript(
        'window.bsAuth&&window.bsAuth.fail(${jsonEncode(message)})',
      );
    } catch (_) {}
  }

  NavigationDelegate _delegate() => NavigationDelegate(
    onPageStarted: (_) {
      bridge.pageReady = false;
      if (mounted) setState(() => _loading = true);
    },
    onPageFinished: (_) {
      bridge.pageReady = !_failed;
      if (!_failed) _syncSoon();
      if (!_failed && !_offline && !_copied) {
        _copied = true;
        ProgramCopy.refresh();
      }
      if (_failed && _widgetWants == 'record') {
        // The program did not load: the night can still be recorded.
        _widgetWants = null;
        if (mounted && !Navigator.of(context).canPop()) _openRecorder();
      }
      if (!_failed && _widgetWants != null) {
        final wants = _widgetWants;
        final next = wants == 'next';
        _widgetWants = null;
        // A moment for the program to load its data before it is steered.
        Future<void>.delayed(const Duration(milliseconds: 600), () async {
          if (!mounted || recorder.isRunning) return;
          if (wants == 'record') {
            if (Navigator.of(context).canPop()) return;
            if (await bridge.beforeBed() != 'pre' && mounted) _openRecorder();
            return;
          }
          await bridge.openSessions(next: next);
        });
      }
      if (mounted) {
        setState(() {
          _loading = false;
          if (!_failed) _opened = true;
        });
        if (!_failed) _liftCurtain();
      }
    },
    onWebResourceError: (error) {
      if (error.isForMainFrame != true) return;
      bridge.pageReady = false;
      _openCopyOrFail();
    },
    onNavigationRequest: (request) {
      final uri = Uri.tryParse(request.url);
      if (uri == null || !request.isMainFrame) {
        return NavigationDecision.navigate;
      }
      if (uri.scheme != 'http' && uri.scheme != 'https') {
        if (uri.scheme == 'about' || uri.scheme == 'blob') {
          return NavigationDecision.navigate;
        }
        launchUrl(uri, mode: LaunchMode.externalApplication);
        return NavigationDecision.prevent;
      }
      final inside = _insideHosts.any(
        (h) => uri.host == h || uri.host.endsWith('.$h'),
      );
      if (inside) return NavigationDecision.navigate;
      launchUrl(uri, mode: LaunchMode.externalApplication);
      return NavigationDecision.prevent;
    },
  );

  void _load() {
    setState(() {
      _failed = false;
      _offline = false;
      _loading = true;
    });
    _web.loadRequest(Uri.parse(programUrl));
  }

  /// The live page could not be reached: show the copy kept on the phone.
  /// It loads under the program's own address, so his saved data is there.
  /// With no copy yet (first ever open), or if the copy itself fails, the
  /// "can't reach the program" screen is shown.
  Future<void> _openCopyOrFail() async {
    final html = _offline ? null : await ProgramCopy.read();
    if (!mounted) return;
    if (html == null) {
      setState(() {
        _failed = true;
        _loading = false;
      });
      return;
    }
    setState(() => _offline = true);
    await _web.loadHtmlString(html, baseUrl: programUrl);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Back in the app while on the kept copy: try the live page again.
      if (_offline) _load();
      syncNights();
      syncHealth();
      // Opening the app after a night: its lock screen card has done its job.
      if (!recorder.isRunning) NightActivity(recorder).clear();
      // Back in the app during a night: look for a lost microphone now.
      recorder.nudge();
    }
    // Leaving the app: the widgets should show the sessions just done.
    if (state == AppLifecycleState.inactive) widgetLink.update();
  }

  /// A moment after the page settles, so the program has loaded its data.
  void _syncSoon() => Future<void>.delayed(const Duration(seconds: 4), () {
    syncNights();
    syncHealth();
    widgetLink.update();
  });

  Future<void> _openNights() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const NightsScreen()));
    syncNights();
  }

  /// Opens the detail of the night logged for [date] (yyyy-mm-dd), or the
  /// list of nights when this phone has no recording for it.
  Future<void> _openNight(String date) async {
    final nights = await NightStore.list();
    if (!mounted) return;
    Night? match;
    for (final n in nights) {
      final s = n.started;
      if (s == null || nightDateOf(s) != date) continue;
      final mins = (n.stats['recorded_minutes'] ?? 0) as int;
      if (match == null ||
          mins > ((match.stats['recorded_minutes'] ?? 0) as int)) {
        match = n;
      }
    }
    if (match == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('That night’s recording isn’t on this phone.'),
        ),
      );
      return _openNights();
    }
    final night = match;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => NightScreen(night: night)));
  }

  /// The night recorded most recently, or the list when there is none.
  Future<void> _openLatestNight() async {
    final nights = await NightStore.list();
    if (!mounted) return;
    Night? latest;
    for (final n in nights) {
      final s = n.started;
      if (s == null || n.inProgress) continue;
      if (latest == null || s.isAfter(latest.started!)) latest = n;
    }
    if (latest == null) return _openNights();
    final night = latest;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => NightScreen(night: night)));
  }

  Future<void> _openRecorder() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            recorder.isRunning ? const RecordingScreen() : const HomeScreen(),
      ),
    );
    syncNights();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      // Android back steps back through the program before leaving the app.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _web.canGoBack()) {
          await _web.goBack();
        } else if (Platform.isAndroid && context.mounted) {
          await Navigator.of(context).maybePop();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        // Dark clock and battery on the white version, light on the dark.
        value: _light && !_failed
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: shellBackground(_light && !_failed),
          // No bar of the app's own: the program fills the screen and its Sleep
          // tab opens the recorder and the recorded nights.
          body: SafeArea(
            bottom: false,
            child: _failed
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Can’t reach the program',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'It needs an internet connection to open. The sleep '
                            'recorder works without one.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _load,
                            child: const BsCaps('Try again'),
                          ),
                          const SizedBox(height: 8),
                          // The program's Sleep tab is out of reach while it
                          // cannot load, so the recorder is offered here.
                          OutlinedButton.icon(
                            onPressed: _openNights,
                            icon: const Icon(Icons.bedtime),
                            label: const Text('Open Sleep'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Stack(
                    children: [
                      WebViewWidget(controller: _web),
                      // While the program opens for the first time there is
                      // nothing behind it to show, so the mark covers the
                      // screen. Later loads keep the page and a thin bar.
                      if (_curtain || (_loading && !_opened))
                        ColoredBox(
                          color: shellBackground(_light),
                          child: Center(
                            child: BreathingLogo(
                              label: 'Loading...',
                              labelColor: _light
                                  ? const Color(0xFF5E6673)
                                  : null,
                            ),
                          ),
                        )
                      else if (_loading)
                        const LinearProgressIndicator(minHeight: 2),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
