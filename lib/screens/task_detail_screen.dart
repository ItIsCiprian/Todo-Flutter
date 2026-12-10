import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../models/accessibility_settings.dart';
import '../models/subtask.dart';
import '../models/task.dart';
import '../services/ai_service.dart';
import '../services/markdown_service.dart';
import '../widgets/readable_text.dart';

/// A calm detail screen for one task or note. Everything optional is hidden
/// behind a small "More" switch until the person asks for it.
class TaskDetailScreen extends StatefulWidget {
  final A11ySettings settings;
  final AiService ai;
  final TaskItem? task;
  final List<TaskItem> allTasks;
  final ValueChanged<TaskItem> onSave;
  final ValueChanged<TaskItem>? onDelete;

  const TaskDetailScreen({
    super.key,
    required this.settings,
    required this.ai,
    required this.onSave,
    this.task,
    this.allTasks = const [],
    this.onDelete,
  });

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  late final TextEditingController _subtask;
  late String _id;
  late DateTime _createdAt;
  late bool _isNote;
  late bool _completed;
  late int _priority;
  late List<String> _tags;
  late List<Subtask> _subtasks;
  DateTime? _due;
  String? _recurrence;
  bool _preview = false;
  bool _more = false;
  bool _busy = false;
  String _hint = '';

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _id = task?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
    _createdAt = task?.createdAt ?? DateTime.now();
    _isNote = task?.isNote ?? false;
    _completed = task?.isCompleted ?? false;
    _priority = task?.priority ?? 0;
    _tags = List<String>.from(task?.tags ?? <String>[]);
    _subtasks = List<Subtask>.from(task?.subtasks ?? <Subtask>[]);
    _due = task?.dueDate;
    _recurrence = task?.recurrence;
    _title = TextEditingController(text: task?.taskName ?? '');
    _body = TextEditingController(text: task?.body ?? '');
    _subtask = TextEditingController();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _subtask.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) setState(() => _due = picked);
  }

  void _addSubtask() {
    final text = _subtask.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _subtasks.add(Subtask(title: text));
      _subtask.clear();
    });
  }

  Future<void> _aiAction(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _hint = 'Thinking…';
    });
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _tidy() async {
    final text = _body.text.trim();
    if (text.isEmpty) return;
    await _aiAction(() async {
      final result = await widget.ai.summarize(text);
      if (result != null && result.isNotEmpty) {
        setState(() {
          _body.text = result;
          _hint = 'Shortened with AI. You can still edit it.';
        });
      } else {
        setState(() => _hint = 'AI is unavailable — nothing changed.');
      }
    });
  }

  Future<void> _expand() async {
    final text = _body.text.trim().isEmpty ? _title.text.trim() : _body.text.trim();
    if (text.isEmpty) return;
    await _aiAction(() async {
      final result = await widget.ai.expandNote(text);
      if (result != null && result.isNotEmpty) {
        setState(() {
          _body.text = result;
          _hint = 'Expanded. Check it still matches what you meant.';
        });
      } else {
        setState(() => _hint = 'AI is unavailable — nothing changed.');
      }
    });
  }

  Future<void> _breakDown() async {
    final text = _title.text.trim();
    if (text.isEmpty) return;
    await _aiAction(() async {
      final steps = await widget.ai.breakDown(text);
      if (steps.isNotEmpty) {
        setState(() {
          _subtasks.addAll(steps.map((s) => Subtask(title: s)));
          _hint = 'Split into ${steps.length} small steps.';
        });
      } else {
        setState(() => _hint = 'AI is unavailable — nothing changed.');
      }
    });
  }

  Future<void> _suggestTags() async {
    final text = '${_title.text} ${_body.text}'.trim();
    if (text.isEmpty) return;
    await _aiAction(() async {
      final tags = await widget.ai.suggestTags(text);
      if (tags.isNotEmpty) {
        setState(() {
          for (final tag in tags) {
            if (!_tags.contains(tag)) _tags.add(tag);
          }
          _hint = 'Suggested tags added.';
        });
      } else {
        setState(() => _hint = 'AI is unavailable — nothing changed.');
      }
    });
  }

  Future<void> _ask() async {
    final controller = TextEditingController();
    final answer = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ask about your tasks'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'What should I do next?'),
          maxLines: 3,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Ask'),
          ),
        ],
      ),
    );
    if (answer == null || answer.isEmpty) return;
    await _aiAction(() async {
      final result = await widget.ai.ask(answer, widget.allTasks);
      if (result != null) {
        setState(() => _hint = result);
      } else {
        setState(() => _hint = 'AI is unavailable.');
      }
    });
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    final saved = TaskItem(
      id: _id,
      taskName: title,
      isCompleted: _completed,
      priority: _priority,
      tags: _tags,
      createdAt: _createdAt,
      notes: _body.text,
      body: _body.text,
      dueDate: _due,
      recurrence: _recurrence,
      subtasks: _subtasks,
      completedAt: _completed ? (_completed ? DateTime.now() : null) : null,
      isNote: _isNote,
    );
    widget.onSave(saved);
    Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final c = s.palette.colors;
    final bg = Color(c.background);
    final surface = Color(c.surface);
    final onBg = Color(c.onBackground);
    final muted = Color(c.muted);
    final accent = Color(c.accent);
    final border = Color(c.border);
    final backlinks = MarkdownService.backlinksTo(_title.text, widget.allTasks);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: surface,
        foregroundColor: onBg,
        title: ReadableText(
          text: widget.task == null ? 'New note' : (_isNote ? 'Note' : 'Task'),
          settings: s,
          color: onBg,
          maxLines: 1,
        ),
        actions: [
          if (widget.onDelete != null && widget.task != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              color: Colors.red,
              tooltip: 'Delete',
              onPressed: () {
                widget.onDelete!(widget.task!);
                Navigator.of(context).pop();
              },
            ),
          IconButton(
            icon: const Icon(Icons.question_answer_outlined),
            color: accent,
            tooltip: 'Ask AI about your tasks',
            onPressed: widget.settings.aiEnabled ? _ask : null,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            autofocus: widget.task == null,
            style: ReadableText.baseStyle(s).copyWith(
              color: onBg,
              fontWeight: FontWeight.bold,
            ),
            decoration: InputDecoration(
              hintText: _isNote ? 'Note title' : 'What needs doing?',
              hintStyle: ReadableText.baseStyle(s).copyWith(color: muted),
              filled: true,
              fillColor: surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: border),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ChoiceChip(
                label: const Text('Task'),
                selected: !_isNote,
                onSelected: (_) => setState(() => _isNote = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Note'),
                selected: _isNote,
                onSelected: (_) => setState(() => _isNote = true),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => setState(() => _more = !_more),
                icon: Icon(_more ? Icons.expand_less : Icons.tune),
                label: Text(_more ? 'Less' : 'More'),
              ),
            ],
          ),

          if (_more) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.event, size: 18),
                  label: ReadableText(
                    text: _due == null ? 'Due date' : _dueLabel(),
                    settings: s,
                    color: onBg,
                    maxLines: 1,
                  ),
                  onPressed: _pickDue,
                ),
                if (_due != null)
                  ActionChip(
                    label: const Text('Clear date'),
                    onPressed: () => setState(() => _due = null),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Repeat',
              style: ReadableText.baseStyle(s).copyWith(color: muted, fontSize: 13),
            ),
            Wrap(
              spacing: 6,
              children: [null, 'daily', 'weekly', 'monthly', 'yearly']
                  .map(
                    (value) => ChoiceChip(
                      label: Text(value ?? 'Once'),
                      selected: _recurrence == value,
                      onSelected: (_) => setState(() => _recurrence = value),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            Text(
              'Priority',
              style: ReadableText.baseStyle(s).copyWith(color: muted, fontSize: 13),
            ),
            Wrap(
              spacing: 6,
              children: [0, 1, 2, 3]
                  .map(
                    (value) => ChoiceChip(
                      label: Text(['None', 'Low', 'Medium', 'High'][value]),
                      selected: _priority == value,
                      onSelected: (_) => setState(() => _priority = value),
                    ),
                  )
                  .toList(),
            ),
          ],

          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ReadableText(
                  text: 'Tags',
                  settings: s,
                  color: muted,
                  maxLines: 1,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              if (s.aiEnabled)
                TextButton.icon(
                  onPressed: _busy ? null : _suggestTags,
                  icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                  label: const Text('Suggest'),
                ),
            ],
          ),
          Wrap(
            spacing: 6,
            children: [
              ..._tags.map(
                (tag) => InputChip(
                  label: Text('#$tag'),
                  onDeleted: () => setState(() => _tags.remove(tag)),
                ),
              ),
              ActionChip(
                avatar: const Icon(Icons.add, size: 16),
                label: const Text('Add tag'),
                onPressed: () => _addTagDialog(s, onBg, surface),
              ),
            ],
          ),

          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ReadableText(
                  text: 'Steps',
                  settings: s,
                  color: muted,
                  maxLines: 1,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              if (s.aiEnabled)
                TextButton.icon(
                  onPressed: _busy ? null : _breakDown,
                  icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                  label: const Text('Split with AI'),
                ),
            ],
          ),
          ..._subtasks.map(
            (item) => CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: item.done,
              onChanged: (v) => setState(() => item.done = v ?? false),
              title: ReadableText(
                text: item.title,
                settings: s,
                color: item.done ? muted : onBg,
                maxLines: 2,
                decoration: item.done ? TextDecoration.lineThrough : null,
              ),
              secondary: IconButton(
                icon: const Icon(Icons.close, size: 16),
                onPressed: () => setState(() => _subtasks.remove(item)),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _subtask,
                  style: ReadableText.baseStyle(s).copyWith(color: onBg),
                  decoration: InputDecoration(
                    hintText: 'Add a small step',
                    hintStyle: ReadableText.baseStyle(s).copyWith(color: muted),
                    filled: true,
                    fillColor: surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (_) => _addSubtask(),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                color: accent,
                onPressed: _addSubtask,
              ),
            ],
          ),

          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ReadableText(
                  text: 'Notes (Markdown works here)',
                  settings: s,
                  color: muted,
                  maxLines: 1,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              IconButton(
                icon: Icon(_preview ? Icons.edit : Icons.visibility_outlined),
                color: accent,
                tooltip: _preview ? 'Edit' : 'Preview',
                onPressed: () => setState(() => _preview = !_preview),
              ),
            ],
          ),
          if (_preview)
            _MarkdownPreview(
              text: _body.text,
              settings: s,
              color: onBg,
              muted: muted,
              onLinkTap: (link) {
                final match = widget.allTasks.where(
                  (t) => t.taskName.toLowerCase() == link.toLowerCase(),
                );
                if (match.isNotEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Linked: ${match.first.taskName}')),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('No note called "$link" yet')),
                  );
                }
              },
            )
          else
            TextField(
              controller: _body,
              maxLines: 10,
              style: ReadableText.baseStyle(s).copyWith(color: onBg),
              decoration: InputDecoration(
                hintText: 'Write freely. Link notes with [[Note name]].',
                hintStyle: ReadableText.baseStyle(s).copyWith(color: muted),
                filled: true,
                fillColor: surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          if (s.aiEnabled && _body.text.trim().isNotEmpty)
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: _busy ? null : _tidy,
                  icon: const Icon(Icons.compress, size: 16),
                  label: const Text('Shorten'),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _expand,
                  icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                  label: const Text('What did I mean?'),
                ),
              ],
            ),

          if (_hint.isNotEmpty) ...[
            const SizedBox(height: 8),
            ReadableText(
              text: _hint,
              settings: s,
              color: accent,
              maxLines: 8,
              style: const TextStyle(fontSize: 13),
            ),
          ],

          if (backlinks.isNotEmpty) ...[
            const SizedBox(height: 16),
            ReadableText(
              text: 'Linked from',
              settings: s,
              color: muted,
              maxLines: 1,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            ...backlinks.map(
              (note) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.link, size: 16),
                title: ReadableText(
                  text: note.taskName,
                  settings: s,
                  color: onBg,
                  maxLines: 1,
                ),
              ),
            ),
          ],

          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _save,
            icon: const Icon(Icons.check),
            label: ReadableText(
              text: 'Save',
              settings: s,
              color: surface,
              maxLines: 1,
            ),
          ),
        ],
      ),
      floatingActionButton: _busy
          ? const FloatingActionButton(
              onPressed: null,
              child: CircularProgressIndicator(),
            )
          : null,
    );
  }

  String _dueLabel() {
    final d = _due!;
    return '${d.day}/${d.month}/${d.year}';
  }

  Future<void> _addTagDialog(
    A11ySettings s,
    Color onBg,
    Color surface,
  ) async {
    final controller = TextEditingController();
    final tag = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add a tag'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. home'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim().toLowerCase()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (tag != null && tag.isNotEmpty) {
      setState(() {
        if (!_tags.contains(tag)) _tags.add(tag);
      });
    }
  }
}

