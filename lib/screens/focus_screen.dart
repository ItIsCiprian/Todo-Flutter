import 'dart:async';

import 'package:flutter/material.dart';

import '../models/accessibility_settings.dart';
import '../services/speech_service.dart';
import '../services/text_utils.dart';
import '../widgets/readable_text.dart';

/// A quiet, one-thing-at-a-time writing space with an optional focus timer.
class FocusScreen extends StatefulWidget {
  final A11ySettings settings;
  final SpeechService speech;
  final String initialText;
  final ValueChanged<String> onSave;

  const FocusScreen({
    super.key,
    required this.settings,
    required this.speech,
    required this.onSave,
    this.initialText = '',
  });

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  late final TextEditingController _controller;
  Timer? _timer;
  int _seconds = 25 * 60;
  int _preset = 25;
  bool _running = false;
  bool _saved = false;
  String _lastStatus = '';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
    widget.speech.listening.addListener(_onListening);
  }

  void _onListening() {
    if (widget.speech.listening.value) return;
    final text = widget.speech.transcript.value.trim();
    if (text.isEmpty) return;
    final cleaned = widget.settings.cleanFillerWords
        ? TextUtils.cleanTranscript(text)
        : text;
    final current = _controller.text.trim();
    setState(() {
      _controller.text = current.isEmpty ? cleaned : '$current $cleaned';
      _controller.selection = TextSelection.collapsed(offset: _controller.text.length);
    });
  }

  void _toggleTimer() {
    setState(() => _running = !_running);
    if (_running) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          if (_seconds > 0) {
            _seconds--;
          } else {
            _running = false;
            _timer?.cancel();
          }
        });
      });
    } else {
      _timer?.cancel();
    }
  }

  void _setPreset(int minutes) {
    _timer?.cancel();
    setState(() {
      _preset = minutes;
      _seconds = minutes * 60;
      _running = false;
    });
  }

  Future<void> _toggleMic() async {
    if (widget.speech.listening.value) {
      await widget.speech.stopListening();
    } else {
      _lastStatus = 'Listening… tap the mic again when you are done.';
      await widget.speech.startListening(rate: widget.settings.speechRate);
    }
    setState(() {});
  }

  void _save() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    widget.onSave(text);
    setState(() => _saved = true);
    Navigator.of(context).pop(text);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.speech.listening.removeListener(_onListening);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final c = s.palette.colors;
    final bg = Color(c.background);
    final onBg = Color(c.onBackground);
    final muted = Color(c.muted);
    final accent = Color(c.accent);
    final surface = Color(c.surface);
    final minutes = (_seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_seconds % 60).toString().padLeft(2, '0');

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: ReadableText(text: 'Focus writing', settings: s, color: onBg, maxLines: 1),
        backgroundColor: surface,
        foregroundColor: onBg,
        actions: [
          IconButton(
            icon: Icon(widget.speech.listening.value ? Icons.mic : Icons.mic_none),
            color: widget.speech.listening.value ? Colors.red : accent,
            tooltip: 'Dictate',
            onPressed: widget.speech.canListen ? _toggleMic : null,
          ),
          IconButton(
            icon: const Icon(Icons.volume_up_outlined),
            color: accent,
            tooltip: 'Read aloud',
            onPressed: () => widget.speech.speak(_controller.text, rate: s.speechRate),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: ReadableText(
                    text: 'Just write. Nothing else matters right now.',
                    settings: s,
                    color: muted,
                    maxLines: 2,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: ReadableText(
                    text: '$minutes:$secs',
                    settings: s,
                    color: _running ? accent : onBg,
                    maxLines: 1,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final m in [5, 15, 25])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: ReadableText(
                        text: '$m min',
                        settings: s,
                        color: _preset == m ? surface : muted,
                        maxLines: 1,
                        style: const TextStyle(fontSize: 13),
                      ),
                      selected: _preset == m,
                      onSelected: (_) => _setPreset(m),
                      selectedColor: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                const Spacer(),
                IconButton(
                  icon: Icon(_running ? Icons.pause_circle : Icons.play_circle),
                  color: accent,
                  tooltip: _running ? 'Pause timer' : 'Start timer',
                  onPressed: _toggleTimer,
                ),
                IconButton(
                  icon: const Icon(Icons.restart_alt),
                  color: muted,
                  tooltip: 'Reset timer',
                  onPressed: () => _setPreset(_preset),
                ),
              ],
            ),
          ),
          if (_lastStatus.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: ReadableText(text: _lastStatus, settings: s, color: accent, maxLines: 2),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _controller,
                autofocus: true,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: ReadableText.baseStyle(s).copyWith(color: onBg),
                decoration: InputDecoration(
                  hintText: 'Let it all out…',
                  hintStyle: ReadableText.baseStyle(s).copyWith(color: muted),
                  filled: true,
                  fillColor: surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.all(20),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.check),
                      label: ReadableText(
                        text: _saved ? 'Saved' : 'Save note',
                        settings: s,
                        color: surface,
                        maxLines: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
