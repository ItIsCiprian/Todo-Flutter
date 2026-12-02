import '../models/task.dart';

/// Small, dependency-free language helpers. They are deliberately simple and
/// predictable: they explain what they did instead of pretending to be AI.
class TextUtils {
  static const _fillers = <String>[
    'um', 'uh', 'erm', 'like', 'you know', 'i mean', 'sort of', 'kind of',
    'basically', 'actually', 'literally', 'just', 'well', 'so', 'okay', 'ok',
  ];

  /// Removes filler words, repeated words and repeated phrases from a
  /// voice-note transcript while keeping the meaning intact.
  static String cleanTranscript(String text) {
    var cleaned = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return cleaned;

    // Repeated word triples / doubles ("I need to I need to...").
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'\b((?:\w+\s+){1,3}?\w+)\s+\1\b', caseSensitive: false),
      (m) => m.group(1) ?? '',
    );

    // Standalone filler words and phrases.
    for (final filler in _fillers) {
      final pattern = filler.contains(' ')
          ? RegExp(r'\b' + RegExp.escape(filler) + r'\b\s*', caseSensitive: false)
          : RegExp(r'\b' + RegExp.escape(filler) + r'\b\s*', caseSensitive: false);
      cleaned = cleaned.replaceAll(pattern, '');
    }

    cleaned = cleaned
        .replaceAll(RegExp(r'\s+([,.!?])'), r'$1')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return text.trim();

    // Capitalise the first letter and make sure there is a final stop.
    cleaned = cleaned[0].toUpperCase() + cleaned.substring(1);
    if (!'.!?'.contains(cleaned[cleaned.length - 1])) cleaned += '.';
    return cleaned;
  }

  static const _tagRules = <String, List<String>>{
    'work': ['meeting', 'deadline', 'client', 'report', 'project', 'email', 'boss', 'job'],
    'home': ['home', 'house', 'flat', 'rent', 'groceries', 'clean', 'fix', 'repair'],
    'health': ['doctor', 'dentist', 'gym', 'exercise', 'medicine', 'pill', 'sleep', 'walk'],
    'family': ['mum', 'dad', 'mom', 'parent', 'kid', 'child', 'sister', 'brother', 'friend'],
    'money': ['bill', 'invoice', 'pay', 'bank', 'budget', 'tax', 'shop'],
    'ideas': ['idea', 'maybe', 'idea:', 'remember', 'inspiration', 'write', 'read'],
    'urgent': ['asap', 'urgent', 'today', 'now', 'important', 'deadline'],
  };

  /// Suggests up to three colour-coded tags from the words used in a note.
  static List<String> suggestTags(String text) {
    final lower = text.toLowerCase();
    final found = <String>[];
    for (final entry in _tagRules.entries) {
      if (entry.value.any((word) => lower.contains(word))) {
        found.add(entry.key);
        if (found.length == 3) break;
      }
    }
    if (found.isEmpty) found.add('ideas');
    return found;
  }

  /// Forgiving search: ignores case, accents and punctuation, and matches
  /// words that merely start with the query (messy notes still find things).
  static bool matches(TaskItem task, String query) {
    if (query.trim().isEmpty) return true;
    final q = _normalise(query);
    final haystack = _normalise(
      '${task.taskName} ${task.notes} ${task.tags.join(' ')}',
    );
    if (haystack.contains(q)) return true;
    final words = haystack.split(RegExp(r'\s+'));
    return words.any((w) => w.startsWith(q));
  }

  static String _normalise(String text) {
    const from = 'áàâäãåçéèêëíìîïñóòôöõúùûüýÿ';
    const to = 'aaaaaaccccciiiiinnooooouuuuyyy';
    var result = text.toLowerCase();
    for (var i = 0; i < from.length; i++) {
      result = result.replaceAll(from[i], to[i]);
    }
    return result.replaceAll(RegExp(r'[^\w\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// A short, honest extractive summary (first meaningful sentence), used as
  /// a lightweight stand-in for an AI summary when offline.
  static String shortSummary(String text) {
    if (text.trim().isEmpty) return '';
    final sentences = text
        .replaceAll(RegExp(r'\s+'), ' ')
        .split(RegExp(r'(?<=[.!?])\s+'))
        .where((s) => s.trim().isNotEmpty)
        .toList();
    if (sentences.isEmpty) return text.trim();
    var first = sentences.first.trim();
    if (first.length > 160) first = '${first.substring(0, 157)}…';
    return first;
  }

  /// Turns a raw brain dump into separate short lines, ready to become tasks.
  static List<String> splitBrainDump(String text) => text
      .split(RegExp(r'[\n;•]+'))
      .map((line) => cleanTranscript(line))
      .where((line) => line.isNotEmpty)
      .toList();
}
