import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../settings/settings_controller.dart';
import 'focus_session.dart';
import 'stats_summary.dart';

/// The persisted log of finished focus sessions.
class StatsController extends Notifier<List<FocusSession>> {
  /// Sessions older than this are dropped on the next write, which keeps the
  /// stored log small while still covering a full year of history.
  static const _retention = Duration(days: 400);

  @override
  List<FocusSession> build() => ref.read(initialSessionsProvider);

  void record(FocusSession session) {
    final cutoff = DateTime.now().subtract(_retention);
    final next = [
      for (final s in state)
        if (s.endedAt.isAfter(cutoff)) s,
      session,
    ];
    state = next;
    ref.read(prefsServiceProvider).saveSessions(next);
  }

  void clear() {
    state = const [];
    ref.read(prefsServiceProvider).saveSessions(const []);
  }
}

final statsProvider = NotifierProvider<StatsController, List<FocusSession>>(
  StatsController.new,
);

/// Bumps once a minute so "today" rolls over at midnight even if no session
/// finishes, without rebuilding the stats every second.
final _minuteClockProvider = StreamProvider<DateTime>((ref) {
  return Stream<DateTime>.periodic(
    const Duration(minutes: 1),
    (_) => DateTime.now(),
  );
});

/// Derived figures for the statistics screen and the daily-goal chip.
final statsSummaryProvider = Provider<StatsSummary>((ref) {
  final sessions = ref.watch(statsProvider);
  final goal = ref.watch(settingsProvider.select((s) => s.dailyGoal));
  final now = ref.watch(_minuteClockProvider).value ?? DateTime.now();
  return StatsSummary.compute(sessions, now: now, dailyGoal: goal);
});
