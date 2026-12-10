import 'package:flutter_test/flutter_test.dart';
import 'package:todo_flutter/main.dart';
import 'package:todo_flutter/models/subtask.dart';
import 'package:todo_flutter/models/task.dart';
import 'package:todo_flutter/screens/todo_screen.dart';
import 'package:todo_flutter/services/markdown_service.dart';
import 'package:todo_flutter/services/text_utils.dart';

void main() {
  testWidgets('App renders', (WidgetTester tester) async {
    await tester.pumpWidget(const TodoApp());
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TodoScreen), findsOneWidget);
  });

  test('old task JSON still loads, new fields round-trip', () {
    final tasks = TaskItem.listFromJson(
      '[{"id":"1","taskName":"Buy milk","isCompleted":false,"priority":0}]',
    );
    expect(tasks.single.taskName, 'Buy milk');
    expect(tasks.single.tags, isEmpty);

    final task = TaskItem(
      id: '2',
      taskName: 'Call mum',
      body: 'Ask about [[Health]]',
      dueDate: DateTime(2026, 12, 12),
      recurrence: 'weekly',
      subtasks: [Subtask(title: 'Find number')],
      isNote: true,
    );
    final restored = TaskItem.listFromJson(TaskItem.listToJson([task])).single;
    expect(restored.body, 'Ask about [[Health]]');
    expect(restored.dueDate!.day, 12);
    expect(restored.recurrence, 'weekly');
    expect(restored.subtasks.single.title, 'Find number');
    expect(restored.isNote, isTrue);
  });

  test('filler words are cleaned from transcripts', () {
    final clean = TextUtils.cleanTranscript(
      'um, I need to I need to call the doctor, you know',
    );
    expect(clean.toLowerCase(), contains('call the doctor'));
    expect(clean.toLowerCase(), isNot(contains('you know')));
  });

  test('tags are suggested from content', () {
    expect(TextUtils.suggestTags('Meeting with the client tomorrow'), contains('work'));
    expect(TextUtils.suggestTags('Take the medicine after dinner'), contains('health'));
  });

  test('search forgives case and punctuation', () {
    final task = TaskItem(id: '1', taskName: 'Call Mum — ask about the pills');
    expect(TextUtils.matches(task, 'PILLS'), isTrue);
    expect(TextUtils.matches(task, 'ask about'), isTrue);
  });

  test('natural language quick capture parses date, tag and priority', () {
    final parsed = MarkdownService.parseQuickCapture('Call mum tomorrow #family urgent');
    expect(parsed['title'], 'Call mum');
    expect(parsed['tags'], contains('family'));
    expect(parsed['priority'], 3);
    expect(parsed['due'], isNotNull);
  });

  test('wikilinks and backlinks work', () {
    final a = TaskItem(id: 'a', taskName: 'Health', body: '');
    final b = TaskItem(id: 'b', taskName: 'Gym', body: 'See [[Health]] notes');
    expect(MarkdownService.linksIn(b.body), contains('Health'));
    expect(MarkdownService.backlinksTo('Health', [a, b]), contains(b));
  });

  test('recurring task creates next occurrence', () {
    final task = TaskItem(
      id: 'r',
      taskName: 'Water plants',
      dueDate: DateTime(2026, 12, 1),
      recurrence: 'weekly',
    );
    final next = task.nextOccurrence();
    expect(next, isNotNull);
    expect(next!.dueDate!.day, 8);
    expect(task.isCompleted, isFalse);
  });
}
