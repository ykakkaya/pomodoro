import 'package:flutter/foundation.dart';

import 'focus_session.dart';

/// Focus totals for one calendar day.
@immutable
class DayTotal {
  const DayTotal({
    required this.day,
    required this.count,
    required this.seconds,
  });

  /// Local midnight of the day.
  final DateTime day;
  final int count;
  final int seconds;
}

/// Focus totals for one task (or for sessions with no task, [taskId] null).
@immutable
class TaskTotal {
  const TaskTotal({
    required this.taskId,
    required this.title,
    required this.count,
    required this.seconds,
  });

  final String? taskId;
  final String? title;
  final int count;
  final int seconds;
}

/// Everything the statistics screen shows, derived from the session log.
///
/// Pure and synchronous so it can be unit-tested with a fixed [now].
@immutable
class StatsSummary {
  const StatsSummary({
    required this.today,
    required this.last7Days,
    required this.totalCount,
    required this.totalSeconds,
    required this.currentStreak,
    required this.bestStreak,
    required this.dailyGoal,
    required this.byTask,
    required this.history,
  });

  final DayTotal today;

  /// Oldest first, ending with today.
  final List<DayTotal> last7Days;
  final int totalCount;
  final int totalSeconds;

  /// Consecutive days, up to today, on which [dailyGoal] was reached. Today
  /// only extends the streak once its goal is met; until then a streak that
  /// ran through yesterday is still shown as alive.
  final int currentStreak;
  final int bestStreak;
  final int dailyGoal;

  /// Most-focused first.
  final List<TaskTotal> byTask;

  /// Every logged session, newest first. The history list pages through it.
  final List<FocusSession> history;

  bool get todayGoalMet => today.count >= dailyGoal;

  int get last7Seconds => last7Days.fold(0, (sum, d) => sum + d.seconds);

  static DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

  /// Calendar arithmetic (not `Duration(days: 1)`) so DST shifts never skip or
  /// repeat a day.
  static DateTime _addDays(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);

  factory StatsSummary.compute(
    List<FocusSession> sessions, {
    required DateTime now,
    required int dailyGoal,
  }) {
    final counts = <DateTime, int>{};
    final seconds = <DateTime, int>{};
    final tasks = <String?, _TaskAcc>{};
    var totalSeconds = 0;

    // Oldest first, so the latest title seen for a task wins.
    final sorted = [...sessions]
      ..sort((a, b) => a.endedAt.compareTo(b.endedAt));
    for (final s in sorted) {
      final day = dayOf(s.endedAt);
      counts[day] = (counts[day] ?? 0) + 1;
      seconds[day] = (seconds[day] ?? 0) + s.durationSeconds;
      totalSeconds += s.durationSeconds;
      final acc = tasks.putIfAbsent(s.taskId, _TaskAcc.new);
      acc.count += 1;
      acc.seconds += s.durationSeconds;
      if (s.taskTitle != null) acc.title = s.taskTitle;
    }

    DayTotal totalFor(DateTime day) =>
        DayTotal(day: day, count: counts[day] ?? 0, seconds: seconds[day] ?? 0);

    final today = dayOf(now);
    final goal = dailyGoal < 1 ? 1 : dailyGoal;
    bool met(DateTime day) => (counts[day] ?? 0) >= goal;

    var streak = 0;
    var cursor = met(today) ? today : _addDays(today, -1);
    while (met(cursor)) {
      streak += 1;
      cursor = _addDays(cursor, -1);
    }

    var best = 0;
    var run = 0;
    DateTime? previous;
    final metDays = counts.keys.where(met).toList()..sort();
    for (final day in metDays) {
      run = (previous != null && _addDays(previous, 1) == day) ? run + 1 : 1;
      if (run > best) best = run;
      previous = day;
    }

    final byTask =
        tasks.entries
            .map(
              (e) => TaskTotal(
                taskId: e.key,
                title: e.value.title,
                count: e.value.count,
                seconds: e.value.seconds,
              ),
            )
            .toList()
          ..sort((a, b) => b.seconds.compareTo(a.seconds));

    return StatsSummary(
      today: totalFor(today),
      last7Days: [for (var i = 6; i >= 0; i--) totalFor(_addDays(today, -i))],
      totalCount: sorted.length,
      totalSeconds: totalSeconds,
      currentStreak: streak,
      bestStreak: best < streak ? streak : best,
      dailyGoal: goal,
      byTask: byTask,
      history: sorted.reversed.toList(growable: false),
    );
  }
}

class _TaskAcc {
  int count = 0;
  int seconds = 0;
  String? title;
}

/// A row of the history list: either a day header or a session under it.
sealed class HistoryEntry {
  const HistoryEntry();
}

class HistoryDay extends HistoryEntry {
  const HistoryDay(this.day);

  /// Local midnight.
  final DateTime day;
}

class HistorySession extends HistoryEntry {
  const HistorySession(this.session);

  final FocusSession session;
}

/// Interleaves day headers into [newestFirst] sessions. Called on the loaded
/// page only, so its cost grows with what is on screen, not with the log.
List<HistoryEntry> historyEntries(Iterable<FocusSession> newestFirst) {
  final entries = <HistoryEntry>[];
  DateTime? current;
  for (final s in newestFirst) {
    final day = StatsSummary.dayOf(s.endedAt);
    if (day != current) {
      current = day;
      entries.add(HistoryDay(day));
    }
    entries.add(HistorySession(s));
  }
  return entries;
}
