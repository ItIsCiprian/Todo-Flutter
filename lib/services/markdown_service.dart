import '../models/task.dart';

/// Lightweight Obsidian-style markdown helpers: [[wikilinks]], backlinks and
/// a calm, plain-text view of a note. No heavy renderer, so the app keeps its
/// dyslexia-friendly typography everywhere.
class MarkdownService {
  static final _wiki = RegExp(r'\[\[([^\]]+)\]\]');

  /// Returns the link targets found in a piece of text.
  static List<String> linksIn(String text) => _wiki
      .allMatches(text)
      .map((m) => m.group(1)!.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  /// Removes common Markdown syntax for comfortable reading and speech.
  static String plainText(String markdown) => markdown
      .replaceAll(RegExp(r'^\s{0,3}#{1,6}\s+', multiLine: true), '')
      .replaceAll(RegExp(r'^\s*[-*+]\s+\[[ xX]\]\s*', multiLine: true), '☐ ')
      .replaceAll(RegExp(r'^\s*[-*+]\s+', multiLine: true), '• ')
      .replaceAll(RegExp(r'^\s*\d+[.)]\s+', multiLine: true), '')
      .replaceAll(RegExp(r'!\[([^\]]*)\]\([^)]+\)'), r'$1')
      .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]+\)'), r'$1')
      .replaceAll(RegExp(r'\[\[([^\]]+)\]\]'), r'$1')
      .replaceAll(RegExp(r'(`{1,3})(.*?)\1', dotAll: true), r'$2')
      .replaceAll(RegExp(r'(\*\*|__)(.*?)\1', dotAll: true), r'$2')
      .replaceAll(RegExp(r'(?<!\w)[*_~]|[*_~](?!\w)'), '')
      .trim();

  /// Notes/tasks that link to [title] (case-insensitive).
  static List<TaskItem> backlinksTo(String title, List<TaskItem> all) {
    final wanted = title.trim().toLowerCase();
    if (wanted.isEmpty) return <TaskItem>[];
    return all
        .where(
          (t) => linksIn(
            '${t.taskName} ${t.body}',
          ).any((link) => link.toLowerCase() == wanted),
        )
        .toList();
  }

  /// Simple, honest offline parser used when AI is off or unreachable.
  /// Understands the phrases people actually type: "tomorrow", "next
  /// Monday", "in 3 days", "urgent", "#tag".
  static Map<String, dynamic> parseQuickCapture(String raw) {
    var text = raw.trim();
    final tags = <String>[];
    final tagMatches = RegExp(r'(?:^|\s)#([\w-]+)').allMatches(text).toList();
    for (final m in tagMatches) {
      tags.add(m.group(1)!.toLowerCase());
    }
    text = text.replaceAll(RegExp(r'(?:^|\s)#[\w-]+'), ' ');

    int priority = 0;
    final lower = text.toLowerCase();
    if (lower.contains('urgent') ||
        lower.contains('asap') ||
        lower.contains('high priority')) {
      priority = 3;
      text = text.replaceAll(
        RegExp(r'\b(urgent|asap|high priority)\b', caseSensitive: false),
        ' ',
      );
    } else if (lower.contains('low priority')) {
      priority = 1;
      text = text.replaceAll(
        RegExp(r'low priority', caseSensitive: false),
        ' ',
      );
    }

    DateTime? due;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (RegExp(r'\btomorrow\b', caseSensitive: false).hasMatch(text)) {
      due = today.add(const Duration(days: 1));
      text = text.replaceAll(
        RegExp(r'\btomorrow\b', caseSensitive: false),
        ' ',
      );
    } else if (RegExp(
      r'\btoday\b|\btonight\b',
      caseSensitive: false,
    ).hasMatch(text)) {
      due = today;
      text = text.replaceAll(
        RegExp(r'\b(today|tonight)\b', caseSensitive: false),
        ' ',
      );
    } else if (RegExp(r'\bnext week\b', caseSensitive: false).hasMatch(text)) {
      due = today.add(const Duration(days: 7));
      text = text.replaceAll(RegExp(r'next week', caseSensitive: false), ' ');
    } else {
      final inDays = RegExp(
        r'\bin (\d+) days?\b',
        caseSensitive: false,
      ).firstMatch(text);
      if (inDays != null) {
        due = today.add(Duration(days: int.tryParse(inDays.group(1)!) ?? 0));
        text = text.replaceAll(inDays.group(0)!, ' ');
      } else {
        final weekdays = <String, int>{
          'monday': 1,
          'tuesday': 2,
          'wednesday': 3,
          'thursday': 4,
          'friday': 5,
          'saturday': 6,
          'sunday': 7,
        };
        for (final entry in weekdays.entries) {
          final pattern = RegExp(
            r'\b(?:next |on )?' + entry.key + r'\b',
            caseSensitive: false,
          );
          final match = pattern.firstMatch(text);
          if (match != null) {
            var days = entry.value - now.weekday;
            if (days <= 0) days += 7;
            if (match.group(0)!.toLowerCase().startsWith('next')) days += 7;
            due = today.add(Duration(days: days));
            text = text.replaceAll(match.group(0)!, ' ');
            break;
          }
        }
      }
    }

    return {
      'title': text.replaceAll(RegExp(r'\s+'), ' ').trim(),
      'tags': tags,
      'priority': priority,
      'due': due?.toIso8601String(),
    };
  }

  /// Turns one note into a clean Markdown document for export.
  static String noteToMarkdown(TaskItem task) {
    final buffer = StringBuffer('# ${task.taskName}\n\n');
    if (task.dueDate != null) buffer.writeln('Due: ${task.dueLabel}\n');
    if (task.tags.isNotEmpty) {
      buffer.writeln('Tags: ${task.tags.map((t) => '#$t').join(' ')}\n');
    }
    buffer.writeln(task.body.trim());
    if (task.subtasks.isNotEmpty) {
      buffer.writeln('\n## Steps');
      for (final s in task.subtasks) {
        buffer.writeln('- [${s.done ? 'x' : ' '}] ${s.title}');
      }
    }
    return buffer.toString();
  }
}
