import 'dart:convert';

/// A tiny checklist item inside a task — keeps big tasks from feeling huge.
class Subtask {
  final String id;
  String title;
  bool done;

  Subtask({
    String? id,
    required this.title,
    this.done = false,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch.toString();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'done': done,
      };

  factory Subtask.fromJson(Map<String, dynamic> json) => Subtask(
        id: json['id'] as String?,
        title: json['title'] as String? ?? '',
        done: json['done'] as bool? ?? false,
      );

  static List<Subtask> listFromJson(String raw) {
    try {
      final decoded = json.decode(raw) as List<dynamic>;
      return decoded
          .map((e) => Subtask.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <Subtask>[];
    }
  }

  static String listToJson(List<Subtask> items) =>
      json.encode(items.map((e) => e.toJson()).toList());
}
