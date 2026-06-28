import 'package:flutter_test/flutter_test.dart';

import 'package:pomodoro/features/timer/timer_state.dart';

void main() {
  group('TimerState', () {
    TimerState make({int timeLeft = 1500, int total = 1500}) => TimerState(
          phase: TimerPhase.focus,
          timeLeft: timeLeft,
          totalSeconds: total,
          isRunning: false,
          completedFocusSessions: 0,
          longBreakInterval: 4,
        );

    test('formats remaining time as mm:ss', () {
      expect(make(timeLeft: 1500).formatted, '25:00');
      expect(make(timeLeft: 65).formatted, '01:05');
      expect(make(timeLeft: 9).formatted, '00:09');
    });

    test('progress is elapsed fraction', () {
      expect(make(timeLeft: 1500, total: 1500).progress, 0.0);
      expect(make(timeLeft: 750, total: 1500).progress, 0.5);
      expect(make(timeLeft: 0, total: 1500).progress, 1.0);
    });

    test('cyclePosition wraps at the long-break interval', () {
      final s = TimerState(
        phase: TimerPhase.focus,
        timeLeft: 0,
        totalSeconds: 1500,
        isRunning: false,
        completedFocusSessions: 5,
        longBreakInterval: 4,
      );
      expect(s.cyclePosition, 1);
    });
  });
}
