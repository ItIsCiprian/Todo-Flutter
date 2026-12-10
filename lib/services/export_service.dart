import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/task.dart';
import 'markdown_service.dart';

/// Clean exports that keep the notes readable in any other tool.
class ExportService {
  static String toMarkdown(List<TaskItem> tasks) {
    final buffer = StringBuffer('# My Tasks\n\n');
    for (final task in tasks) {
      final mark = task.isCompleted ? 'x' : ' ';
      buffer.writeln('- [$mark] ${task.taskName}');
      if (task.dueDate != null) buffer.writeln('  Due: ${task.dueLabel}');
      if (task.body.trim().isNotEmpty) {
        for (final line in task.body.trim().split(RegExp(r'\r?\n'))) {
          buffer.writeln('  $line');
        }
      }
      for (final step in task.subtasks) {
        buffer.writeln('  - [${step.done ? 'x' : ' '}] ${step.title}');
      }
      if (task.tags.isNotEmpty) {
        buffer.writeln('  Tags: ${task.tags.map((t) => '#$t').join(' ')}');
      }
    }
    return buffer.toString();
  }

  /// A single Markdown document of all notes — drops straight into Obsidian.
  static String toVaultMarkdown(List<TaskItem> tasks) {
    final notes = tasks.where((t) => t.isNote || t.body.trim().isNotEmpty).toList();
    if (notes.isEmpty) return '# Notes\n';
    return notes
        .map((t) => MarkdownService.noteToMarkdown(t))
        .join('\n---\n\n');
  }

  static String toPlainText(List<TaskItem> tasks) {
    final buffer = StringBuffer('My Tasks\n========\n\n');
    for (final task in tasks) {
      buffer.writeln('${task.isCompleted ? '[done]' : '[ ]'} ${task.taskName}');
      if (task.dueDate != null) buffer.writeln('    due: ${task.dueLabel}');
      if (task.body.trim().isNotEmpty) buffer.writeln('    ${task.body.trim()}');
      for (final step in task.subtasks) {
        buffer.writeln('    ${step.done ? '[x]' : '[ ]'} ${step.title}');
      }
      if (task.tags.isNotEmpty) buffer.writeln('    tags: ${task.tags.join(', ')}');
      buffer.writeln();
    }
    return buffer.toString();
  }

  static Future<File> toPdf(List<TaskItem> tasks) async {
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => <pw.Widget>[
          pw.Header(
            level: 0,
            child: pw.Text(
              'My Tasks',
              style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
            ),
          ),
          ...tasks.map(
            (task) => pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  pw.Text(
                    '${task.isCompleted ? '[x]' : '[ ]'} ${task.taskName}',
                    style: pw.TextStyle(
                      fontSize: 13,
                      decoration: task.isCompleted ? pw.TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (task.notes.trim().isNotEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 16, top: 2),
                      child: pw.Text(task.notes.trim(), style: const pw.TextStyle(fontSize: 11)),
                    ),
                  if (task.tags.isNotEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 16, top: 2),
                      child: pw.Text(
                        'Tags: ${task.tags.join(', ')}',
                        style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final bytes = await document.save();
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/my-tasks.pdf');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<void> shareText(String text, {String subject = 'My Tasks'}) async {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  }

  static Future<void> shareFile(File file, {String? text}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: text,
        subject: 'My Tasks',
      ),
    );
  }
}
