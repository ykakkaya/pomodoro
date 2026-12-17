import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bar_title.dart';
import '../settings/focus_sound.dart';
import '../settings/settings_controller.dart';
import '../settings/widgets/focus_sound_picker.dart';
import '../stats/stats_controller.dart';
import '../tasks/tasks_controller.dart';
import 'timer_controller.dart';
import 'timer_state.dart';
import 'widgets/timer_ring.dart';

class TimerScreen extends ConsumerWidget {
  const TimerScreen({super.key});

  String _phaseKey(TimerPhase phase) => switch (phase) {
    TimerPhase.focus => 'phase.focus',
    TimerPhase.shortBreak => 'phase.shortBreak',
    TimerPhase.longBreak => 'phase.longBreak',
  };

  String _startLabel(TimerState s) {
    if (s.isRunning) return 'timer.pause';
    final isFocus = s.phase == TimerPhase.focus;
    final fresh = s.timeLeft == s.totalSeconds;
    if (fresh) return isFocus ? 'timer.start' : 'timer.startBreak';
    return isFocus ? 'timer.resumeFocus' : 'timer.resumeBreak';
  }

  Future<bool> _confirm(
    BuildContext context, {
    required String titleKey,
    required String bodyKey,
    required String actionKey,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titleKey.tr()),
        content: Text(bodyKey.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('timer.cancel'.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(actionKey.tr()),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final state = ref.watch(timerProvider);
    final controller = ref.read(timerProvider.notifier);
    final activeTask = ref.watch(activeTaskProvider);
    final showActiveTask =
        state.phase == TimerPhase.focus && activeTask != null;
    final focusSound = ref.watch(settingsProvider.select((s) => s.focusSound));

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppTheme.lg,
        title: const AppBarTitle(),
        actions: [
          IconButton(
            tooltip: 'settings.focusSound'.tr(),
            onPressed: () => showFocusSoundSheet(context),
            icon: Icon(
              focusSoundIcon(focusSound),
              color: focusSound == FocusSound.none
                  ? scheme.onSurfaceVariant
                  : scheme.primary,
            ),
          ),
          IconButton(
            onPressed: () => context.go('/settings'),
            icon: Icon(Icons.settings_outlined, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(width: AppTheme.sm),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.lg,
            AppTheme.lg,
            AppTheme.lg,
            AppTheme.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showActiveTask) ...[
                _ActiveTaskBanner(
                  title: activeTask.title,
                  pomodorosDone: activeTask.completedPomodoros,
                  pomodorosTotal: activeTask.estimated,
                  running: state.isRunning,
                ),
              ],
              const SizedBox(height: AppTheme.md),
              const Center(child: _TodayGoalChip()),
              const SizedBox(height: AppTheme.lg),
              Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: state.isAlarmRinging ? controller.dismissAlarm : null,
                  child: TimerRing(
                    progress: state.progress,
                    time: state.formatted,
                    label: _phaseKey(state.phase).tr(),
                    alarmRinging: state.isAlarmRinging,
                    dismissHint: 'timer.tapToStop'.tr(),
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.xl),
              FilledButton(
                onPressed: controller.toggle,
                style: FilledButton.styleFrom(
                  backgroundColor: state.isRunning ? scheme.error : null,
                  foregroundColor: state.isRunning ? scheme.onError : null,
                ),
                child: Text(_startLabel(state).tr()),
              ),
              const SizedBox(height: AppTheme.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final confirmed = await _confirm(
                          context,
                          titleKey: 'timer.resetConfirmTitle',
                          bodyKey: 'timer.resetConfirmBody',
                          actionKey: 'timer.reset',
                        );
                        if (confirmed) controller.reset();
                      },
                      icon: const Icon(Icons.refresh, size: 20),
                      label: Text('timer.reset'.tr()),
                    ),
                  ),
                  const SizedBox(width: AppTheme.md),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final confirmed = await _confirm(
                          context,
                          titleKey: 'timer.skipConfirmTitle',
                          bodyKey: 'timer.skipConfirmBody',
                          actionKey: 'timer.skip',
                        );
                        if (confirmed) controller.skip();
                      },
                      icon: const Icon(Icons.skip_next, size: 20),
                      label: Text('timer.skip'.tr()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.xxl),
              Text(
                'timer.next'.tr(),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppTheme.md),
              _NextTaskCard(
                title: activeTask?.title ?? 'timer.noTask'.tr(),
                subtitle: activeTask == null
                    ? 'timer.addFirstTask'.tr()
                    : 'timer.periodsLeft'.tr(
                        args: [
                          (activeTask.estimated - activeTask.completedPomodoros)
                              .clamp(0, activeTask.estimated)
                              .toString(),
                        ],
                      ),
                onTap: () => context.go('/tasks'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Today's pomodoros against the daily goal, plus the streak. Opens the
/// statistics tab.
class _TodayGoalChip extends ConsumerWidget {
  const _TodayGoalChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final summary = ref.watch(statsSummaryProvider);
    final met = summary.todayGoalMet;
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    return Material(
      color: met
          ? scheme.primaryContainer
          : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        onTap: () => context.go('/stats'),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.md,
            vertical: 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                met ? Icons.check_circle : Icons.flag_outlined,
                size: 16,
                color: scheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                '${'stats.today'.tr()} ${summary.today.count}/${summary.dailyGoal}',
                style: labelStyle,
              ),
              if (summary.currentStreak > 0) ...[
                const SizedBox(width: AppTheme.sm),
                const Icon(
                  Icons.local_fire_department,
                  size: 16,
                  color: Color(0xFFF97316),
                ),
                const SizedBox(width: 2),
                Text('${summary.currentStreak}', style: labelStyle),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows which task the current focus session belongs to, right above the ring.
class _ActiveTaskBanner extends StatelessWidget {
  const _ActiveTaskBanner({
    required this.title,
    required this.pomodorosDone,
    required this.pomodorosTotal,
    required this.running,
  });

  final String title;
  final int pomodorosDone;
  final int pomodorosTotal;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.md,
        vertical: AppTheme.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            running ? Icons.play_circle : Icons.flag_outlined,
            size: 18,
            color: scheme.primary,
          ),
          const SizedBox(width: AppTheme.sm),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (running ? 'timer.workingOn' : 'timer.upNextTask').tr(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTheme.sm),
          Text(
            'tasks.pomodoroCount'.tr(
              args: ['$pomodorosDone', '$pomodorosTotal'],
            ),
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _NextTaskCard extends StatelessWidget {
  const _NextTaskCard({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.md),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppTheme.sm),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                ),
                child: Icon(
                  Icons.format_list_bulleted,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: AppTheme.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
