import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/task.dart';
import 'markdown_service.dart';

/// Talks to a local Ollama server. Every method degrades gracefully to a
/// simple offline rule if Ollama is off, so the app never gets stuck.
class AiService {
  final String endpoint;
  final String model;

  AiService({
    this.endpoint = 'http://127.0.0.1:11434',
    this.model = 'qwen3.8:27b',
  });

  // Local inference can be slow when other agents share the model.
  static const _timeout = Duration(seconds: 180);

  Future<bool> isAvailable() async {
    try {
      final response = await http
          .get(Uri.parse('$endpoint/api/tags'))
          .timeout(const Duration(seconds: 3));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _chat(String system, String prompt) async {
    try {
      final response = await http
          .post(
            Uri.parse('$endpoint/api/chat'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'model': model,
              'stream': false,
              'messages': [
                {'role': 'system', 'content': system},
                {'role': 'user', 'content': prompt},
              ],
              'options': {'temperature': 0.2, 'num_predict': 320},
            }),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) return null;
      final data = json.decode(response.body) as Map<String, dynamic>;
      return (data['message']?['content'] as String?)?.trim();
    } catch (_) {
      return null;
    }
  }

  static String _jsonOnly(String text) {
    var cleaned = text.replaceAll(RegExp(r'^```(?:json)?', caseSensitive: false), '').trim();
    if (cleaned.endsWith('```')) {
      cleaned = cleaned.substring(0, cleaned.length - 3).trim();
    }
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start >= 0 && end > start) return cleaned.substring(start, end + 1);
    return cleaned;
  }

  /// Parses a sentence into structured task fields.
  Future<Map<String, dynamic>> parseCapture(String raw) async {
    final reply = await _chat(
      'You parse task notes for a calm task app. Reply with ONLY a JSON object '
      'with keys: title (string), tags (array of short lowercase words), '
      'priority (0 none, 1 low, 2 medium, 3 high), due (ISO date string or null). '
      'Never add commentary.',
      raw,
    );
    if (reply == null) return MarkdownService.parseQuickCapture(raw);
    try {
      final data = json.decode(_jsonOnly(reply)) as Map<String, dynamic>;
      final title = (data['title'] as String?)?.trim() ?? '';
      if (title.isEmpty) return MarkdownService.parseQuickCapture(raw);
      final tags = (data['tags'] as List<dynamic>?)
              ?.map((e) => e.toString().toLowerCase())
              .toList() ??
          <String>[];
      final priority = (data['priority'] as num?)?.toInt() ?? 0;
      final due = data['due'] != null
          ? DateTime.tryParse(data['due'].toString())?.toIso8601String()
          : null;
      return {'title': title, 'tags': tags, 'priority': priority, 'due': due};
    } catch (_) {
      return MarkdownService.parseQuickCapture(raw);
    }
  }

  Future<String?> summarize(String text) => _chat(
        'Summarise this note in two short, plain sentences. Be kind and clear.',
        text,
      );

  Future<List<String>> suggestTags(String text) async {
    final reply = await _chat(
      'Reply with ONLY a JSON array of 1-3 short lowercase tag words for this note.',
      text,
    );
    if (reply != null) {
      try {
        final decoded = json.decode(_jsonOnly(reply));
        if (decoded is List) {
          return decoded.map((e) => e.toString().toLowerCase()).toList();
        }
      } catch (_) {}
    }
    return MarkdownService.parseQuickCapture(text)['tags'] as List<String>;
  }

  /// The gentle "what did I mean?" helper: expands a short note into a
  /// clearer note without inventing facts.
  Future<String?> expandNote(String text) => _chat(
        'The person left a very short note. Rewrite it as a clear, complete '
        'note using only what is actually there. Ask a gentle question at the '
        'end if something is genuinely unclear. Keep it short.',
        text,
      );

  Future<List<String>> breakDown(String title) async {
    final reply = await _chat(
      'Break this task into 3-6 small concrete steps. Reply with ONLY a JSON array of short strings.',
      title,
    );
    if (reply != null) {
      try {
        final decoded = json.decode(_jsonOnly(reply));
        if (decoded is List && decoded.isNotEmpty) {
          return decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }
    return <String>[];
  }

  Future<String?> ask(String question, List<TaskItem> tasks) {
    final context = tasks
        .take(60)
        .map(
          (t) => '- ${t.taskName}${t.dueDate != null ? ' (due ${t.dueLabel})' : ''}'
              '${t.isCompleted ? ' [done]' : ''}'
              '${t.tags.isNotEmpty ? ' #${t.tags.join(' #')}' : ''}',
        )
        .join('\n');
    return _chat(
      'You are a calm assistant helping someone with dyslexia and ADHD. '
      'Answer briefly, plainly, and kindly. Use short sentences. Here are '
      'their tasks:\n$context',
      question,
    );
  }
}
