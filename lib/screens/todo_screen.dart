import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/accessibility_settings.dart';
import '../models/task.dart';
import '../services/export_service.dart';
import '../services/speech_service.dart';
import '../services/storage.dart';
import '../services/text_utils.dart';
import '../widgets/readable_text.dart';
import 'focus_screen.dart';
import 'settings_screen.dart';

enum _View { list, timeline, topics, dump }
enum _Filter { all, open, done }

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

  bool _loaded = false;
  _View _view = _View.list;
  _Filter _filter = _Filter.all;
  String? _tagFilter;
  bool _searchOpen = false;
  String? _speakingTaskId;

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
  }

  void _addTask(String raw) {
    var title = raw.trim();
    if (title.isEmpty) return;

    if (_settings.cleanFillerWords && _speech.transcript.value.isNotEmpty) {
      title = TextUtils.cleanTranscript(title);
    }
    final tags = _settings.suggestTags ? TextUtils.suggestTags(title) : <String>[];

    if (_view == _View.dump) {
      setState(() {
        _brainDump.add(title);
      });
      _storage.saveBrainDump(_brainDump);
    } else {
      setState(() {
        _tasks.insert(
          0,
          TaskItem(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            taskName: title,
            tags: tags,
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
    setState(() {
      _tasks[index].isCompleted = !_tasks[index].isCompleted;
      _sort();
    });
    _saveTasks();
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
              child: Text('Set priority', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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

  Widget _priorityOption(BuildContext ctx, int index, int value, String label, bool selected) {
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

  Future<void> _readAloud(TaskItem task) async {
    if (_speakingTaskId == task.id && _speech.speaking.value) {
      await _speech.stopSpeaking();
      setState(() => _speakingTaskId = null);
      return;
    }
    setState(() => _speakingTaskId = task.id);
    await _speech.speak(
      '${task.taskName}. ${task.notes}',
      rate: _settings.speechRate,
    );
    if (mounted) setState(() => _speakingTaskId = null);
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
            id: DateTime.now().microsecondsSinceEpoch.toString() + line.length.toString(),
            taskName: line,
            tags: _settings.suggestTags ? TextUtils.suggestTags(line) : <String>[],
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  List<TaskItem> get _visibleTasks {
    var list = _tasks.where((t) => !t.isBrainDump).toList();
    if (_filter == _Filter.open) list = list.where((t) => !t.isCompleted).toList();
    if (_filter == _Filter.done) list = list.where((t) => t.isCompleted).toList();
    if (_tagFilter != null) {
      list = list.where((t) => t.tags.contains(_tagFilter)).toList();
    }
    if (_searchController.text.isNotEmpty) {
      list = list.where((t) => TextUtils.matches(t, _searchController.text)).toList();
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
    final done = _tasks.where((t) => t.isCompleted).length;
    return '$done of ${_tasks.length} done';
  }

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
                Clipboard.setData(ClipboardData(text: ExportService.toMarkdown(_tasks)));
                Navigator.pop(ctx);
                _showMessage('Markdown copied');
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
          text: 'My Tasks',
          settings: s,
          color: onBg,
          maxLines: 1,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search notes',
            color: accent,
            onPressed: () => setState(() => _searchOpen = !_searchOpen),
          ),
          PopupMenuButton<_View>(
            icon: const Icon(Icons.view_agenda_outlined),
            color: surface,
            tooltip: 'Change view',
            onSelected: (v) => setState(() => _view = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _View.list, child: Text('List')),
              PopupMenuItem(value: _View.timeline, child: Text('Timeline (by day)')),
              PopupMenuItem(value: _View.topics, child: Text('Topics (by tag)')),
              PopupMenuItem(value: _View.dump, child: Text('Brain dump')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.timer_outlined),
            tooltip: 'Focus timer',
            color: accent,
            onPressed: () => _openFocus(),
          ),
          IconButton(
            icon: const Icon(Icons.ios_share),
            tooltip: 'Export',
            color: accent,
            onPressed: _showExportSheet,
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
                      hintStyle: ReadableText.baseStyle(s).copyWith(color: muted),
                      filled: true,
                      fillColor: surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: border),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: _addTask,
                  ),
                ),
                const SizedBox(width: 8),
                if (_speech.canListen)
                  ValueListenableBuilder<bool>(
                    valueListenable: _speech.listening,
                    builder: (_, listening, _) => IconButton.filledTonal(
                      onPressed: _toggleMic,
                      icon: Icon(listening ? Icons.stop : Icons.mic),
                      tooltip: listening ? 'Stop listening' : 'Dictate a note',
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
                        ReadableText(text: shown, settings: s, color: onBg, maxLines: 4),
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
                              onPressed: () => _speech.speak(shown, rate: s.speechRate),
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
                          avatar: CircleAvatar(backgroundColor: _tagColor(tag)),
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
                    onSelectionChanged: (set) => setState(() => _filter = set.first),
                  ),
              ],
            ),
          ),

          Expanded(
            child: _buildContent(bg, surface, onSurface, muted, accent, border),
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
        return _taskList(_visibleTasks, surface, onSurface, muted, border, accent);
      case _View.timeline:
        return _timeline(surface, onSurface, muted, border, accent);
      case _View.topics:
        return _topics(surface, onSurface, muted, border, accent);
      case _View.dump:
        return _brainDumpView(surface, onSurface, muted, border, accent);
    }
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
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      itemCount: tasks.length,
      itemBuilder: (context, index) {
        final task = tasks[index];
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

  Widget _taskCard(
    TaskItem task,
    int index,
    Color surface,
    Color onSurface,
    Color muted,
    Color border,
    Color accent,
  ) {
    final speaking = _speakingTaskId == task.id;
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
                    child: ValueListenableBuilder<int>(
                      valueListenable: _speech.spokenStart,
                      builder: (_, start, _) => ValueListenableBuilder<int>(
                        valueListenable: _speech.spokenEnd,
                        builder: (_, end, _) => ReadableText(
                          text: task.taskName,
                          settings: _settings,
                          color: task.isCompleted ? muted : onSurface,
                          maxLines: 4,
                          highlightStart: speaking ? start : -1,
                          highlightEnd: speaking ? end : -1,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      speaking ? Icons.stop_circle : Icons.volume_up_outlined,
                    ),
                    color: accent,
                    tooltip: 'Read aloud',
                    onPressed: () => _readAloud(task),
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
                            avatar: CircleAvatar(backgroundColor: _tagColor(tag)),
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
      children: groups.entries.map(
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
      ).toList(),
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
          child: ReadableText(text: text, settings: _settings, color: muted, maxLines: 6),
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