/// Tiny markdown preview: headings, bullets, checkboxes, bold and [[links]].
class _MarkdownPreview extends StatelessWidget {
  final String text;
  final A11ySettings settings;
  final Color color;
  final Color muted;
  final ValueChanged<String> onLinkTap;

  const _MarkdownPreview({
    required this.text,
    required this.settings,
    required this.color,
    required this.muted,
    required this.onLinkTap,
  });

  @override
  Widget build(BuildContext context) {
    final base = ReadableText.baseStyle(settings).copyWith(color: color);
    final spans = <TextSpan>[];
    for (final line in text.split(RegExp(r'\r?\n'))) {
      if (line.trim().isEmpty) {
        spans.add(const TextSpan(text: '\n\n'));
        continue;
      }
      var content = line;
      var style = base;
      var prefix = '';
      if (line.startsWith('### ')) {
        content = line.substring(4);
        style = base.copyWith(fontWeight: FontWeight.bold, fontSize: base.fontSize! - 1);
      } else if (line.startsWith('## ')) {
        content = line.substring(3);
        style = base.copyWith(fontWeight: FontWeight.bold, fontSize: base.fontSize! + 1);
      } else if (line.startsWith('# ')) {
        content = line.substring(2);
        style = base.copyWith(fontWeight: FontWeight.bold, fontSize: base.fontSize! + 3);
      } else if (line.startsWith('- [ ] ')) {
        content = line.substring(6);
        prefix = '☐ ';
      } else if (line.startsWith('- [x] ')) {
        content = line.substring(6);
        prefix = '☑ ';
      } else if (line.startsWith('- ')) {
        content = line.substring(2);
        prefix = '• ';
      }
      spans.add(TextSpan(text: prefix, style: style));
      final wiki = RegExp(r'\[\[([^\]]+)\]\]');
      var cursor = 0;
      for (final match in wiki.allMatches(content)) {
        if (match.start > cursor) {
          spans.add(TextSpan(text: content.substring(cursor, match.start), style: style));
        }
        final label = match.group(1)!;
        spans.add(
          TextSpan(
            text: label,
            style: style.copyWith(
              color: Colors.blue,
              decoration: TextDecoration.underline,
            ),
            recognizer: TapGestureRecognizer()..onTap = () => onLinkTap(label),
          ),
        );
        cursor = match.end;
      }
      if (cursor < content.length) {
        spans.add(TextSpan(text: content.substring(cursor), style: style));
      }
      spans.add(const TextSpan(text: '\n'));
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Color(settings.palette.colors.surface),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text.rich(TextSpan(children: spans)),
    );
  }
}
