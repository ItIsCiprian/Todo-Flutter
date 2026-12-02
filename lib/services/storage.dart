import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/accessibility_settings.dart';
import '../models/task.dart';

/// All persistence in one place. Keys are shared with the original app so
/// existing notes survive the upgrade.
class StorageService {
  static const _tasksKey = 'tasks_json';
  static const _settingsKey = 'a11y_settings_json';
  static const _brainDumpKey = 'brain_dump_json';

  Future<List<TaskItem>> loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_tasksKey);
    if (raw == null || raw.isEmpty) return <TaskItem>[];
    try {
      return TaskItem.listFromJson(raw);
    } catch (_) {
      return <TaskItem>[];
    }
  }

  Future<void> saveTasks(List<TaskItem> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tasksKey, TaskItem.listToJson(tasks));
  }

  Future<A11ySettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) return A11ySettings();
    try {
      return A11ySettings.fromRaw(raw);
    } catch (_) {
      return A11ySettings();
    }
  }

  Future<void> saveSettings(A11ySettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncodeSettings(settings));
  }

  String jsonEncodeSettings(A11ySettings settings) =>
      _jsonEncode(settings.toJson());

  /// Raw brain-dump text is kept separately from structured tasks.
  Future<List<String>> loadBrainDump() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_brainDumpKey);
    if (raw == null || raw.isEmpty) return <String>[];
    try {
      return _decodeStringList(raw);
    } catch (_) {
      return <String>[];
    }
  }

  Future<void> saveBrainDump(List<String> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_brainDumpKey, _jsonEncode(entries));
  }

  String _jsonEncode(Object value) => jsonEncode(value);

  List<String> _decodeStringList(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((e) => e.toString()).toList();
  }
}
