import 'package:flutter/material.dart';

import '../models/accessibility_settings.dart';
import '../services/markdown_service.dart';
import '../services/speech_service.dart';
import '../widgets/readable_text.dart';

/// A quiet reader for task and note text, with read aloud and a movable ruler.
class ReadingScreen extends StatefulWidget {
  final String title;
  final String body;
  final A11ySettings settings;
  final SpeechService speech;

  const ReadingScreen({
    super.key,
    required this.title,
    required this.body,
    required this.settings,
    required this.speech,
  });

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  bool _rulerOn = true;
  double _rulerTop = 90;
  double _rate = 0.9;
  bool _colorSyllables = true;

  @override
  void initState() {
    super.initState();
    _rate = widget.settings.speechRate.clamp(0.5, 1.6).toDouble();
  }

  String get _text => widget.body.trim().isEmpty
      ? widget.title
      : '${widget.title}\n\n${MarkdownService.plainText(widget.body)}';

  Future<void> _toggleReadAloud() async {
    if (widget.speech.speaking.value) {
      await widget.speech.stopSpeaking();
    } else {
      await widget.speech.speak(_text, rate: _rate);
    }
  }

  @override
  void dispose() {
    widget.speech.stopSpeaking();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final colors = settings.palette.colors;
    final background = Color(colors.background);
    final surface = Color(colors.surface);
    final foreground = Color(colors.onBackground);
    final accent = Color(colors.accent);
    const rulerHeight = 48.0;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: surface,
        foregroundColor: foreground,
        title: ReadableText(
          text: 'Comfortable reading',
          settings: settings,
          color: foreground,
          maxLines: 1,
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxTop = (constraints.maxHeight - rulerHeight)
                    .clamp(0.0, double.infinity)
                    .toDouble();
                final rulerTop = _rulerTop.clamp(0.0, maxTop).toDouble();
                return Stack(
                  children: [
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(22, 24, 22, 36),
                      child: ValueListenableBuilder<int>(
                        valueListenable: widget.speech.spokenStart,
                        builder: (context, start, _) =>
                            ValueListenableBuilder<int>(
                              valueListenable: widget.speech.spokenEnd,
                              builder: (context, end, _) => ReadableText(
                                text: _text,
                                settings: settings,
                                color: foreground,
                                maxLines: 300,
                                overflow: TextOverflow.visible,
                                highlightStart: start,
                                highlightEnd: end,
                                highlightColor: accent.withValues(alpha: 0.28),
                                colorSyllables: _colorSyllables,
                              ),
                            ),
                      ),
                    ),
                    if (_rulerOn) ...[
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: rulerTop,
                        child: IgnorePointer(
                          child: ColoredBox(
                            color: background.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
                      Positioned(
                        top: rulerTop + rulerHeight,
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: IgnorePointer(
                          child: ColoredBox(
                            color: background.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
                      Positioned(
                        top: rulerTop,
                        left: 0,
                        right: 0,
                        height: rulerHeight,
                        child: GestureDetector(
                          onVerticalDragUpdate: (details) => setState(() {
                            _rulerTop = (_rulerTop + details.delta.dy)
                                .clamp(0.0, maxTop)
                                .toDouble();
                          }),
                          child: Container(
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.08),
                              border: Border.symmetric(
                                horizontal: BorderSide(
                                  color: accent.withValues(alpha: 0.75),
                                  width: 1.5,
                                ),
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                Icons.drag_handle,
                                size: 18,
                                color: accent.withValues(alpha: 0.75),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              decoration: BoxDecoration(
                color: surface,
                border: Border(top: BorderSide(color: Color(colors.border))),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(Icons.volume_up_outlined, color: accent),
                            Expanded(
                              child: Slider(
                                value: _rate,
                                min: 0.5,
                                max: 1.6,
                                divisions: 11,
                                label: '${_rate.toStringAsFixed(1)}×',
                                onChanged: (value) =>
                                    setState(() => _rate = value),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: widget.speech.speaking,
                        builder: (context, speaking, _) =>
                            FilledButton.tonalIcon(
                              onPressed: _toggleReadAloud,
                              icon: Icon(
                                speaking ? Icons.stop : Icons.play_arrow,
                              ),
                              label: Text(speaking ? 'Stop' : 'Listen'),
                            ),
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      children: [
                        FilterChip(
                          avatar: const Icon(Icons.horizontal_rule, size: 18),
                          label: const Text('Reading ruler'),
                          selected: _rulerOn,
                          onSelected: (value) =>
                              setState(() => _rulerOn = value),
                        ),
                        FilterChip(
                          avatar: const Icon(Icons.palette_outlined, size: 18),
                          label: const Text('Color syllables'),
                          selected: _colorSyllables,
                          onSelected: (value) =>
                              setState(() => _colorSyllables = value),
                        ),
                      ],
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
