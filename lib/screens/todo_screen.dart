import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/accessibility_settings.dart';
import '../models/task.dart';
import '../services/ai_service.dart';
import '../services/export_service.dart';
import '../services/markdown_service.dart';
import '../services/speech_service.dart';
import '../services/storage.dart';
import '../services/text_utils.dart';
import '../widgets/readable_text.dart';
import 'focus_screen.dart';
import 'reading_screen.dart';
import 'scan_screen.dart';
import 'settings_screen.dart';
import 'task_detail_screen.dart';

enum _View { list, timeline, topics, dump, notes, connections, daily }

enum _Filter { all, open, done }

enum _MoreAction { scan, focus, askAi, export }

class TodoScreen extends StatefulWidget {
  const TodoScreen({super.key});

  @override
  State<TodoScreen> createState() => _TodoScreenState();
}

class _TodoScreenState extends State<TodoScreen> {
  final _storage = StorageService();
  final _textController = TextEditingController();
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();

  final List<TaskItem> _tasks = [];
  List<String> _brainDump = [];
  A11ySettings _settings = A11ySettings();
  final SpeechService _speech = SpeechService();
  AiService _ai = AiService();
  bool _aiAvailable = false;

  bool _loaded = false;
  _View _view = _View.list;
  _Filter _filter = _Filter.all;
  String? _tagFilter;
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    _load();
    _speech.init();
  }

  Future<void> _load() async {
    List<TaskItem> tasks = [];
    List<String> dump = [];
    try {
      tasks = await _storage.loadTasks();
      _settings = await _storage.loadSettings();
      dump = await _storage.loadBrainDump();
      _ai = AiService(endpoint: _settings.aiEndpoint, model: _settings.aiModel);
      if (_settings.aiEnabled) _aiAvailable = await _ai.isAvailable();
    } catch (_) {
      // Storage may be unavailable; the app still works in memory.
    }
    if (!mounted) return;
    setState(() {
      _tasks.addAll(tasks);
      _brainDump = dump;
      _loaded = true;
    });
    _sort();
  }

  void _sort() {
    _tasks.sort((a, b) {
      if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
      if (a.priority != b.priority) return b.priority.compareTo(a.priority);
      return a.taskName.toLowerCase().compareTo(b.taskName.toLowerCase());
    });
  }

  void _saveTasks() => _storage.saveTasks(_tasks);

  void _updateSettings(A11ySettings next) {
    setState(() => _settings = next);
    _storage.saveSettings(next);
    _ai = AiService(endpoint: next.aiEndpoint, model: next.aiModel);
    if (next.aiEnabled) {
      _ai.isAvailable().then((ok) {
        if (mounted) setState(() => _aiAvailable = ok);
      });
    } else {
      _aiAvailable = false;
    }
  }

  void _addTask(String raw) {
    var title = raw.trim();
    if (title.isEmpty) return;

    if (_settings.cleanFillerWords && _speech.transcript.value.isNotEmpty) {
      title = TextUtils.cleanTranscript(title);
    }

    // Todoist-like natural language: "Call mum tomorrow #family urgent".
    final parsed = MarkdownService.parseQuickCapture(title);
    final cleanTitle = (parsed['title'] as String).trim();
    if (cleanTitle.isEmpty) return;
    final explicitTags = List<String>.from(parsed['tags'] as List<String>);
    final tags = explicitTags.isNotEmpty
        ? explicitTags
        : (_settings.suggestTags
              ? TextUtils.suggestTags(cleanTitle)
              : <String>[]);
    final due = parsed['due'] != null
        ? DateTime.tryParse(parsed['due'] as String)
        : null;
    final priority = parsed['priority'] as int;

    if (_view == _View.dump) {
      setState(() {
        _brainDump.add(cleanTitle);
      });
      _storage.saveBrainDump(_brainDump);
    } else {
      setState(() {
        _tasks.insert(
          0,
          TaskItem(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            taskName: cleanTitle,
            tags: tags,
            dueDate: due,
            priority: priority,
            isNote: _view == _View.notes || _view == _View.daily,
          ),
        );
        _sort();
      });
      _saveTasks();
    }
    _textController.clear();
    _speech.transcript.value = '';
    _scrollToTop();
  }

  void _addFromVoice() {
    final text = _speech.transcript.value.trim();
    if (text.isEmpty) return;
    _addTask(text);
  }

  Future<void> _toggleMic() async {
    if (_speech.listening.value) {
      await _speech.stopListening();
    } else {
      await _speech.startListening(rate: _settings.speechRate);
    }
    setState(() {});
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _onFab() {
    if (_textController.text.trim().isNotEmpty) {
      _addTask(_textController.text);
      if (_settings.focusMode) _focusNode.unfocus();
    } else {
      _focusNode.requestFocus();
    }
  }

  void _toggleTask(int index) {
    final task = _tasks[index];
    final nowCompleting = !task.isCompleted;
    final next = nowCompleting ? task.nextOccurrence() : null;
    setState(() {
      task.isCompleted = nowCompleting;
      task.completedAt = nowCompleting ? DateTime.now() : null;
      if (next != null) _tasks.insert(0, next);
      _sort();
    });
    _saveTasks();
    if (next != null) {
      _showMessage('Done — next ${task.recurrence} one added');
    }
  }

  void _deleteTask(int index) {
    final removed = _tasks.removeAt(index);
    setState(() {});
    _saveTasks();
    _showUndo(removed);
  }

  void _showUndo(TaskItem removed) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: ReadableText(
          text: 'Deleted: ${removed.taskName}',
          settings: _settings,
          color: Colors.white,
          maxLines: 1,
        ),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            setState(() {
              _tasks.add(removed);
              _sort();
            });
            _saveTasks();
            _scrollToTop();
          },
        ),
      ),
    );
  }

  void _setPriority(int index, int priority) {
    setState(() {
      _tasks[index].priority = priority;
      _sort();
    });
    _saveTasks();
  }

  void _showPriorityPicker(int index) {
    final task = _tasks[index];
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Set priority',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            _priorityOption(ctx, index, 0, 'None', task.priority == 0),
            _priorityOption(ctx, index, 1, 'Low', task.priority == 1),
            _priorityOption(ctx, index, 2, 'Medium', task.priority == 2),
            _priorityOption(ctx, index, 3, 'High', task.priority == 3),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _priorityOption(
    BuildContext ctx,
    int index,
    int value,
    String label,
    bool selected,
  ) {
    return ListTile(
      leading: Icon(value == 0 ? Icons.block : Icons.flag),
      title: ReadableText(
        text: label,
        settings: _settings,
        color: const Color(0xFF2E2A24),
        maxLines: 1,
      ),
      trailing: selected ? const Icon(Icons.check) : null,
      onTap: () {
        Navigator.of(ctx).pop();
        _setPriority(index, value);
      },
    );
  }

  Future<void> _openReader(TaskItem task) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ReadingScreen(
          title: task.taskName,
          body: task.body.trim().isEmpty ? task.notes : task.body,
          settings: _settings,
          speech: _speech,
        ),
      ),
    );
  }

  Future<void> _scanPage() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ScanScreen(
          settings: _settings,
          onRead: (text) => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => ReadingScreen(
                title: 'Scanned page',
                body: text,
                settings: _settings,
                speech: _speech,
              ),
            ),
          ),
          onSave: (text) {
            final note = TaskItem(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
              taskName: 'Scanned page',
              body: text,
              isNote: true,
            );
            setState(() => _tasks.insert(0, note));
            _saveTasks();
            Navigator.of(context).pop();
            _showMessage('Scanned text saved to Notes');
          },
        ),
      ),
    );
  }

  Future<String?> _openFocus({
    String initial = '',
    TaskItem? task,
    bool addAsTask = true,
  }) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => FocusScreen(
          settings: _settings,
          speech: _speech,
          initialText: initial,
          onSave: (_) {},
        ),
      ),
    );
    if (result == null || result.trim().isEmpty) return null;
    if (task != null) {
      setState(() => task.notes = result.trim());
      _saveTasks();
      return result;
    }
    if (addAsTask) _addTask(result);
    return result;
  }

  Future<void> _openDetail(TaskItem? task) async {
    final saved = await Navigator.of(context).push<TaskItem>(
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(
          settings: _settings,
          ai: _ai,
          task: task,
          allTasks: _tasks,
          onSave: (item) {
            final index = _tasks.indexWhere((t) => t.id == item.id);
            if (index >= 0) {
              setState(() => _tasks[index] = item);
            } else {
              setState(() => _tasks.insert(0, item));
            }
            _sort();
            _saveTasks();
          },
          onDelete: task == null
              ? null
              : (item) {
                  setState(() => _tasks.removeWhere((t) => t.id == item.id));
                  _saveTasks();
                },
        ),
      ),
    );
    if (saved != null && mounted) setState(() {});
  }

  /// AI quick capture: a sentence in, a structured task out.
  Future<void> _aiCapture() async {
    final controller = TextEditingController();
    Map<String, dynamic>? parsed;
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('AI capture'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'e.g. Call mum tomorrow #family urgent',
                ),
              ),
              const SizedBox(height: 8),
              if (parsed != null)
                Text(
                  '${parsed!['title']}\n'
                  '${parsed!['due'] != null ? 'Due: ${parsed!['due'].toString().substring(0, 10)}' : 'No date'}  '
                  '· priority ${parsed!['priority']}  · ${parsed!['tags']}',
                  style: const TextStyle(fontSize: 12),
                ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(),
                ),
              if (!_aiAvailable)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Ollama is off — using simple text parsing instead.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      setDialog(() => busy = true);
                      parsed = _aiAvailable
                          ? await _ai.parseCapture(controller.text.trim())
                          : MarkdownService.parseQuickCapture(
                              controller.text.trim(),
                            );
                      if (ctx.mounted) setDialog(() => busy = false);
                    },
              child: const Text('Parse'),
            ),
            FilledButton(
              onPressed: parsed == null
                  ? null
                  : () {
                      final title = parsed!['title'].toString();
                      final tags = List<String>.from(parsed!['tags'] as List);
                      final due = parsed!['due'] != null
                          ? DateTime.tryParse(parsed!['due'].toString())
                          : null;
                      Navigator.pop(ctx);
                      setState(() {
                        _tasks.insert(
                          0,
                          TaskItem(
                            id: DateTime.now().microsecondsSinceEpoch
                                .toString(),
                            taskName: title,
                            tags: tags,
                            priority: parsed!['priority'] as int,
                            dueDate: due,
                          ),
                        );
                        _sort();
                      });
                      _saveTasks();
                      _showMessage('Task added');
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _askAi() async {
    final controller = TextEditingController();
    final question = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ask about your tasks'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'What should I do next?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Ask'),
          ),
        ],
      ),
    );
    if (question == null || question.isEmpty) return;
    _showMessage(_aiAvailable ? 'Thinking…' : 'Ollama is off');
    final answer = _aiAvailable ? await _ai.ask(question, _tasks) : null;
    if (answer != null && mounted) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Answer'),
          content: SingleChildScrollView(
            child: ReadableText(
              text: answer,
              settings: _settings,
              color: Color(_settings.palette.colors.onSurface),
              maxLines: 40,
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    }
  }

  void _structureDump() {
    if (_brainDump.isEmpty) return;
    final all = _brainDump.join('\n');
    final lines = TextUtils.splitBrainDump(all);
    if (lines.isEmpty) return;
    setState(() {
      for (final line in lines.reversed) {
        _tasks.insert(
          0,
          TaskItem(
            id:
                DateTime.now().microsecondsSinceEpoch.toString() +
                line.length.toString(),
            taskName: line,
            tags: _settings.suggestTags
                ? TextUtils.suggestTags(line)
                : <String>[],
          ),
        );
      }
      _brainDump.clear();
      _sort();
    });
    _saveTasks();
    _storage.saveBrainDump(_brainDump);
    _showMessage('Turned ${lines.length} notes into tasks');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  List<TaskItem> get _visibleTasks {
    var list = _tasks.where((t) {
      if (t.isBrainDump) return false;
      if (_view == _View.notes) return t.isNote;
      if (_view == _View.daily) return true;
      return !t.isNote;
    }).toList();
    if (_filter == _Filter.open) {
      list = list.where((t) => !t.isCompleted).toList();
    }
    if (_filter == _Filter.done) {
      list = list.where((t) => t.isCompleted).toList();
    }
    if (_tagFilter != null) {
      list = list.where((t) => t.tags.contains(_tagFilter)).toList();
    }
    if (_searchController.text.isNotEmpty) {
      list = list
          .where((t) => TextUtils.matches(t, _searchController.text))
          .toList();
    }
    return list;
  }

  Set<String> get _allTags {
    final tags = <String>{};
    for (final task in _tasks) {
      tags.addAll(task.tags);
    }
    return tags;
  }

  String get _summaryText {
    if (_tasks.isEmpty) return 'No tasks yet — say what needs doing.';
    final actionable = _tasks.where((t) => !t.isNote && !t.isBrainDump);
    final done = actionable.where((t) => t.isCompleted).length;
    final open = _tasks
        .where((t) => !t.isCompleted && !t.isNote && !t.isBrainDump)
        .length;
    return '$open ${open == 1 ? 'task' : 'tasks'} to go · $done done';
  }

  TaskItem? get _nextTask => _tasks
      .where((task) => !task.isCompleted && !task.isNote && !task.isBrainDump)
      .fold<TaskItem?>(null, (current, task) {
        if (current == null) return task;
        if (task.dueDate != null && current.dueDate == null) return task;
        if (task.dueDate != null &&
            current.dueDate != null &&
            task.dueDate!.isBefore(current.dueDate!)) {
          return task;
        }
        if (task.priority > current.priority &&
            task.dueDate == current.dueDate) {
          return task;
        }
        return current;
      });

  void _showExportSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: const Text('Copy as Markdown'),
              onTap: () {
                Clipboard.setData(
                  ClipboardData(text: ExportService.toMarkdown(_tasks)),
                );
                Navigator.pop(ctx);
                _showMessage('Markdown copied');
              },
            ),
            ListTile(
              leading: const Icon(Icons.book_outlined),
              title: const Text('Copy notes for Obsidian'),
              subtitle: const Text('Markdown with [[links]] kept intact'),
              onTap: () {
                Clipboard.setData(
                  ClipboardData(text: ExportService.toVaultMarkdown(_tasks)),
                );
                Navigator.pop(ctx);
                _showMessage('Notes copied as Markdown');
              },
            ),
            ListTile(
              leading: const Icon(Icons.ios_share),
              title: const Text('Share as text'),
              onTap: () async {
                Navigator.pop(ctx);
                await ExportService.shareText(ExportService.toMarkdown(_tasks));
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Export PDF'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  final file = await ExportService.toPdf(_tasks);
                  await ExportService.shareFile(file);
                } catch (e) {
                  _showMessage('Could not export PDF: $e');
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    _searchController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    _speech.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final s = _settings;
    final c = s.palette.colors;
    final bg = Color(c.background);
    final surface = Color(c.surface);
    final onBg = Color(c.onBackground);
    final onSurface = Color(c.onSurface);
    final muted = Color(c.muted);
    final accent = Color(c.accent);
    final border = Color(c.border);

    final themed = Theme.of(context).copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: s.palette.dark ? Brightness.dark : Brightness.light,
        surface: surface,
        primary: accent,
        onSurface: onSurface,
      ),
      textTheme: Theme.of(context).textTheme.apply(
        fontFamily: s.fontFamily == 'OpenDyslexic' ? 'OpenDyslexic' : null,
        bodyColor: onSurface,
        displayColor: onSurface,
      ),
    );

    return Theme(
      data: themed,
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: surface,
          foregroundColor: onBg,
          title: ReadableText(
            text: 'Kind Tasks',
            settings: s,
            color: onBg,
            maxLines: 1,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.search),
              tooltip: 'Search tasks and notes',
              color: accent,
              onPressed: () => setState(() => _searchOpen = !_searchOpen),
            ),
            PopupMenuButton<_View>(
              icon: const Icon(Icons.view_agenda_outlined),
              color: surface,
              tooltip: 'Change view',
              onSelected: (v) => setState(() => _view = v),
              itemBuilder: (_) => const [
                PopupMenuItem(value: _View.list, child: Text('Tasks (list)')),
                PopupMenuItem(
                  value: _View.timeline,
                  child: Text('Timeline (by day)'),
                ),
                PopupMenuItem(
                  value: _View.topics,
                  child: Text('Topics (by tag)'),
                ),
                PopupMenuItem(value: _View.daily, child: Text('Daily notes')),
                PopupMenuItem(
                  value: _View.notes,
                  child: Text('Notes & Markdown'),
                ),
                PopupMenuItem(
                  value: _View.connections,
                  child: Text('Connections'),
                ),
                PopupMenuItem(value: _View.dump, child: Text('Brain dump')),
              ],
            ),
            PopupMenuButton<_MoreAction>(
              icon: const Icon(Icons.more_horiz),
              tooltip: 'More actions',
              color: surface,
              onSelected: (action) {
                switch (action) {
                  case _MoreAction.scan:
                    _scanPage();
                    break;
                  case _MoreAction.focus:
                    _openFocus();
                    break;
                  case _MoreAction.askAi:
                    _askAi();
                    break;
                  case _MoreAction.export:
                    _showExportSheet();
                    break;
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: _MoreAction.scan,
                  child: Row(
                    children: [
                      Icon(Icons.document_scanner_outlined),
                      SizedBox(width: 12),
                      Text('Scan a page'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: _MoreAction.focus,
                  child: Row(
                    children: [
                      Icon(Icons.timer_outlined),
                      SizedBox(width: 12),
                      Text('Focus timer'),
                    ],
                  ),
                ),
                if (s.aiEnabled)
                  const PopupMenuItem(
                    value: _MoreAction.askAi,
                    child: Row(
                      children: [
                        Icon(Icons.auto_awesome_outlined),
                        SizedBox(width: 12),
                        Text('Ask AI'),
                      ],
                    ),
                  ),
                const PopupMenuItem(
                  value: _MoreAction.export,
                  child: Row(
                    children: [
                      Icon(Icons.ios_share),
                      SizedBox(width: 12),
                      Text('Export'),
                    ],
                  ),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: 'Reading settings',
              color: accent,
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SettingsScreen(
                      settings: s,
                      speech: _speech,
                      onChanged: _updateSettings,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ReadableText(
                          text: _greeting,
                          settings: s,
                          color: onBg,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        ReadableText(
                          text: 'One small step is enough.',
                          settings: s,
                          color: muted,
                          maxLines: 1,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  _progressBadge(accent, surface, onBg),
                ],
              ),
            ),
            // Quick capture: one field, one button, no decisions.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      focusNode: _focusNode,
                      style: ReadableText.baseStyle(s).copyWith(color: onBg),
                      decoration: InputDecoration(
                        hintText: _view == _View.dump
                            ? 'Dump anything on your mind…'
                            : 'What needs doing?',
                        hintStyle: ReadableText.baseStyle(
                          s,
                        ).copyWith(color: muted),
                        filled: true,
                        fillColor: surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: border),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                      textInputAction: TextInputAction.done,
                      onSubmitted: _addTask,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (s.aiEnabled)
                    IconButton.filledTonal(
                      onPressed: _aiCapture,
                      icon: const Icon(Icons.auto_awesome),
                      tooltip: 'AI capture (understands dates and tags)',
                      style: IconButton.styleFrom(backgroundColor: surface),
                    ),
                  if (_speech.canListen)
                    ValueListenableBuilder<bool>(
                      valueListenable: _speech.listening,
                      builder: (_, listening, _) => IconButton.filledTonal(
                        onPressed: _toggleMic,
                        icon: Icon(listening ? Icons.stop : Icons.mic),
                        tooltip: listening
                            ? 'Stop listening'
                            : 'Dictate a note',
                        color: listening ? Colors.red : accent,
                        style: IconButton.styleFrom(backgroundColor: surface),
                      ),
                    ),
                  IconButton.filled(
                    onPressed: _onFab,
                    icon: const Icon(Icons.add),
                    tooltip: 'Save note',
                  ),
                ],
              ),
            ),

            // Live transcript with optional filler cleanup and adjustable speed.
            if (_speech.canListen)
              ValueListenableBuilder<String>(
                valueListenable: _speech.transcript,
                builder: (_, value, _) {
                  if (value.trim().isEmpty) return const SizedBox.shrink();
                  final shown = s.cleanFillerWords
                      ? TextUtils.cleanTranscript(value)
                      : value;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ReadableText(
                            text: shown,
                            settings: s,
                            color: onBg,
                            maxLines: 4,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Slider(
                                  value: s.speechRate,
                                  min: 0.5,
                                  max: 1.6,
                                  divisions: 11,
                                  onChanged: (v) =>
                                      _updateSettings(s.copy()..speechRate = v),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    _speech.speak(shown, rate: s.speechRate),
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('Play'),
                              ),
                              TextButton(
                                onPressed: _addFromVoice,
                                child: const Text('Save'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

            if (_searchOpen)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  style: ReadableText.baseStyle(s).copyWith(color: onBg),
                  decoration: InputDecoration(
                    hintText: 'Search even messy notes…',
                    hintStyle: ReadableText.baseStyle(s).copyWith(color: muted),
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),

            // Colour-coded tags instead of nested folders.
            if (_allTags.isNotEmpty && _view != _View.dump)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      FilterChip(
                        label: const Text('All'),
                        selected: _tagFilter == null,
                        onSelected: (_) => setState(() => _tagFilter = null),
                      ),
                      ..._allTags.map(
                        (tag) => Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: FilterChip(
                            avatar: CircleAvatar(
                              backgroundColor: _tagColor(tag),
                            ),
                            label: Text('#$tag'),
                            selected: _tagFilter == tag,
                            onSelected: (_) => setState(
                              () => _tagFilter = _tagFilter == tag ? null : tag,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
              child: Row(
                children: [
                  Expanded(
                    child: ReadableText(
                      text: _summaryText,
                      settings: s,
                      color: muted,
                      maxLines: 1,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  if (!s.focusMode)
                    SegmentedButton<_Filter>(
                      segments: const [
                        ButtonSegment(value: _Filter.all, label: Text('All')),
                        ButtonSegment(value: _Filter.open, label: Text('Open')),
                        ButtonSegment(value: _Filter.done, label: Text('Done')),
                      ],
                      selected: {_filter},
                      onSelectionChanged: (set) =>
                          setState(() => _filter = set.first),
                    ),
                ],
              ),
            ),

            Expanded(
              child: _buildContent(
                bg,
                surface,
                onSurface,
                muted,
                accent,
                border,
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _onFab,
          tooltip: 'Save note',
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _progressBadge(Color accent, Color surface, Color onBg) {
    final open = _tasks
        .where((task) => !task.isCompleted && !task.isNote)
        .length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: [
          Text(
            '$open',
            style: TextStyle(
              color: accent,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            'to do',
            style: TextStyle(color: onBg.withValues(alpha: 0.68), fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    Color bg,
    Color surface,
    Color onSurface,
    Color muted,
    Color accent,
    Color border,
  ) {
    switch (_view) {
      case _View.list:
        return _taskList(
          _visibleTasks,
          surface,
          onSurface,
          muted,
          border,
          accent,
        );
      case _View.timeline:
        return _timeline(surface, onSurface, muted, border, accent);
      case _View.topics:
        return _topics(surface, onSurface, muted, border, accent);
      case _View.dump:
        return _brainDumpView(surface, onSurface, muted, border, accent);
      case _View.notes:
        return _notesView(surface, onSurface, muted, border, accent);
      case _View.connections:
        return _connectionsView(surface, onSurface, muted, border, accent);
      case _View.daily:
        return _dailyView(surface, onSurface, muted, border, accent);
    }
  }

  Widget _notesView(
    Color surface,
    Color onSurface,
    Color muted,
    Color border,
    Color accent,
  ) {
    final notes = _visibleTasks;
    if (notes.isEmpty) {
      return _emptyMessage(
        'Notes live here. Write with Markdown and link notes with [[Name]].',
        muted,
      );
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      itemCount: notes.length,
      itemBuilder: (context, index) {
        final note = notes[index];
        return Card(
          color: surface,
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            title: ReadableText(
              text: note.taskName,
              settings: _settings,
              color: onSurface,
              maxLines: 2,
            ),
            subtitle: ReadableText(
              text: TextUtils.shortSummary(note.body),
              settings: _settings,
              color: muted,
              maxLines: 2,
              style: const TextStyle(fontSize: 13),
            ),
            trailing: IconButton(
              tooltip: 'Open comfortable reader',
              icon: const Icon(Icons.chrome_reader_mode_outlined),
              color: accent,
              onPressed: () => _openReader(note),
            ),
            onTap: () => _openDetail(note),
          ),
        );
      },
    );
  }

  Widget _connectionsView(
    Color surface,
    Color onSurface,
    Color muted,
    Color border,
    Color accent,
  ) {
    final linked = _tasks
        .where(
          (t) => MarkdownService.linksIn('${t.taskName} ${t.body}').isNotEmpty,
        )
        .toList();
    if (linked.isEmpty) {
      return _emptyMessage(
        'No links yet. Type [[Another note]] inside a note to connect them.',
        muted,
      );
    }
    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      children: linked.map((task) {
        final links = MarkdownService.linksIn('${task.taskName} ${task.body}');
        final back = MarkdownService.backlinksTo(task.taskName, _tasks);
        return Card(
          color: surface,
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ReadableText(
                  text: task.taskName,
                  settings: _settings,
                  color: onSurface,
                  maxLines: 2,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                ReadableText(
                  text: 'Links to: ${links.join(', ')}',
                  settings: _settings,
                  color: accent,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 13),
                ),
                if (back.isNotEmpty)
                  ReadableText(
                    text: 'Linked from ${back.length} note(s)',
                    settings: _settings,
                    color: muted,
                    maxLines: 1,
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _dailyView(
    Color surface,
    Color onSurface,
    Color muted,
    Color border,
    Color accent,
  ) {
    final items = _visibleTasks;
    if (items.isEmpty) {
      return _emptyMessage('Nothing written yet today.', muted);
    }
    final groups = <String, List<TaskItem>>{};
    for (final item in items) {
      groups.putIfAbsent(item.dateLabel, () => []).add(item);
    }
    return ListView(
      controller: _scrollController,
      children: groups.entries
          .map(
            (entry) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: ReadableText(
                    text: entry.key,
                    settings: _settings,
                    color: accent,
                    maxLines: 1,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ...entry.value.map(
                  (item) => Card(
                    color: surface,
                    margin: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 3,
                    ),
                    child: ListTile(
                      title: ReadableText(
                        text: item.taskName,
                        settings: _settings,
                        color: onSurface,
                        maxLines: 2,
                      ),
                      subtitle: item.body.trim().isEmpty
                          ? null
                          : ReadableText(
                              text: TextUtils.shortSummary(item.body),
                              settings: _settings,
                              color: muted,
                              maxLines: 2,
                              style: const TextStyle(fontSize: 12),
                            ),
                      onTap: () => _openDetail(item),
                    ),
                  ),
                ),
              ],
            ),
          )
          .toList(),
    );
  }

  Widget _taskList(
    List<TaskItem> tasks,
    Color surface,
    Color onSurface,
    Color muted,
    Color border,
    Color accent,
  ) {
    if (tasks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: ReadableText(
            text: _searchController.text.isNotEmpty
                ? 'Nothing matched that search.'
                : 'No tasks yet. Type above or tap the mic to say one.',
            settings: _settings,
            color: muted,
            maxLines: 5,
          ),
        ),
      );
    }
    final showNextStep =
        _view == _View.list &&
        _filter != _Filter.done &&
        _tagFilter == null &&
        _searchController.text.isEmpty &&
        _nextTask != null;
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      itemCount: tasks.length + (showNextStep ? 1 : 0),
      itemBuilder: (context, index) {
        if (showNextStep && index == 0) {
          final next = _nextTask!;
          return _nextStepCard(next, surface, onSurface, muted, accent);
        }
        final taskIndex = index - (showNextStep ? 1 : 0);
        final task = tasks[taskIndex];
        final realIndex = _tasks.indexOf(task);
        return Dismissible(
          key: ValueKey(task.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            margin: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.delete_outline, color: Colors.white),
          ),
          onDismissed: (_) => realIndex >= 0 ? _deleteTask(realIndex) : null,
          child: _taskCard(
            task,
            realIndex,
            surface,
            onSurface,
            muted,
            border,
            accent,
          ),
        );
      },
    );
  }

  Widget _nextStepCard(
    TaskItem task,
    Color surface,
    Color onSurface,
    Color muted,
    Color accent,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(2, 4, 2, 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accent.withValues(alpha: 0.13), surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.spa_outlined, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YOUR NEXT STEP',
                  style: TextStyle(
                    color: accent,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 3),
                ReadableText(
                  text: task.taskName,
                  settings: _settings,
                  color: onSurface,
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'You only need to start here.',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: 'Break this task into steps',
            onPressed: () => _openDetail(task),
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
        ],
      ),
    );
  }

  Widget _taskCard(
    TaskItem task,
    int index,
    Color surface,
    Color onSurface,
    Color muted,
    Color border,
    Color accent,
  ) {
    return Card(
      color: surface,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => index >= 0 ? _toggleTask(index) : null,
        onLongPress: () => index >= 0 ? _showPriorityPicker(index) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    task.isCompleted
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: task.isCompleted ? accent : muted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ReadableText(
                      text: task.taskName,
                      settings: _settings,
                      color: task.isCompleted ? muted : onSurface,
                      maxLines: 4,
                      decoration: task.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.open_in_full_outlined),
                    color: accent,
                    tooltip: 'Open details',
                    onPressed: () => _openDetail(task),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chrome_reader_mode_outlined),
                    color: accent,
                    tooltip: 'Open comfortable reader',
                    onPressed: () => _openReader(task),
                  ),
                  if (task.priority > 0)
                    Container(
                      width: 4,
                      height: 24,
                      decoration: BoxDecoration(
                        color: _priorityColor(task.priority),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
              if (task.dueDate != null || task.subtasks.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 34, top: 2),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      if (task.dueDate != null)
                        Chip(
                          avatar: Icon(
                            Icons.event,
                            size: 14,
                            color: task.isOverdue ? Colors.red : accent,
                          ),
                          label: ReadableText(
                            text: task.dueLabel,
                            settings: _settings,
                            color: task.isOverdue ? Colors.red : muted,
                            maxLines: 1,
                            style: const TextStyle(fontSize: 12),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      if (task.subtasks.isNotEmpty)
                        Chip(
                          avatar: const Icon(Icons.checklist, size: 14),
                          label: ReadableText(
                            text:
                                '${task.doneSubtasks}/${task.subtasks.length} steps',
                            settings: _settings,
                            color: muted,
                            maxLines: 1,
                            style: const TextStyle(fontSize: 12),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ),
              if (task.notes.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 34, top: 4),
                  child: ReadableText(
                    text: task.notes.trim(),
                    settings: _settings,
                    color: muted,
                    maxLines: 3,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              if (task.tags.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 34, top: 6),
                  child: Wrap(
                    spacing: 6,
                    children: task.tags
                        .map(
                          (tag) => Chip(
                            avatar: CircleAvatar(
                              backgroundColor: _tagColor(tag),
                            ),
                            label: ReadableText(
                              text: tag,
                              settings: _settings,
                              color: onSurface,
                              maxLines: 1,
                              style: const TextStyle(fontSize: 12),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        )
                        .toList(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timeline(
    Color surface,
    Color onSurface,
    Color muted,
    Color border,
    Color accent,
  ) {
    final tasks = _visibleTasks;
    if (tasks.isEmpty) {
      return _emptyMessage('Nothing on the timeline yet.', muted);
    }
    final groups = <String, List<TaskItem>>{};
    for (final task in tasks) {
      groups.putIfAbsent(task.dateLabel, () => []).add(task);
    }
    return ListView(
      controller: _scrollController,
      children: groups.entries
          .map(
            (entry) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: ReadableText(
                    text: entry.key,
                    settings: _settings,
                    color: accent,
                    maxLines: 1,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ...entry.value.map(
                  (task) => _taskCard(
                    task,
                    _tasks.indexOf(task),
                    surface,
                    onSurface,
                    muted,
                    border,
                    accent,
                  ),
                ),
              ],
            ),
          )
          .toList(),
    );
  }

  Widget _topics(
    Color surface,
    Color onSurface,
    Color muted,
    Color border,
    Color accent,
  ) {
    final tasks = _visibleTasks;
    final untagged = tasks.where((t) => t.tags.isEmpty).toList();
    final groups = <String, List<TaskItem>>{};
    for (final task in tasks) {
      for (final tag in task.tags) {
        groups.putIfAbsent(tag, () => []).add(task);
      }
    }
    if (groups.isEmpty && untagged.isEmpty) {
      return _emptyMessage('No topics yet.', muted);
    }
    return ListView(
      controller: _scrollController,
      children: [
        ...groups.entries.map(
          (entry) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 6,
                      backgroundColor: _tagColor(entry.key),
                    ),
                    const SizedBox(width: 8),
                    ReadableText(
                      text: '#${entry.key}',
                      settings: _settings,
                      color: accent,
                      maxLines: 1,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              ...entry.value.map(
                (task) => _taskCard(
                  task,
                  _tasks.indexOf(task),
                  surface,
                  onSurface,
                  muted,
                  border,
                  accent,
                ),
              ),
            ],
          ),
        ),
        if (untagged.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: ReadableText(
              text: 'Other',
              settings: _settings,
              color: muted,
              maxLines: 1,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ...untagged.map(
          (task) => _taskCard(
            task,
            _tasks.indexOf(task),
            surface,
            onSurface,
            muted,
            border,
            accent,
          ),
        ),
      ],
    );
  }

  Widget _brainDumpView(
    Color surface,
    Color onSurface,
    Color muted,
    Color border,
    Color accent,
  ) {
    if (_brainDump.isEmpty) {
      return _emptyMessage(
        'Brain dump: type or dictate anything. We will help tidy it later.',
        muted,
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: ReadableText(
                  text: 'What did you mean by these? Review when ready.',
                  settings: _settings,
                  color: muted,
                  maxLines: 2,
                ),
              ),
              TextButton.icon(
                onPressed: _structureDump,
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Tidy up'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            itemCount: _brainDump.length,
            itemBuilder: (context, index) {
              final entry = _brainDump[index];
              return Card(
                color: surface,
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  title: ReadableText(
                    text: entry,
                    settings: _settings,
                    color: onSurface,
                    maxLines: 4,
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    color: muted,
                    onPressed: () {
                      setState(() => _brainDump.removeAt(index));
                      _storage.saveBrainDump(_brainDump);
                    },
                  ),
                  onLongPress: () async {
                    final result = await _openFocus(
                      initial: entry,
                      addAsTask: false,
                    );
                    if (result != null && mounted) {
                      setState(() => _brainDump.removeAt(index));
                      _storage.saveBrainDump(_brainDump);
                    }
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _emptyMessage(String text, Color muted) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: ReadableText(
        text: text,
        settings: _settings,
        color: muted,
        maxLines: 6,
      ),
    ),
  );

  Color _tagColor(String tag) {
    const colors = <String, int>{
      'work': 0xFF4C78A8,
      'home': 0xFF6D9773,
      'health': 0xFFC57B78,
      'family': 0xFFB07AA1,
      'money': 0xFFD49A5E,
      'ideas': 0xFF8A73B4,
      'urgent': 0xFFD9534F,
    };
    final hex = colors[tag];
    if (hex != null) return Color(hex);
    final hash = tag.hashCode.abs() % 360;
    return HSLColor.fromAHSL(1, hash.toDouble(), 0.45, 0.55).toColor();
  }

  Color _priorityColor(int priority) {
    switch (priority) {
      case 1:
        return Colors.green;
      case 2:
        return Colors.amber;
      case 3:
        return Colors.red;
      default:
        return Colors.transparent;
    }
  }
}
