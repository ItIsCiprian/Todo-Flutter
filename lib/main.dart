import 'package:flutter/material.dart';

import 'screens/todo_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TodoApp());
}

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kind Tasks - a calmer to-do list',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7C5B43),
          surface: const Color(0xFFFFFCF7),
        ),
        fontFamily: 'OpenDyslexic',
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFC6A0F6),
          brightness: Brightness.dark,
        ),
        fontFamily: 'OpenDyslexic',
      ),
      themeMode: ThemeMode.system,
      home: const TodoScreen(),
    );
  }
}
