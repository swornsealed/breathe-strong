import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'main.dart';

/// The Breathe Strong program itself: the same web app that runs in a
/// browser, shown inside the installed app.
const programUrl = 'https://swornsealed.github.io/breathe-strong/';

/// Hosts the program may move between inside the app (its own pages and the
/// sign-in pages it uses). Anything else opens in the phone's browser.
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

/// Hands a recorded night's score to the program's nightly log.
class ProgramBridge {
  WebViewController? controller;
  bool pageReady = false;

  /// True when the score was written to the log. False means the program
  /// page is not loaded, or it is an older version without the hook.
  Future<bool> sendScore(DateTime started, int score) async {
    final c = controller;
    if (c == null || !pageReady) return false;
    try {
      final result = await c.runJavaScriptReturningResult(
          "(window.bsRecorder&&window.bsRecorder.score)"
          "?window.bsRecorder.score('${nightDateOf(started)}',$score):'none'");
      return '$result'.contains('ok');
    } catch (_) {
      return false;
    }
  }
}

final bridge = ProgramBridge();

class ProgramShell extends StatefulWidget {
  const ProgramShell({super.key});

  @override
  State<ProgramShell> createState() => _ProgramShellState();
}

class _ProgramShellState extends State<ProgramShell> {
  late final WebViewController _web;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF17181B))
      // Its presence tells the program it is running inside the app, which
      // switches on the built-in recorder option. 'recorder' opens it.
      ..addJavaScriptChannel('BSNative', onMessageReceived: (message) {
        if (message.message == 'recorder' && mounted) _openRecorder();
      })
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          bridge.pageReady = false;
          if (mounted) setState(() => _loading = true);
        },
        onPageFinished: (_) {
          bridge.pageReady = !_failed;
          if (mounted) setState(() => _loading = false);
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame != true) return;
          bridge.pageReady = false;
          if (mounted) {
            setState(() {
              _failed = true;
              _loading = false;
            });
          }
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
          final inside = _insideHosts
              .any((h) => uri.host == h || uri.host.endsWith('.$h'));
          if (inside) return NavigationDecision.navigate;
          launchUrl(uri, mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
      ));
    bridge.controller = _web;
    _load();
  }

  void _load() {
    setState(() {
      _failed = false;
      _loading = true;
    });
    _web.loadRequest(Uri.parse(programUrl));
  }

  Future<void> _openRecorder() async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) =>
            recorder.isRunning ? const RecordingScreen() : const HomeScreen()));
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
      child: Scaffold(
        backgroundColor: const Color(0xFF17181B),
        appBar: AppBar(
          toolbarHeight: 44,
          backgroundColor: const Color(0xFF17181B),
          title: Text('Breathe Strong', style: theme.textTheme.titleMedium),
          actions: [
            TextButton.icon(
              onPressed: _openRecorder,
              icon: const Icon(Icons.bedtime, size: 18),
              label: const Text('Sleep recorder'),
            ),
          ],
        ),
        body: _failed
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Can’t reach the program',
                          style: theme.textTheme.titleLarge),
                      const SizedBox(height: 8),
                      const Text(
                        'It needs an internet connection to open. The sleep '
                        'recorder works without one.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                          onPressed: _load, child: const Text('Try again')),
                    ],
                  ),
                ),
              )
            : Stack(
                children: [
                  WebViewWidget(controller: _web),
                  if (_loading) const LinearProgressIndicator(minHeight: 2),
                ],
              ),
      ),
    );
  }
}
