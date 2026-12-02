import 'package:flutter_test/flutter_test.dart';
import 'package:todo_flutter/main.dart';
import 'package:todo_flutter/models/task.dart';
import 'package:todo_flutter/screens/todo_screen.dart';
import 'package:todo_flutter/services/text_utils.dart';

void main() {
  testWidgets('App renders', (WidgetTester tester) async {
    await tester.pumpWidget(const TodoApp());
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TodoScreen), findsOneWidget);
  });

  test('old task JSON still loads', () {
    final tasks = TaskItem.listFromJson(
      '[{"id":"1","taskName":"Buy milk","isCompleted":false,"priority":0}]',
    );
    expect(tasks.single.taskName, 'Buy milk');
    expect(tasks.single.tags, isEmpty);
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
}
