import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../task_model.dart';

/// Outcome of the task editor sheet.
sealed class TaskEditorResult {
  const TaskEditorResult();
}

class TaskSaved extends TaskEditorResult {
  const TaskSaved({required this.title, required this.estimated});
  final String title;
  final int estimated;
}

class TaskDeleted extends TaskEditorResult {
  const TaskDeleted();
}

/// Bottom sheet for creating or editing a task. Returns a [TaskSaved] on save,
/// a [TaskDeleted] when the user confirms deletion, or null on cancel.
class TaskEditorSheet extends StatefulWidget {
  const TaskEditorSheet({super.key, this.task});

  final Task? task;

  static Future<TaskEditorResult?> show(BuildContext context, {Task? task}) {
    return showModalBottomSheet<TaskEditorResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TaskEditorSheet(task: task),
    );
  }

  @override
  State<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<TaskEditorSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.task?.title ?? '',
  );
  late int _estimated = widget.task?.estimated ?? 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _controller.text.trim();
    if (title.isEmpty) return;
    Navigator.of(context).pop(TaskSaved(title: title, estimated: _estimated));
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('tasks.delete'.tr()),
        content: Text('tasks.deleteConfirm'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('tasks.cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('tasks.delete'.tr()),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      Navigator.of(context).pop(const TaskDeleted());
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.task != null;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        left: AppTheme.lg,
        right: AppTheme.lg,
        top: AppTheme.sm,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppTheme.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  (isEdit ? 'tasks.editTask' : 'tasks.newTask').tr(),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              if (isEdit)
                IconButton(
                  tooltip: 'tasks.delete'.tr(),
                  onPressed: _confirmDelete,
                  icon: Icon(Icons.delete_outline, color: scheme.error),
                ),
            ],
          ),
          const SizedBox(height: AppTheme.md),
          TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'tasks.taskName'.tr(),
              hintText: 'tasks.taskNameHint'.tr(),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusXl),
              ),
            ),
          ),
          const SizedBox(height: AppTheme.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'tasks.estimatedPomodoros'.tr(),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: _estimated > 1
                        ? () => setState(() => _estimated--)
                        : null,
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '$_estimated',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: _estimated < 12
                        ? () => setState(() => _estimated++)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppTheme.lg),
          FilledButton(
            onPressed: _submit,
            child: Text((isEdit ? 'tasks.save' : 'tasks.add').tr()),
          ),
        ],
      ),
    );
  }
}
