import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/accessibility_settings.dart';

class _Token {
  final String text;
  final int start;
  final int end;
  final bool space;

  const _Token(this.text, this.start, this.end, this.space);
}

/// Text that follows the person's reading preferences and can highlight the
/// word currently being spoken (word-level highlighting for text-to-speech).
class ReadableText extends StatelessWidget {
  final String text;
  final A11ySettings settings;
  final Color color;
  final int highlightStart;
  final int highlightEnd;
  final Color highlightColor;
  final int maxLines;
  final TextOverflow overflow;
  final TextStyle? style;
  final FontStyle? fontStyle;
  final TextDecoration? decoration;
  final bool colorSyllables;

  const ReadableText({
    super.key,
    required this.text,
    required this.settings,
    required this.color,
    this.highlightStart = -1,
    this.highlightEnd = -1,
    this.highlightColor = const Color(0xFFFFD54F),
    this.maxLines = 4,
    this.overflow = TextOverflow.ellipsis,
    this.style,
    this.fontStyle,
    this.decoration,
    this.colorSyllables = false,
  });

  /// Base style used by every piece of text in the app.
  static TextStyle baseStyle(A11ySettings settings) => TextStyle(
    fontFamily: settings.fontFamily == 'OpenDyslexic' ? 'OpenDyslexic' : null,
    fontSize: settings.fontSize,
    letterSpacing: settings.letterSpacing,
    height: settings.lineHeight,
  );

  @override
  Widget build(BuildContext context) {
    final merged = baseStyle(settings)
        .merge(style)
        .copyWith(color: color, fontStyle: fontStyle, decoration: decoration);

    final spans = <TextSpan>[];
    for (final token in _tokenize(text)) {
      final isHighlighted =
          settings.wordHighlight &&
          highlightStart >= 0 &&
          token.end > highlightStart &&
          token.start < highlightEnd;
      final wordStyle = isHighlighted
          ? merged.copyWith(
              background: ui.Paint()..color = highlightColor,
              fontWeight: FontWeight.w600,
            )
          : merged;
      if (colorSyllables && !token.space) {
        final vowels = RegExp(
          r'[aeiouy]+',
          caseSensitive: false,
        ).allMatches(token.text).toList();
        var start = 0;
        for (var i = 0; i < vowels.length; i++) {
          final end = i + 1 < vowels.length
              ? (vowels[i].end + vowels[i + 1].start) ~/ 2
              : token.text.length;
          spans.add(
            TextSpan(
              text: token.text.substring(start, end),
              style: wordStyle.copyWith(
                color: [
                  const Color(0xFFB23A48),
                  const Color(0xFF276FBF),
                  const Color(0xFF218C63),
                ][i % 3],
              ),
            ),
          );
          start = end;
        }
        if (vowels.isEmpty)
          spans.add(TextSpan(text: token.text, style: wordStyle));
      } else {
        spans.add(TextSpan(text: token.text, style: wordStyle));
      }
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: maxLines,
      overflow: overflow,
      strutStyle: StrutStyle(
        fontFamily: merged.fontFamily,
        fontSize: merged.fontSize,
        height: settings.lineHeight,
        forceStrutHeight: true,
      ),
      semanticsLabel: text,
    );
  }

  static List<_Token> _tokenize(String text) {
    final tokens = <_Token>[];
    for (final match in RegExp(r'\S+|\s+').allMatches(text)) {
      final start = match.start;
      final end = match.end;
      final isSpace = text[start].trim().isEmpty;
      tokens.add(_Token(text.substring(start, end), start, end, isSpace));
    }
    return tokens;
  }
}

/// The same preference-aware style for editable fields.
TextStyle editableStyle(A11ySettings settings, Color color) =>
    ReadableText.baseStyle(settings).copyWith(color: color);
