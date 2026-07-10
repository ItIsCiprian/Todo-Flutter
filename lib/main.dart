import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const TodoApp());
}

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Modern Todo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFE44234),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFE44234),
        brightness: Brightness.dark,
      ),
      home: const TodoListScreen(),
    );
  }
}

class TaskItem {
  final String id;
  String taskName;
  bool isCompleted;
  int priority; // 0=none, 1=low, 2=medium, 3=high

  TaskItem({
    required this.id,
    required this.taskName,
    this.isCompleted = false,
    this.priority = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'taskName': taskName,
        'isCompleted': isCompleted,
        'priority': priority,
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
        id: json['id'] as String,
        taskName: json['taskName'] as String,
        isCompleted: json['isCompleted'] as bool? ?? false,
        priority: json['priority'] as int? ?? 0,
      );
}

class TodoListScreen extends StatefulWidget {
  const TodoListScreen({super.key});

  @override
  State<TodoListScreen> createState() => _TodoListScreenState();
}

class _TodoListScreenState extends State<TodoListScreen> {
  final List<TaskItem> _tasks = [];
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _textFocusNode = FocusNode();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _textFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('tasks_json');
    if (raw != null) {
      final list = json.decode(raw) as List<dynamic>;
      setState(() {
        _tasks.addAll(list.map((e) => TaskItem.fromJson(e as Map<String, dynamic>)));
        _resort();
        _loaded = true;
      });
    } else {
      setState(() => _loaded = true);
    }
  }

  Future<void> _saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = json.encode(_tasks.map((e) => e.toJson()).toList());
    await prefs.setString('tasks_json', raw);
  }

  void _resort() {
    _tasks.sort((a, b) {
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }
      if (a.priority != b.priority) {
        return b.priority.compareTo(a.priority);
      }
      return a.taskName.toLowerCase().compareTo(b.taskName.toLowerCase());
    });
  }

  void _addTask(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      _tasks.insert(0, TaskItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        taskName: trimmed,
      ));
      _resort();
    });
    _saveTasks();
    _textController.clear();
    _scrollToTop();
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  void _onFabPressed() {
    if (_textController.text.trim().isNotEmpty) {
      _addTask(_textController.text);
    } else {
      _textFocusNode.requestFocus();
    }
  }

  void _toggleTask(int index) {
    setState(() {
      _tasks[index].isCompleted = !_tasks[index].isCompleted;
      _resort();
    });
    _saveTasks();
  }

  void _deleteTask(int index) {
    final removed = _tasks.removeAt(index);
    setState(() {});
    _saveTasks();
    _showUndoSnackbar(removed);
  }

  void _showUndoSnackbar(TaskItem removed) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${removed.taskName}" deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            setState(() {
              _tasks.add(removed);
              _resort();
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
      _resort();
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
              child: Text('Set Priority', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            _priorityOption(ctx, index, 0, 'None', task.priority == 0, Colors.transparent),
            _priorityOption(ctx, index, 1, 'Low', task.priority == 1, Colors.green),
            _priorityOption(ctx, index, 2, 'Medium', task.priority == 2, Colors.amber),
            _priorityOption(ctx, index, 3, 'High', task.priority == 3, Colors.red),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _priorityOption(BuildContext ctx, int index, int value, String label, bool selected, Color color) {
    return ListTile(
      leading: Icon(
        value == 0 ? Icons.block : Icons.flag,
        color: color != Colors.transparent ? color : null,
      ),
      title: Text(label),
      trailing: selected ? const Icon(Icons.check) : null,
      onTap: () {
        Navigator.of(ctx).pop();
        _setPriority(index, value);
      },
    );
  }

  Color _priorityColor(int priority) {
    switch (priority) {
      case 1: return Colors.green;
      case 2: return Colors.amber;
      case 3: return Colors.red;
      default: return Colors.transparent;
    }
  }

  Widget _buildPriorityBadge(int priority) {
    if (priority == 0) return const SizedBox.shrink();
    return Container(
      width: 4,
      height: 24,
      margin: const EdgeInsets.only(left: 8),
      decoration: BoxDecoration(
        color: _priorityColor(priority),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  Widget _buildCheckIndicator(bool completed) {
    return Icon(
      completed ? Icons.check_circle : Icons.radio_button_unchecked,
      color: completed
          ? Theme.of(context).colorScheme.primary
          : Theme.of(context).colorScheme.outline,
    );
  }

  String _summaryText() {
    final total = _tasks.length;
    if (total == 0) return 'No tasks yet. Add one above!';
    final completed = _tasks.where((t) => t.isCompleted).length;
    return '$completed of $total tasks completed';
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My Tasks',
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              'Tap to complete \u2022 Long press to delete',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textController,
                    focusNode: _textFocusNode,
                    decoration: InputDecoration(
                      hintText: 'What needs to be done?',
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (value) => _addTask(value),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => _addTask(_textController.text),
                  child: const Text('Add Task'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _summaryText(),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          Expanded(
            child: _tasks.isEmpty
                ? Center(
                    child: Text(
                      'No tasks yet. Add one above!',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    itemCount: _tasks.length,
                    itemBuilder: (context, index) {
                      final task = _tasks[index];
                      return Dismissible(
                        key: ValueKey(task.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.error,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.delete_outline, color: Colors.white),
                        ),
                        onDismissed: (_) => _deleteTask(index),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 200),
                          opacity: task.isCompleted ? 0.7 : 1.0,
                          child: Card(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _toggleTask(index),
                              onLongPress: () => _deleteTask(index),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Row(
                                  children: [
                                    GestureDetector(
                                      onLongPress: () => _showPriorityPicker(index),
                                      child: _buildCheckIndicator(task.isCompleted),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        task.taskName,
                                        style: theme.textTheme.bodyLarge?.copyWith(
                                          decoration: task.isCompleted
                                              ? TextDecoration.lineThrough
                                              : null,
                                          color: task.isCompleted
                                              ? theme.colorScheme.onSurfaceVariant
                                              : theme.colorScheme.onSurface,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => _showPriorityPicker(index),
                                      child: _buildPriorityBadge(task.priority),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _onFabPressed,
        child: const Icon(Icons.add),
      ),
    );
  }
}
