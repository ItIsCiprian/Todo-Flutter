import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../models/accessibility_settings.dart';
import '../widgets/readable_text.dart';

class ScanScreen extends StatefulWidget {
  final A11ySettings settings;
  final ValueChanged<String> onRead;
  final ValueChanged<String> onSave;

  const ScanScreen({
    super.key,
    required this.settings,
    required this.onRead,
    required this.onSave,
  });

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _picker = ImagePicker();
  final _controller = TextEditingController();
  bool _busy = false;
  String? _imagePath;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _scan(ImageSource source) async {
    final image = await _picker.pickImage(source: source, imageQuality: 95);
    if (image == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _imagePath = image.path;
    });
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(image.path),
      );
      if (!mounted) return;
      _controller.text = result.text.trim();
      if (_controller.text.isEmpty)
        _error = 'No text found. Try a brighter, sharper photo.';
      setState(() {});
    } catch (error) {
      if (mounted)
        setState(
          () => _error = 'Could not read this image. Try another photo.',
        );
    } finally {
      await recognizer.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.settings.palette.colors;
    final bg = Color(c.background),
        surface = Color(c.surface),
        fg = Color(c.onBackground),
        accent = Color(c.accent),
        muted = Color(c.muted);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: ReadableText(
          text: 'Scan a page',
          settings: widget.settings,
          color: fg,
          maxLines: 1,
        ),
        backgroundColor: surface,
        foregroundColor: fg,
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            'Turn a page into text you can read your way.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _scan(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Take photo'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _scan(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Choose photo'),
                ),
              ),
            ],
          ),
          if (_imagePath != null) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                File(_imagePath!),
                height: 190,
                fit: BoxFit.cover,
              ),
            ),
          ],
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                _error!,
                style: TextStyle(color: Colors.red.shade700),
              ),
            ),
          if (_controller.text.isNotEmpty) ...[
            const SizedBox(height: 18),
            TextField(
              controller: _controller,
              minLines: 8,
              maxLines: 18,
              style: ReadableText.baseStyle(
                widget.settings,
              ).copyWith(color: fg),
              decoration: InputDecoration(
                labelText: 'Recognized text - edit anything that needs fixing',
                filled: true,
                fillColor: surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => widget.onRead(_controller.text.trim()),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Read comfortably'),
            ),
            OutlinedButton.icon(
              onPressed: () => widget.onSave(_controller.text.trim()),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save as note'),
            ),
          ],
        ],
      ),
    );
  }
}
