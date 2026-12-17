import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro/features/stats/focus_session.dart';
import 'package:pomodoro/features/stats/stats_summary.dart';

FocusSession _at(
  DateTime t, {
  int minutes = 25,
  String? taskId,
  String? title,
}) => FocusSession(
  endedAt: t,
  durationSeconds: minutes * 60,
  taskId: taskId,
  taskTitle: title,
);

/// [n] sessions on the day [daysAgo] days before [now].
List<FocusSession> _day(DateTime now, int daysAgo, int n) => [
  for (var i = 0; i < n; i++)
    _at(DateTime(now.year, now.month, now.day - daysAgo, 9, i)),
];

void main() {
  final now = DateTime(2026, 12, 17, 15, 30);

  group('StatsSummary totals', () {
    test('empty log yields zeros', () {
      final s = StatsSummary.compute(const [], now: now, dailyGoal: 4);
      expect(s.today.count, 0);
      expect(s.totalCount, 0);
      expect(s.currentStreak, 0);
      expect(s.bestStreak, 0);
      expect(s.last7Days, hasLength(7));
      expect(s.last7Days.last.day, DateTime(2026, 12, 17));
    });

    test('counts today, last 7 days and all time separately', () {
      final s = StatsSummary.compute(
        [..._day(now, 0, 2), ..._day(now, 3, 1), ..._day(now, 10, 5)],
        now: now,
        dailyGoal: 4,
      );
      expect(s.today.count, 2);
      expect(s.today.seconds, 2 * 25 * 60);
      expect(s.last7Seconds, 3 * 25 * 60);
      expect(s.totalCount, 8);
      expect(s.last7Days[3].count, 1); // 3 days ago
    });

    test('session just before midnight belongs to that day', () {
      final s = StatsSummary.compute(
        [_at(DateTime(2026, 12, 16, 23, 59, 59))],
        now: now,
        dailyGoal: 1,
      );
      expect(s.today.count, 0);
      expect(s.last7Days[5].count, 1);
    });
  });

  group('StatsSummary streaks', () {
    test('today counts once its goal is met', () {
      final s = StatsSummary.compute(
        [..._day(now, 0, 2), ..._day(now, 1, 2), ..._day(now, 2, 2)],
        now: now,
        dailyGoal: 2,
      );
      expect(s.currentStreak, 3);
      expect(s.todayGoalMet, isTrue);
    });

    test('streak through yesterday stays alive before today is met', () {
      final s = StatsSummary.compute(
        [..._day(now, 0, 1), ..._day(now, 1, 2), ..._day(now, 2, 2)],
        now: now,
        dailyGoal: 2,
      );
      expect(s.currentStreak, 2);
      expect(s.todayGoalMet, isFalse);
    });

    test('a missed day breaks the streak; best streak remembers', () {
      final s = StatsSummary.compute(
        [
          ..._day(now, 1, 2),
          // day 2 missed (only 1 of 2)
          ..._day(now, 2, 1),
          ..._day(now, 3, 2),
          ..._day(now, 4, 2),
          ..._day(now, 5, 3),
        ],
        now: now,
        dailyGoal: 2,
      );
      expect(s.currentStreak, 1);
      expect(s.bestStreak, 3);
    });

    test('streak spans a DST change and a month boundary', () {
      // Europe/US DST shifts happen in March/October/November; calendar math
      // must not skip or repeat a day around them.
      final march = DateTime(2026, 4, 1, 12);
      final s = StatsSummary.compute(
        [for (var d = 0; d < 10; d++) ..._day(march, d, 1)],
        now: march,
        dailyGoal: 1,
      );
      expect(s.currentStreak, 10);
      expect(s.bestStreak, 10);
    });

    test('goal below 1 is treated as 1', () {
      final s = StatsSummary.compute(_day(now, 0, 1), now: now, dailyGoal: 0);
      expect(s.dailyGoal, 1);
      expect(s.currentStreak, 1);
    });
  });

  group('StatsSummary per task and history', () {
    test('groups by task, latest title wins, most focused first', () {
      final s = StatsSummary.compute(
        [
          _at(DateTime(2026, 12, 15, 9), taskId: 'a', title: 'Old name'),
          _at(DateTime(2026, 12, 16, 9), taskId: 'a', title: 'New name'),
          _at(DateTime(2026, 12, 16, 10), taskId: 'b', title: 'B'),
          _at(DateTime(2026, 12, 17, 9)),
        ],
        now: now,
        dailyGoal: 4,
      );
      expect(s.byTask.first.taskId, 'a');
      expect(s.byTask.first.title, 'New name');
      expect(s.byTask.first.count, 2);
      expect(s.byTask.map((t) => t.taskId), containsAll([null, 'b']));
    });

    test('history is newest first and complete', () {
      final s = StatsSummary.compute(
        [for (var d = 0; d < 40; d++) ..._day(now, d, 1)],
        now: now,
        dailyGoal: 1,
      );
      expect(s.history, hasLength(40));
      expect(s.history.first.endedAt.isAfter(s.history.last.endedAt), isTrue);
    });

    test('history entries put one header before each day', () {
      final entries = historyEntries([
        _at(DateTime(2026, 12, 17, 15)),
        _at(DateTime(2026, 12, 17, 9)),
        _at(DateTime(2026, 12, 16, 23, 59)),
      ]);
      expect(entries.map((e) => e.runtimeType), [
        HistoryDay,
        HistorySession,
        HistorySession,
        HistoryDay,
        HistorySession,
      ]);
      expect((entries[3] as HistoryDay).day, DateTime(2026, 12, 16));
    });

    test('a page boundary inside a day keeps a single header', () {
      final day = [for (var h = 20; h > 0; h--) _at(DateTime(2026, 12, 17, h))];
      // Pages are re-grouped from the start, so growing the page never
      // duplicates the day header.
      expect(
        historyEntries(day.take(10)).whereType<HistoryDay>(),
        hasLength(1),
      );
      expect(historyEntries(day).whereType<HistoryDay>(), hasLength(1));
    });
  });

  test('FocusSession JSON round-trip', () {
    final session = _at(DateTime(2026, 12, 17, 9), taskId: 't1', title: 'X');
    final back = FocusSession.fromJson(session.toJson());
    expect(back.endedAt, session.endedAt);
    expect(back.durationSeconds, session.durationSeconds);
    expect(back.taskId, 't1');
    expect(back.taskTitle, 'X');
  });
}
