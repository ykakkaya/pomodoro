import 'package:flutter/foundation.dart';

/// One finished (credited) focus session, kept for the statistics and history
/// screen. Sessions that were skipped or reset are never recorded.
@immutable
class FocusSession {
  const FocusSession({
    required this.endedAt,
    required this.durationSeconds,
    this.taskId,
    this.taskTitle,
  });

  /// Local wall-clock time the session ended. Decides which day it counts for.
  final DateTime endedAt;

  /// Planned length of the focus phase that was completed.
  final int durationSeconds;

  /// The task the session was credited to, if any. The title is captured at
  /// the time so history still reads well after the task is renamed or deleted.
  final String? taskId;
  final String? taskTitle;

  Map<String, dynamic> toJson() => {
    'end': endedAt.millisecondsSinceEpoch,
    'sec': durationSeconds,
    if (taskId != null) 'taskId': taskId,
    if (taskTitle != null) 'title': taskTitle,
  };

  factory FocusSession.fromJson(Map<String, dynamic> json) => FocusSession(
    endedAt: DateTime.fromMillisecondsSinceEpoch((json['end'] as num).toInt()),
    durationSeconds: (json['sec'] as num).toInt(),
    taskId: json['taskId'] as String?,
    taskTitle: json['title'] as String?,
  );
}
