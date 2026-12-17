import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bar_title.dart';
import '../settings/settings_controller.dart';
import '../tasks/tasks_controller.dart';
import 'focus_session.dart';
import 'stats_controller.dart';
import 'stats_summary.dart';

/// Formats a number of seconds as "1 h 25 min" / "25 min" in the app language.
String formatFocusDuration(int seconds) {
  final minutes = (seconds / 60).round();
  if (minutes >= 60) {
    return 'stats.durationHm'.tr(args: ['${minutes ~/ 60}', '${minutes % 60}']);
  }
  return 'stats.durationM'.tr(args: ['$minutes']);
}

/// The history can span a year of sessions, so it is paged: [_pageSize] rows
/// are built at first and the next page is added as the user scrolls near the
/// end. Rows are built lazily by a sliver list, so only what is on screen is
/// ever laid out.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  static const _pageSize = 20;

  /// Start loading the next page this far before the end of the list.
  static const _loadAhead = 600.0;

  final _scroll = ScrollController();
  int _shown = _pageSize;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _maybeLoadMore() {
    if (!_scroll.hasClients) return;
    final total = ref.read(statsSummaryProvider).history.length;
    if (_shown >= total) return;
    if (_scroll.position.extentAfter < _loadAhead) {
      setState(() => _shown = (_shown + _pageSize).clamp(0, total));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = ref.watch(statsSummaryProvider);
    final hasData = summary.totalCount > 0;
    final history = summary.history;
    final shown = _shown.clamp(0, history.length);
    final entries = historyEntries(history.take(shown));
    final hasMore = shown < history.length;

    // A short page may not fill the screen, so no scroll event would ever ask
    // for more; check again once laid out.
    if (hasMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
    }

    const side = EdgeInsets.symmetric(horizontal: AppTheme.lg);

    return Scaffold(
      appBar: AppBar(titleSpacing: AppTheme.lg, title: const AppBarTitle()),
      body: SafeArea(
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.lg,
                AppTheme.sm,
                AppTheme.lg,
                0,
              ),
              sliver: SliverList.list(
                children: [
                  Text(
                    'stats.title'.tr(),
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: AppTheme.xs),
                  Text(
                    'stats.subtitle'.tr(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppTheme.lg),
                  _GoalCard(summary: summary),
                  const SizedBox(height: AppTheme.md),
                  if (!hasData)
                    const _EmptyState()
                  else ...[
                    _SummaryTiles(summary: summary),
                    const SizedBox(height: AppTheme.md),
                    _WeekChart(summary: summary),
                    const SizedBox(height: AppTheme.xl),
                    _SectionTitle('stats.byTask'.tr()),
                    const SizedBox(height: AppTheme.md),
                    _ByTaskCard(totals: summary.byTask),
                    const SizedBox(height: AppTheme.xl),
                    _SectionTitle('stats.history'.tr()),
                    const SizedBox(height: AppTheme.md),
                  ],
                ],
              ),
            ),
            if (hasData)
              SliverPadding(
                padding: side,
                sliver: SliverList.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, i) => switch (entries[i]) {
                    HistoryDay(:final day) => _HistoryDayHeader(
                      day: day,
                      first: i == 0,
                    ),
                    HistorySession(:final session) => _HistoryTile(
                      session: session,
                    ),
                  },
                ),
              ),
            SliverToBoxAdapter(
              child: hasMore
                  ? const Padding(
                      padding: EdgeInsets.all(AppTheme.lg),
                      child: Center(
                        child: SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                      ),
                    )
                  : const SizedBox(height: AppTheme.xxl),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.headlineMedium);
}

