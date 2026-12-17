import 'package:flutter/foundation.dart';

/// A single focus task. [estimated] is the planned number of pomodoros and
/// [completedPomodoros] tracks how many focus sessions have been logged against
/// it. A task can also be marked done manually via [isCompleted].
@immutable
class Task {
  const Task({
    required this.id,
    required this.title,
    this.estimated = 1,
    this.completedPomodoros = 0,
    this.isCompleted = false,
  });

  final String id;
  final String title;
  final int estimated;
  final int completedPomodoros;
  final bool isCompleted;

  Task copyWith({
    String? title,
    int? estimated,
    int? completedPomodoros,
    bool? isCompleted,
  }) {
    return Task(
      id: id,
      title: title ?? this.title,
      estimated: estimated ?? this.estimated,
      completedPomodoros: completedPomodoros ?? this.completedPomodoros,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'estimated': estimated,
    'completedPomodoros': completedPomodoros,
    'isCompleted': isCompleted,
  };

  factory Task.fromJson(Map<String, dynamic> json) => Task(
    id: json['id'] as String,
    title: json['title'] as String,
    estimated: (json['estimated'] as num?)?.toInt() ?? 1,
    completedPomodoros: (json['completedPomodoros'] as num?)?.toInt() ?? 0,
    isCompleted: json['isCompleted'] as bool? ?? false,
  );
}
