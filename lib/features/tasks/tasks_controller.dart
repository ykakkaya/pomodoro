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

  /// Logs a finished focus session against the first active task. When the
  /// task reaches its estimate it is automatically marked complete.
  void logPomodoro() {
    final index = state.indexWhere((t) => !t.isCompleted);
    if (index == -1) return;
    final t = state[index];
    final done = t.completedPomodoros + 1;
    final next = [...state];
    next[index] = t.copyWith(
      completedPomodoros: done,
      isCompleted: done >= t.estimated,
    );
    _commit(next);
  }
}

final tasksProvider =
    NotifierProvider<TasksController, List<Task>>(TasksController.new);

/// The next task the user should work on (first not-completed task), or null.
final nextTaskProvider = Provider<Task?>((ref) {
  final tasks = ref.watch(tasksProvider);
  for (final t in tasks) {
    if (!t.isCompleted) return t;
  }
  return null;
});