/// Today's progress toward the daily goal plus the current and best streak.
/// Tapping it adjusts the goal.
class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.summary});

  final StatsSummary summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final done = summary.today.count;
    final goal = summary.dailyGoal;
    final met = summary.todayGoalMet;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        onTap: () => _GoalSheet.show(context),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.lg),
          child: Column(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 76,
                    height: 76,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: (done / goal).clamp(0.0, 1.0),
                          strokeWidth: 8,
                          strokeCap: StrokeCap.round,
                          backgroundColor: scheme.surfaceContainerHighest,
                        ),
                        Center(
                          child: met
                              ? Icon(Icons.check, color: scheme.primary)
                              : Text(
                                  '$done/$goal',
                                  style: text.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppTheme.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'stats.today'.tr(),
                          style: text.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'stats.goalProgress'.tr(args: ['$done', '$goal']),
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          met
                              ? 'stats.goalMet'.tr()
                              : 'stats.goalLeft'.tr(args: ['${goal - done}']),
                          style: text.bodyMedium?.copyWith(
                            color: met
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.tune, size: 20, color: scheme.onSurfaceVariant),
                ],
              ),
              const Divider(height: AppTheme.xl),
              Row(
                children: [
                  Expanded(
                    child: _StreakStat(
                      icon: Icons.local_fire_department,
                      color: summary.currentStreak > 0
                          ? const Color(0xFFF97316)
                          : scheme.outline,
                      label: 'stats.streak'.tr(),
                      days: summary.currentStreak,
                    ),
                  ),
                  Expanded(
                    child: _StreakStat(
                      icon: Icons.emoji_events_outlined,
                      color: scheme.tertiary,
                      label: 'stats.bestStreak'.tr(),
                      days: summary.bestStreak,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StreakStat extends StatelessWidget {
  const _StreakStat({
    required this.icon,
    required this.color,
    required this.label,
    required this.days,
  });

  final IconData icon;
  final Color color;
  final String label;
  final int days;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(width: AppTheme.sm),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'stats.days'.plural(days),
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                label,
                style: text.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lets the user change the daily goal right where its progress is shown.
class _GoalSheet extends ConsumerWidget {
  const _GoalSheet();

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => const _GoalSheet(),
  );

  static const _min = 1;
  static const _max = 16;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(settingsProvider.select((s) => s.dailyGoal));
    final controller = ref.read(settingsProvider.notifier);
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.lg,
          0,
          AppTheme.lg,
          AppTheme.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('settings.dailyGoal'.tr(), style: text.headlineMedium),
            const SizedBox(height: AppTheme.xs),
            Text(
              'settings.dailyGoalDesc'.tr(),
              style: text.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppTheme.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  onPressed: goal > _min
                      ? () => controller.setDailyGoal(goal - 1)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 72,
                  child: Text(
                    '$goal',
                    textAlign: TextAlign.center,
                    style: text.displaySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: goal < _max
                      ? () => controller.setDailyGoal(goal + 1)
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryTiles extends StatelessWidget {
  const _SummaryTiles({required this.summary});

  final StatsSummary summary;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Tile(
              label: 'stats.today'.tr(),
              value: formatFocusDuration(summary.today.seconds),
            ),
          ),
          const SizedBox(width: AppTheme.sm),
          Expanded(
            child: _Tile(
              label: 'stats.last7'.tr(),
              value: formatFocusDuration(summary.last7Seconds),
            ),
          ),
          const SizedBox(width: AppTheme.sm),
          Expanded(
            child: _Tile(
              label: 'stats.allTime'.tr(),
              value: formatFocusDuration(summary.totalSeconds),
              detail:
                  '${summary.totalCount} ${'stats.pomodoros'.tr().toLowerCase()}',
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, this.detail});

  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 2,
              style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppTheme.xs),
            // Long totals ("99 h 35 min") shrink to fit rather than wrap.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                value,
                maxLines: 1,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (detail != null)
              Text(
                detail!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pomodoros per day over the last week, with the daily goal as a guide line.
/// Days that met the goal use the full accent color.
class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.summary});

  final StatsSummary summary;

  static const _chartHeight = 132.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final locale = context.locale.toString();
    final days = summary.last7Days;
    final goal = summary.dailyGoal;
    final peak = days.fold(goal, (m, d) => d.count > m ? d.count : m);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('stats.last7'.tr(), style: text.titleMedium),
            const SizedBox(height: AppTheme.lg),
            SizedBox(
              height: _chartHeight,
              child: Stack(
                children: [
                  // Goal guide line.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: _barArea * goal / peak,
                    child: Container(height: 1, color: scheme.outlineVariant),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final d in days)
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (d.count > 0)
                                Text(
                                  '${d.count}',
                                  style: text.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              const SizedBox(height: 2),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                width: 22,
                                height: d.count == 0
                                    ? 3
                                    : _barArea * d.count / peak,
                                decoration: BoxDecoration(
                                  color: d.count >= goal
                                      ? scheme.primary
                                      : scheme.primary.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.sm),
            Row(
              children: [
                for (final d in days)
                  Expanded(
                    child: Text(
                      DateFormat.E(locale).format(d.day),
                      textAlign: TextAlign.center,
                      style: text.labelSmall?.copyWith(
                        color: d.day == summary.today.day
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                        fontWeight: d.day == summary.today.day
                            ? FontWeight.w700
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Height available to the tallest bar, leaving room for its count label.
  static const _barArea = _chartHeight - 20;
}

class _ByTaskCard extends ConsumerWidget {
  const _ByTaskCard({required this.totals});

  final List<TaskTotal> totals;

  static const _limit = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final tasks = {for (final t in ref.watch(tasksProvider)) t.id: t};
    final shown = totals.take(_limit).toList();
    final top = shown.isEmpty ? 1 : shown.first.seconds;

    String titleOf(TaskTotal t) {
      if (t.taskId == null) return 'stats.noTask'.tr();
      // Prefer the live title (the task may have been renamed since).
      return tasks[t.taskId]?.title ?? t.title ?? 'stats.deletedTask'.tr();
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.lg),
        child: Column(
          children: [
            for (final (i, t) in shown.indexed) ...[
              if (i > 0) const SizedBox(height: AppTheme.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      titleOf(t),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: t.taskId == null
                            ? scheme.onSurfaceVariant
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTheme.sm),
                  Text(
                    '${t.count} · ${formatFocusDuration(t.seconds)}',
                    style: text.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                child: LinearProgressIndicator(
                  value: t.seconds / top,
                  minHeight: 6,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Day header in the history list: "Today", "Yesterday" or a date.
class _HistoryDayHeader extends StatelessWidget {
  const _HistoryDayHeader({required this.day, required this.first});

  final DateTime day;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final today = StatsSummary.dayOf(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final label = day == today
        ? 'stats.today'.tr()
        : day == yesterday
        ? 'stats.yesterday'.tr()
        : DateFormat.MMMEd(context.locale.toString()).format(day);
    return Padding(
      padding: EdgeInsets.only(
        top: first ? 0 : AppTheme.md,
        bottom: AppTheme.sm,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// One finished session in the history list.
class _HistoryTile extends ConsumerWidget {
  const _HistoryTile({required this.session});

  final FocusSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    // Prefer the live title (the task may have been renamed since).
    final liveTitle = session.taskId == null
        ? null
        : ref.watch(
            tasksProvider.select(
              (tasks) =>
                  tasks.where((t) => t.id == session.taskId).firstOrNull?.title,
            ),
          );
    final title = session.taskId == null
        ? 'stats.noTask'.tr()
        : liveTitle ?? session.taskTitle ?? 'stats.deletedTask'.tr();
    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.sm),
      child: ListTile(
        leading: Icon(Icons.check_circle, color: scheme.primary),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          DateFormat.Hm(context.locale.toString()).format(session.endedAt),
        ),
        trailing: Text(
          formatFocusDuration(session.durationSeconds),
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.xl),
      child: Column(
        children: [
          Icon(Icons.insights_outlined, size: 56, color: scheme.outline),
          const SizedBox(height: AppTheme.md),
          Text('stats.emptyTitle'.tr(), style: text.titleLarge),
          const SizedBox(height: AppTheme.xs),
          Text(
            'stats.emptyBody'.tr(),
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
