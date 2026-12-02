import 'dart:convert';

/// A single task/note. The model stays backward compatible with the
/// original app's JSON (id, taskName, isCompleted, priority).
class TaskItem {
  final String id;
  String taskName;
  bool isCompleted;
  int priority; // 0 = none, 1 = low, 2 = medium, 3 = high
  List<String> tags;
  DateTime createdAt;
  String notes;
  bool isBrainDump;

  TaskItem({
    required this.id,
    required this.taskName,
    this.isCompleted = false,
    this.priority = 0,
    List<String>? tags,
    DateTime? createdAt,
    this.notes = '',
    this.isBrainDump = false,
  })  : tags = tags ?? <String>[],
        createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'taskName': taskName,
        'isCompleted': isCompleted,
        'priority': priority,
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'notes': notes,
        'isBrainDump': isBrainDump,
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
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
        notes: json['notes'] as String? ?? '',
        isBrainDump: json['isBrainDump'] as bool? ?? false,
      );

  /// Parse the whole task list stored by older versions of the app.
  static List<TaskItem> listFromJson(String raw) {
    final decoded = json.decode(raw) as List<dynamic>;
    return decoded
        .map((e) => TaskItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static String listToJson(List<TaskItem> tasks) =>
      json.encode(tasks.map((t) => t.toJson()).toList());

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
}
