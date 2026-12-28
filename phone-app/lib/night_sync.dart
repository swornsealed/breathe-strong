import 'night_calendar.dart';
import 'shell.dart';
import 'storage/night_store.dart';

/// A night shorter than this is treated as a test and is not sent to the
/// log by itself. It can still be added with the button on its results.
const autoLogMinMinutes = 120;

int _minutes(Night n) => (n.stats['recorded_minutes'] ?? 0) as int;

/// The recording stopped by itself (the microphone was lost, the phone ran
/// flat, the app was closed) before there was a real night to score. Such a
/// night shows "Recording stopped early" and no score: a number from a few
/// minutes would read as a quiet night (owner, Dec 2026).
bool stoppedEarly(Night n) =>
    !n.inProgress &&
    n.summary['cut_short'] == true &&
    _minutes(n) < autoLogMinMinutes;

/// The finished nights whose score should be sent to the program's log
/// without being asked: real nights that have not been sent yet. One per
/// evening (the longest), and none for an evening that is already logged.
List<Night> nightsToLog(List<Night> nights) {
  final loggedDays = <DateTime>{};
  final best = <DateTime, Night>{};
  for (final n in nights) {
    final started = n.started;
    if (started == null || n.inProgress) continue;
    final day = nightDay(started);
    if (n.summary['logged'] != null) {
      loggedDays.add(day);
      continue;
    }
    if (n.stats['score'] is! int || _minutes(n) < autoLogMinMinutes) continue;
    final has = best[day];
    if (has == null || _minutes(n) > _minutes(has)) best[day] = n;
  }
  return [
    for (final e in best.entries)
      if (!loggedDays.contains(e.key)) e.value,
  ]..sort((a, b) => a.started!.compareTo(b.started!));
}

/// Records on disk that the night's score is in the log ('sent'), or that
/// the log already had a score from another source which was left alone
/// ('kept').
void markLogged(Night night, String how) {
  night.summary['logged'] = how;
  try {
    NightStore.writeSummary(night.dir, night.summary);
  } catch (_) {}
}

/// Sends one night's score. Returns 'sent', 'kept', or null when the program
/// could not take it right now (not loaded, not set up, or offline).
Future<String?> logNight(Night night, {bool auto = false}) async {
  final started = night.started;
  final score = night.stats['score'];
  if (started == null || score is! int) return null;
  final loud = night.stats['loud_minutes'];
  final very = night.stats['very_loud_minutes'];
  final version = night.summary['score_version'];
  final counts = loud is int && very is int
      ? <String, int>{
          'minutes': _minutes(night),
          'loud': loud,
          'very': very,
          if (version is int) 'version': version,
        }
      : null;
  final result = await bridge.sendScore(
    started,
    score,
    auto: auto,
    counts: counts,
  );
  if (result != 'ok' && result != 'kept') return null;
  final how = result == 'ok' ? 'sent' : 'kept';
  markLogged(night, how);
  return how;
}

bool _syncing = false;

/// Sends every night that is due. Safe to call often: it does nothing while
/// the program is not ready and never sends a night twice.
Future<int> syncNights() async {
  if (_syncing || !bridge.pageReady) return 0;
  _syncing = true;
  var sent = 0;
  try {
    final nights = await NightStore.list();
    // Older nights are rescored first, so the log gets today's score.
    for (final night in nights) {
      NightStore.upgrade(night);
    }
    for (final night in nightsToLog(nights)) {
      if (await logNight(night, auto: true) == null) break;
      sent++;
    }
  } catch (_) {
  } finally {
    _syncing = false;
  }
  return sent;
}
