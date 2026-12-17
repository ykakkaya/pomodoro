import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'task_model.dart';

/// Manages the task list: add, edit, toggle, delete, reorder and logging a
/// completed pomodoro against the first unfinished task. Every mutation is
/// persisted to disk.
class TasksController extends Notifier<List<Task>> {
  @override
  List<Task> build() => ref.read(initialTasksProvider);

  void _commit(List<Task> next) {
    state = next;
    ref.read(prefsServiceProvider).saveTasks(next);
  }

  /// Stable, ordering-friendly id derived from the largest existing numeric id.
  String _nextId() {
    var max = 0;
    for (final t in state) {
      final n = int.tryParse(t.id.replaceAll(RegExp(r'[^0-9]'), ''));
      if (n != null && n > max) max = n;
    }
    return 't${max + 1}';
  }

  void add(String title, int estimated) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    _commit([
      ...state,
      Task(id: _nextId(), title: trimmed, estimated: estimated),
    ]);
  }

  void edit(String id, {required String title, required int estimated}) {
    _commit([
      for (final t in state)
        if (t.id == id)
          t.copyWith(title: title.trim(), estimated: estimated)
        else
          t,
    ]);
  }

  void toggle(String id) {
    _commit([
      for (final t in state)
        if (t.id == id) t.copyWith(isCompleted: !t.isCompleted) else t,
    ]);
  }

  void remove(String id) {
    if (ref.read(activeTaskIdProvider) == id) {
      ref.read(activeTaskIdProvider.notifier).clear();
    }
    _commit(state.where((t) => t.id != id).toList());
  }

  /// Used with [ReorderableListView]'s `onReorderItem`, where [newIndex] is
  /// already adjusted for the removed item — so no off-by-one correction here.
  void reorder(int oldIndex, int newIndex) {
    final list = [...state];
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    _commit(list);
  }

  /// Logs a finished focus session against the active task — the one the user
  /// selected, or the first unfinished task as a fallback. When the task reaches
  /// its estimate it is marked complete and the active selection is cleared so
  /// the next unfinished task takes over automatically (sequential flow).
  ///
  /// Returns the task as it was before crediting (null if there was none), so
  /// the caller can record which task the session belonged to.
  Task? logPomodoro() {
    final selectedId = ref.read(activeTaskIdProvider);
    var index = -1;
    if (selectedId != null) {
      index = state.indexWhere((t) => t.id == selectedId && !t.isCompleted);
    }
    if (index == -1) {
      index = state.indexWhere((t) => !t.isCompleted);
    }
    if (index == -1) return null;
    final t = state[index];
    final done = t.completedPomodoros + 1;
    final isDone = done >= t.estimated;
    final next = [...state];
    next[index] = t.copyWith(completedPomodoros: done, isCompleted: isDone);
    _commit(next);
    if (isDone) {
      ref.read(activeTaskIdProvider.notifier).clear();
    }
    return t;
  }
}

final tasksProvider = NotifierProvider<TasksController, List<Task>>(
  TasksController.new,
);

/// Holds the id of the task the timer is currently working on. Null means
/// "fall back to the first unfinished task", which keeps the app crediting
/// tasks top-to-bottom until the user explicitly picks one.
///
/// The choice is persisted, so the timer keeps working on the same task after
/// the app is closed and reopened.
class ActiveTaskController extends Notifier<String?> {
  @override
  String? build() => ref.read(initialActiveTaskIdProvider);

  void _set(String? id) {
    if (state == id) return;
    state = id;
    ref.read(prefsServiceProvider).saveActiveTaskId(id);
  }

  void select(String id) => _set(id);
  void clear() => _set(null);
}

final activeTaskIdProvider = NotifierProvider<ActiveTaskController, String?>(
  ActiveTaskController.new,
);

/// The task the timer credits and displays: the explicitly selected one while
/// it is still unfinished, otherwise the first unfinished task in the list.
final activeTaskProvider = Provider<Task?>((ref) {
  final selectedId = ref.watch(activeTaskIdProvider);
  final tasks = ref.watch(tasksProvider);
  if (selectedId != null) {
    for (final t in tasks) {
      if (t.id == selectedId && !t.isCompleted) return t;
    }
  }
  for (final t in tasks) {
    if (!t.isCompleted) return t;
  }
  return null;
});
