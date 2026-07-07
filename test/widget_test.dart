import 'package:flutter_test/flutter_test.dart';
import 'package:todo_flutter/main.dart';

void main() {
  testWidgets('App renders', (WidgetTester tester) async {
    await tester.pumpWidget(const TodoApp());
    expect(find.text('My Tasks'), findsOneWidget);
  });
}
