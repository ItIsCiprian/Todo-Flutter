import 'package:flutter/material.dart';

import '../models/accessibility_settings.dart';
import '../services/speech_service.dart';
import '../widgets/readable_text.dart';

/// All the reading, writing and focus preferences in one calm place.
class SettingsScreen extends StatefulWidget {
  final A11ySettings settings;
  final SpeechService speech;
  final ValueChanged<A11ySettings> onChanged;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.speech,
    required this.onChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late A11ySettings _s;
  late final TextEditingController _endpoint;
  late final TextEditingController _model;

  @override
  void initState() {
    super.initState();
    _s = widget.settings.copy();
    _endpoint = TextEditingController(text: _s.aiEndpoint);
    _model = TextEditingController(text: _s.aiModel);
  }

  @override
  void dispose() {
    _endpoint.dispose();
    _model.dispose();
    super.dispose();
  }

  void _update(A11ySettings next) {
    setState(() => _s = next);
    widget.onChanged(next);
  }

  void _set(void Function(A11ySettings) mutate) {
    final next = _s.copy();
    mutate(next);
    _update(next);
  }

  Future<void> _preview() async {
    await widget.speech.speak(
      'This is how your notes will sound. You can change the reading speed below.',
      rate: _s.speechRate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = _s.palette.colors;
    final bg = Color(palette.background);
    final surface = Color(palette.surface);
    final onBg = Color(palette.onBackground);
    final muted = Color(palette.muted);
    final accent = Color(palette.accent);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: ReadableText(
          text: 'Reading & focus settings',
          settings: _s,
          color: onBg,
          maxLines: 1,
        ),
        backgroundColor: surface,
        foregroundColor: onBg,
        actions: [
          TextButton(
            onPressed: () => _update(A11ySettings()),
            child: ReadableText(
              text: 'Reset',
              settings: _s,
              color: accent,
              maxLines: 1,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section('Reading', onBg, accent),
          Card(
            color: surface,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReadableText(
                    text: 'Start with a reading profile',
                    settings: _s,
                    color: onBg,
                    maxLines: 1,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _profileChip(
                        'Comfort',
                        () => _applyProfile(
                          fontSize: 18,
                          spacing: 0.8,
                          lineHeight: 1.55,
                          background: 'cream',
                        ),
                      ),
                      _profileChip(
                        'More space',
                        () => _applyProfile(
                          fontSize: 21,
                          spacing: 1.4,
                          lineHeight: 1.8,
                          background: 'softGray',
                        ),
                      ),
                      _profileChip(
                        'Low glare',
                        () => _applyProfile(
                          fontSize: 19,
                          spacing: 1.0,
                          lineHeight: 1.65,
                          background: 'dark',
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Choose a starting point, then fine tune below.',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          _choice<String>(
            label: 'Font',
            values: const ['OpenDyslexic', 'System'],
            labels: const ['OpenDyslexic (recommended)', 'System font'],
            value: _s.fontFamily,
            onChanged: (v) => _set((s) => s.fontFamily = v),
            onBg: onBg,
            muted: muted,
            surface: surface,
          ),
          _slider(
            label: 'Text size',
            value: _s.fontSize,
            min: 14,
            max: 30,
            divisions: 16,
            display: '${_s.fontSize.round()} px',
            onChanged: (v) => _set((s) => s.fontSize = v),
            onBg: onBg,
            muted: muted,
          ),
          _slider(
            label: 'Letter spacing',
            value: _s.letterSpacing,
            min: 0,
            max: 2.5,
            divisions: 10,
            display: _s.letterSpacing.toStringAsFixed(1),
            onChanged: (v) => _set((s) => s.letterSpacing = v),
            onBg: onBg,
            muted: muted,
          ),
          _slider(
            label: 'Line height',
            value: _s.lineHeight,
            min: 1,
            max: 2.2,
            divisions: 12,
            display: '${_s.lineHeight.toStringAsFixed(1)}×',
            onChanged: (v) => _set((s) => s.lineHeight = v),
            onBg: onBg,
            muted: muted,
          ),
          _choice<String>(
            label: 'Background',
            values: const ['cream', 'softGray', 'dark', 'system'],
            labels: const ['Cream', 'Soft gray', 'Dark', 'System'],
            value: _s.background,
            onChanged: (v) => _set((s) => s.background = v),
            onBg: onBg,
            muted: muted,
            surface: surface,
          ),
          _switch(
            label: 'Highlight words while reading aloud',
            subtitle: 'Shows the current word as it is spoken',
            value: _s.wordHighlight,
            onChanged: (v) => _set((s) => s.wordHighlight = v),
            onBg: onBg,
            muted: muted,
          ),
          _switch(
            label: 'High contrast text',
            value: _s.highContrast,
            onChanged: (v) => _set((s) => s.highContrast = v),
            onBg: onBg,
            muted: muted,
          ),

          const SizedBox(height: 8),
          _section('Voice', onBg, accent),
          _slider(
            label: 'Reading speed',
            value: _s.speechRate,
            min: 0.5,
            max: 1.6,
            divisions: 11,
            display: '${_s.speechRate.toStringAsFixed(1)}×',
            onChanged: (v) => _set((s) => s.speechRate = v),
            onBg: onBg,
            muted: muted,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: ReadableText(
              text: 'Hear a preview',
              settings: _s,
              color: onBg,
              maxLines: 1,
            ),
            trailing: IconButton(
              icon: const Icon(Icons.play_circle_outline),
              color: accent,
              onPressed: _preview,
              tooltip: 'Play preview',
            ),
          ),
          _switch(
            label: 'Clean up filler words from voice notes',
            subtitle: 'Removes “um”, “like” and repeated words',
            value: _s.cleanFillerWords,
            onChanged: (v) => _set((s) => s.cleanFillerWords = v),
            onBg: onBg,
            muted: muted,
          ),

          const SizedBox(height: 8),
          _section('Focus & organisation', onBg, accent),
          _switch(
            label: 'Suggest tags automatically',
            subtitle: 'Colour-coded tags instead of folders',
            value: _s.suggestTags,
            onChanged: (v) => _set((s) => s.suggestTags = v),
            onBg: onBg,
            muted: muted,
          ),
          _switch(
            label: 'Tap a note to read it aloud',
            value: _s.readOnTap,
            onChanged: (v) => _set((s) => s.readOnTap = v),
            onBg: onBg,
            muted: muted,
          ),
          _switch(
            label: 'Distraction-free by default',
            subtitle: 'Hide extra controls until you ask for them',
            value: _s.focusMode,
            onChanged: (v) => _set((s) => s.focusMode = v),
            onBg: onBg,
            muted: muted,
          ),
          _switch(
            label: 'Show formatting tools',
            value: _s.showFormatting,
            onChanged: (v) => _set((s) => s.showFormatting = v),
            onBg: onBg,
            muted: muted,
          ),
          const SizedBox(height: 8),
          _section('Local AI (Ollama)', onBg, accent),
          _switch(
            label: 'Use AI features',
            subtitle: 'Runs on your own machine — nothing leaves it',
            value: _s.aiEnabled,
            onChanged: (v) => _set((s) => s.aiEnabled = v),
            onBg: onBg,
            muted: muted,
          ),
          _switch(
            label: 'Smart capture',
            subtitle: 'Understands "tomorrow", "#home", "urgent" as you type',
            value: _s.aiSmartCapture,
            onChanged: (v) => _set((s) => s.aiSmartCapture = v),
            onBg: onBg,
            muted: muted,
          ),
          _switch(
            label: 'AI tag suggestions',
            value: _s.aiAutoTags,
            onChanged: (v) => _set((s) => s.aiAutoTags = v),
            onBg: onBg,
            muted: muted,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: ReadableText(
              text: 'Ollama address',
              settings: _s,
              color: onBg,
              maxLines: 1,
            ),
            subtitle: TextField(
              onChanged: (v) => _set((s) => s.aiEndpoint = v),
              controller: _endpoint,
              style: ReadableText.baseStyle(
                _s,
              ).copyWith(color: onBg, fontSize: 13),
              decoration: const InputDecoration(isDense: true),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: ReadableText(
              text: 'Model',
              settings: _s,
              color: onBg,
              maxLines: 1,
            ),
            subtitle: TextField(
              onChanged: (v) => _set((s) => s.aiModel = v),
              controller: _model,
              style: ReadableText.baseStyle(
                _s,
              ).copyWith(color: onBg, fontSize: 13),
              decoration: const InputDecoration(isDense: true),
            ),
          ),
          const SizedBox(height: 24),
          ReadableText(
            text:
                'Tip: open the focus timer from the top bar for a quiet, '
                'one-thing-at-a-time writing session.',
            settings: _s,
            color: muted,
            maxLines: 6,
          ),
          const SizedBox(height: 24),
          _section('About Kind Tasks', onBg, accent),
          Card(
            color: surface,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReadableText(
                    text:
                        'Make starting easier. Keep the rest out of your way.',
                    settings: _s,
                    color: onBg,
                    maxLines: 3,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ReadableText(
                    text: 'Made by Ionut Ciprian Anescu.',
                    settings: _s,
                    color: muted,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 8),
                  const SelectableText(
                    'GitHub: https://github.com/ItIsCiprian',
                  ),
                  const SizedBox(height: 8),
                  ReadableText(
                    text:
                        'Capture tasks and notes, scan pages into editable text, read with a movable ruler and colorized syllables, and use voice and focus tools.',
                    settings: _s,
                    color: onBg,
                    maxLines: 8,
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileChip(String label, VoidCallback onPressed) => ActionChip(
    avatar: const Icon(Icons.tune, size: 16),
    label: Text(label),
    onPressed: onPressed,
  );

  void _applyProfile({
    required double fontSize,
    required double spacing,
    required double lineHeight,
    required String background,
  }) {
    _set((settings) {
      settings.fontSize = fontSize;
      settings.letterSpacing = spacing;
      settings.lineHeight = lineHeight;
      settings.background = background;
    });
  }

  Widget _section(String label, Color onBg, Color accent) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: ReadableText(
      text: label.toUpperCase(),
      settings: _s,
      color: accent,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
      maxLines: 1,
    ),
  );

  Widget _slider({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String display,
    required ValueChanged<double> onChanged,
    required Color onBg,
    required Color muted,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Row(
      children: [
        Expanded(
          child: ReadableText(
            text: label,
            settings: _s,
            color: onBg,
            maxLines: 1,
          ),
        ),
        ReadableText(
          text: display,
          settings: _s,
          color: muted,
          maxLines: 1,
          style: const TextStyle(fontSize: 13),
        ),
      ],
    ),
    subtitle: Slider(
      value: value,
      min: min,
      max: max,
      divisions: divisions,
      onChanged: onChanged,
    ),
  );

  Widget _switch({
    required String label,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color onBg,
    required Color muted,
  }) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: ReadableText(text: label, settings: _s, color: onBg, maxLines: 2),
    subtitle: subtitle == null
        ? null
        : ReadableText(text: subtitle, settings: _s, color: muted, maxLines: 2),
    value: value,
    onChanged: onChanged,
  );

  Widget _choice<T>({
    required String label,
    required List<T> values,
    required List<String> labels,
    required T value,
    required ValueChanged<T> onChanged,
    required Color onBg,
    required Color muted,
    required Color surface,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: ReadableText(text: label, settings: _s, color: onBg, maxLines: 1),
    subtitle: Wrap(
      spacing: 8,
      children: List.generate(values.length, (i) {
        final selected = values[i] == value;
        return ChoiceChip(
          label: ReadableText(
            text: labels[i],
            settings: _s,
            color: selected ? surface : muted,
            maxLines: 1,
            style: const TextStyle(fontSize: 13),
          ),
          selected: selected,
          onSelected: (_) => onChanged(values[i]),
          selectedColor: Theme.of(context).colorScheme.primary,
        );
      }),
    ),
  );
}
