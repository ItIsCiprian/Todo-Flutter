import 'dart:convert';

import 'subtask.dart';

/// A task or note. The model stays backward compatible with every earlier
/// version of the app: unknown/missing fields simply get safe defaults.
class TaskItem {
  final String id;
  String taskName;
  bool isCompleted;
  int priority; // 0 = none, 1 = low, 2 = medium, 3 = high
  List<String> tags;
  DateTime createdAt;
  String notes; // kept for old data; use `body` for new markdown notes
  String body; // markdown body (Obsidian-style)
  bool isBrainDump;
  DateTime? dueDate;
  String? recurrence; // daily | weekly | monthly | yearly | null
  List<Subtask> subtasks;
  DateTime? completedAt;
  bool isNote; // a standalone note rather than an actionable task

  TaskItem({
    required this.id,
    required this.taskName,
    this.isCompleted = false,
    this.priority = 0,
    List<String>? tags,
    DateTime? createdAt,
    this.notes = '',
    String? body,
    this.isBrainDump = false,
    this.dueDate,
    this.recurrence,
    List<Subtask>? subtasks,
    this.completedAt,
    this.isNote = false,
  })  : tags = tags ?? <String>[],
        body = body ?? notes,
        subtasks = subtasks ?? <Subtask>[],
        createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'taskName': taskName,
        'isCompleted': isCompleted,
        'priority': priority,
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'notes': notes,
        'body': body,
        'isBrainDump': isBrainDump,
        'dueDate': dueDate?.toIso8601String(),
        'recurrence': recurrence,
        'subtasks': Subtask.listToJson(subtasks),
        'completedAt': completedAt?.toIso8601String(),
        'isNote': isNote,
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    final oldNotes = json['notes'] as String? ?? '';
    return TaskItem(
      id: json['id'] as String,
      taskName: json['taskName'] as String,
      isCompleted: json['isCompleted'] as bool? ?? false,
      priority: json['priority'] as int? ?? 0,
      tags: (json['tags'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[],
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      notes: oldNotes,
      body: json['body'] as String? ?? oldNotes,
      isBrainDump: json['isBrainDump'] as bool? ?? false,
      dueDate: json['dueDate'] != null
          ? DateTime.tryParse(json['dueDate'] as String)
          : null,
      recurrence: json['recurrence'] as String?,
      subtasks: json['subtasks'] != null
          ? Subtask.listFromJson(json['subtasks'] as String)
          : <Subtask>[],
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'] as String)
          : null,
      isNote: json['isNote'] as bool? ?? false,
    );
  }

  static List<TaskItem> listFromJson(String raw) {
    final decoded = json.decode(raw) as List<dynamic>;
    return decoded
        .map((e) => TaskItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static String listToJson(List<TaskItem> tasks) =>
      json.encode(tasks.map((t) => t.toJson()).toList());

  bool get isOverdue =>
      !isCompleted && dueDate != null && dueDate!.isBefore(DateTime.now());

  bool get isDueToday {
    if (dueDate == null) return false;
    final now = DateTime.now();
    return dueDate!.year == now.year &&
        dueDate!.month == now.month &&
        dueDate!.day == now.day;
  }

  String get dueLabel {
    if (dueDate == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    final diff = day.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    if (diff < 0) return '${-diff}d late';
    if (diff < 7) return 'In $diff days';
    return '${dueDate!.day}/${dueDate!.month}/${dueDate!.year}';
  }

  String get dateLabel {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff > 1 && diff < 7) return '$diff days ago';
    return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  }

  int get doneSubtasks => subtasks.where((s) => s.done).length;

  /// Returns a new task for the next recurrence period, or null.
  TaskItem? nextOccurrence() {
    if (recurrence == null) return null;
    final base = dueDate ?? DateTime.now();
    DateTime next;
    switch (recurrence) {
      case 'daily':
        next = base.add(const Duration(days: 1));
        break;
      case 'weekly':
        next = base.add(const Duration(days: 7));
        break;
      case 'monthly':
        next = DateTime(base.year, base.month + 1, base.day);
        break;
      case 'yearly':
        next = DateTime(base.year + 1, base.month, base.day);
        break;
      default:
        return null;
    }
    return TaskItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      taskName: taskName,
      priority: priority,
      tags: List<String>.from(tags),
      body: body,
      recurrence: recurrence,
      dueDate: next,
      subtasks: subtasks
          .map((s) => Subtask(title: s.title))
          .toList(),
      isNote: isNote,
    );
  }
}
