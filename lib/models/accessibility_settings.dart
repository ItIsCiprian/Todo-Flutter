import 'dart:convert';

/// Every reading/writing preference lives here so the whole app can follow
/// the person's needs instead of forcing one style on everyone.
class A11ySettings {
  String fontFamily; // 'OpenDyslexic' or 'System'
  double fontSize;
  double letterSpacing;
  double lineHeight;
  String background; // 'cream', 'softGray', 'dark', 'system'
  bool wordHighlight;
  double speechRate;
  bool cleanFillerWords;
  bool suggestTags;
  bool readOnTap;
  bool focusMode;
  bool showFormatting;
  bool highContrast;
  bool aiEnabled;
  String aiEndpoint;
  String aiModel;
  bool aiSmartCapture;
  bool aiAutoTags;

  A11ySettings({
    this.fontFamily = 'OpenDyslexic',
    this.fontSize = 18,
    this.letterSpacing = 0.6,
    this.lineHeight = 1.5,
    this.background = 'cream',
    this.wordHighlight = true,
    this.speechRate = 0.9,
    this.cleanFillerWords = true,
    this.suggestTags = true,
    this.readOnTap = false,
    this.focusMode = false,
    this.showFormatting = false,
    this.highContrast = false,
    this.aiEnabled = true,
    this.aiEndpoint = 'http://127.0.0.1:11434',
    this.aiModel = 'qwen3.8:27b',
    this.aiSmartCapture = true,
    this.aiAutoTags = true,
  });

  A11ySettings copy() => A11ySettings(
    fontFamily: fontFamily,
    fontSize: fontSize,
    letterSpacing: letterSpacing,
    lineHeight: lineHeight,
    background: background,
    wordHighlight: wordHighlight,
    speechRate: speechRate,
    cleanFillerWords: cleanFillerWords,
    suggestTags: suggestTags,
    readOnTap: readOnTap,
    focusMode: focusMode,
    showFormatting: showFormatting,
    highContrast: highContrast,
    aiEnabled: aiEnabled,
    aiEndpoint: aiEndpoint,
    aiModel: aiModel,
    aiSmartCapture: aiSmartCapture,
    aiAutoTags: aiAutoTags,
  );

  Map<String, dynamic> toJson() => {
    'fontFamily': fontFamily,
    'fontSize': fontSize,
    'letterSpacing': letterSpacing,
    'lineHeight': lineHeight,
    'background': background,
    'wordHighlight': wordHighlight,
    'speechRate': speechRate,
    'cleanFillerWords': cleanFillerWords,
    'suggestTags': suggestTags,
    'readOnTap': readOnTap,
    'focusMode': focusMode,
    'showFormatting': showFormatting,
    'highContrast': highContrast,
    'aiEnabled': aiEnabled,
    'aiEndpoint': aiEndpoint,
    'aiModel': aiModel,
    'aiSmartCapture': aiSmartCapture,
    'aiAutoTags': aiAutoTags,
  };

  factory A11ySettings.fromJson(Map<String, dynamic> json) => A11ySettings(
    fontFamily: json['fontFamily'] as String? ?? 'OpenDyslexic',
    fontSize: (json['fontSize'] as num?)?.toDouble() ?? 18,
    letterSpacing: (json['letterSpacing'] as num?)?.toDouble() ?? 0.6,
    lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.5,
    background: json['background'] as String? ?? 'cream',
    wordHighlight: json['wordHighlight'] as bool? ?? true,
    speechRate: (json['speechRate'] as num?)?.toDouble() ?? 0.9,
    cleanFillerWords: json['cleanFillerWords'] as bool? ?? true,
    suggestTags: json['suggestTags'] as bool? ?? true,
    readOnTap: json['readOnTap'] as bool? ?? false,
    focusMode: json['focusMode'] as bool? ?? false,
    showFormatting: json['showFormatting'] as bool? ?? false,
    highContrast: json['highContrast'] as bool? ?? false,
    aiEnabled: json['aiEnabled'] as bool? ?? true,
    aiEndpoint: json['aiEndpoint'] as String? ?? 'http://127.0.0.1:11434',
    aiModel: json['aiModel'] as String? ?? 'qwen3.8:27b',
    aiSmartCapture: json['aiSmartCapture'] as bool? ?? true,
    aiAutoTags: json['aiAutoTags'] as bool? ?? true,
  );

  static A11ySettings fromRaw(String raw) =>
      A11ySettings.fromJson(json.decode(raw) as Map<String, dynamic>);

  /// Resolves the named background to real colors.
  ({ColorPair colors, bool dark}) get palette {
    switch (background) {
      case 'cream':
        return (
          colors: ColorPair(
            background: 0xFFFBF4E6,
            surface: 0xFFFFFFFF,
            onBackground: highContrast ? 0xFF000000 : 0xFF3A3226,
            onSurface: highContrast ? 0xFF000000 : 0xFF2E2A24,
            muted: highContrast ? 0xFF202020 : 0xFF6B6153,
            accent: 0xFF9A5B34,
            border: 0xFFE4D8BE,
          ),
          dark: false,
        );
      case 'softGray':
        return (
          colors: ColorPair(
            background: 0xFFECEFF1,
            surface: 0xFFFFFFFF,
            onBackground: highContrast ? 0xFF000000 : 0xFF263238,
            onSurface: highContrast ? 0xFF000000 : 0xFF263238,
            muted: highContrast ? 0xFF202020 : 0xFF607D8B,
            accent: 0xFF3F6E8C,
            border: 0xFFCFD8DC,
          ),
          dark: false,
        );
      case 'dark':
        return (
          colors: ColorPair(
            background: 0xFF181926,
            surface: 0xFF24273A,
            onBackground: highContrast ? 0xFFFFFFFF : 0xFFCAD3F5,
            onSurface: highContrast ? 0xFFFFFFFF : 0xFFCAD3F5,
            muted: highContrast ? 0xFFF0F0F0 : 0xFFA5ADCB,
            accent: 0xFFC6A0F6,
            border: 0xFF494D64,
          ),
          dark: true,
        );
      default: // system
        return (
          colors: ColorPair(
            background: 0xFFFBF4E6,
            surface: 0xFFFFFFFF,
            onBackground: highContrast ? 0xFF000000 : 0xFF3A3226,
            onSurface: highContrast ? 0xFF000000 : 0xFF2E2A24,
            muted: highContrast ? 0xFF202020 : 0xFF6B6153,
            accent: 0xFF9A5B34,
            border: 0xFFE4D8BE,
          ),
          dark: false,
        );
    }
  }
}

/// Small immutable color bag, kept outside Flutter so the model file stays
/// easy to read. Convert with [ColorPair.asColors] in the UI layer.
class ColorPair {
  final int background;
  final int surface;
  final int onBackground;
  final int onSurface;
  final int muted;
  final int accent;
  final int border;

  const ColorPair({
    required this.background,
    required this.surface,
    required this.onBackground,
    required this.onSurface,
    required this.muted,
    required this.accent,
    required this.border,
  });
}
