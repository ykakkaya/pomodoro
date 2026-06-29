import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../timer/timer_controller.dart';
import 'task_model.dart';
import 'tasks_controller.dart';
import 'widgets/task_editor_sheet.dart';

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  Future<void> _addTask(BuildContext context, WidgetRef ref) async {
    final result = await TaskEditorSheet.show(context);
    if (result is TaskSaved) {
      ref.read(tasksProvider.notifier).add(result.title, result.estimated);
    }
  }

  /// Makes the tapped task the one the timer works on, then jumps to the
  /// countdown so the user can start (or keep) the sequence on it.
  void _startTask(BuildContext context, WidgetRef ref, Task task) {
    if (!task.isCompleted) {
      ref.read(activeTaskIdProvider.notifier).select(task.id);
    }
    context.go('/timer');
  }

  Future<void> _editTask(
      BuildContext context, WidgetRef ref, Task task) async {
    final result = await TaskEditorSheet.show(context, task: task);
    switch (result) {
      case TaskSaved(:final title, :final estimated):
        ref
            .read(tasksProvider.notifier)
            .edit(task.id, title: title, estimated: estimated);
      case TaskDeleted():
        ref.read(tasksProvider.notifier).remove(task.id);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final tasks = ref.watch(tasksProvider);
    final timer = ref.watch(timerProvider);
    final active = ref.watch(activeTaskProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppTheme.lg,
        title: Row(
          children: [
            Icon(Icons.timer_outlined, color: scheme.primary),
            const SizedBox(width: AppTheme.sm),
            Text(
              'appName'.tr(),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addTask(context, ref),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        ),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppTheme.lg, AppTheme.sm, AppTheme.lg, AppTheme.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('tasks.title'.tr(),
                      style: Theme.of(context).textTheme.headlineLarge),
                  const SizedBox(height: AppTheme.sm),
                  Row(
                    children: [
                      for (var i = 0; i < timer.longBreakInterval; i++)
                        Container(
                          margin: const EdgeInsets.only(right: 4),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < timer.cyclePosition
                                ? scheme.primary
                                : scheme.outlineVariant,
                          ),
                        ),
                      const SizedBox(width: AppTheme.sm),
                      Text(
                        'tasks.pomodoroProgress'.tr(args: [
                          '${timer.cyclePosition}',
                          '${timer.longBreakInterval}',
                        ]),
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: tasks.isEmpty
                  ? _EmptyState()
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.only(bottom: 96),
                      buildDefaultDragHandles: false,
                      itemCount: tasks.length,
                      onReorderItem: ref.read(tasksProvider.notifier).reorder,
                      itemBuilder: (context, index) {
                        final task = tasks[index];
                        return _TaskTile(
                          key: ValueKey(task.id),
                          task: task,
                          index: index,
                          isActive: task.id == active?.id,
                          onTap: () => _startTask(context, ref, task),
                          onToggle: () =>
                              ref.read(tasksProvider.notifier).toggle(task.id),
                          onEdit: () => _editTask(context, ref, task),
                          onDelete: () =>
                              ref.read(tasksProvider.notifier).remove(task.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({
    super.key,
    required this.task,
    required this.index,
    required this.isActive,
    required this.onTap,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final Task task;
  final int index;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = task.isCompleted;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppTheme.lg, 0, AppTheme.lg, AppTheme.sm),
      child: Dismissible(
        key: ValueKey('dismiss_${task.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: AppTheme.lg),
          decoration: BoxDecoration(
            color: scheme.errorContainer,
            borderRadius: BorderRadius.circular(AppTheme.radiusXl),
          ),
          child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
        ),
        onDismissed: (_) => onDelete(),
        child: Opacity(
          opacity: done ? 0.6 : 1,
          child: Card(
            shape: isActive
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                    side: BorderSide(color: scheme.primary, width: 1.5),
                  )
                : null,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radiusXl),
              onTap: onTap,
              onLongPress: onEdit,
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.md),
                child: Row(
                  children: [
                    Checkbox(
                      value: done,
                      onChanged: (_) => onToggle(),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(width: AppTheme.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w500,
                                  decoration: done
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                          ),
                          Text(
                            done
                                ? 'tasks.pomodoroCount'.tr(args: [
                                    '${task.completedPomodoros}',
                                    '${task.estimated}',
                                  ])
                                : 'tasks.estimated'
                                    .tr(args: ['${task.estimated}']),
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    if (done)
                      Icon(Icons.check_circle, color: scheme.primary)
                    else
                      ReorderableDragStartListener(
                        index: index,
                        child: Icon(Icons.drag_indicator,
                            color: scheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: scheme.secondaryContainer.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Icon(Icons.checklist,
                size: 56, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppTheme.md),
          Text(
            'tasks.emptyState'.tr(),
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
