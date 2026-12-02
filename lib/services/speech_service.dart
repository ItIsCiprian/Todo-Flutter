import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// One place for voice capture and read-aloud. The app keeps working without
/// either feature: callers check [canListen] / [canSpeak] before showing UI.
class SpeechService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttReady = false;
  bool _ttsReady = false;
  String _status = '';
  String? _error;

  final ValueNotifier<String> transcript = ValueNotifier<String>('');
  final ValueNotifier<bool> listening = ValueNotifier<bool>(false);
  final ValueNotifier<int> spokenStart = ValueNotifier<int>(-1);
  final ValueNotifier<int> spokenEnd = ValueNotifier<int>(-1);
  final ValueNotifier<bool> speaking = ValueNotifier<bool>(false);

  String get status => _status;
  String? get error => _error;
  bool get canListen => _sttReady;
  bool get canSpeak => _ttsReady;

  Future<void> init() async {
    await _initStt();
    await _initTts();
  }

  Future<void> _initStt() async {
    try {
      _sttReady = await _stt.initialize(
        onStatus: (status) {
          _status = status;
          if (status == 'listening' || status == 'recognizing') {
            listening.value = true;
          } else if (status == 'done' || status == 'notListening') {
            listening.value = false;
          }
        },
        onError: (error) {
          _error = error.errorMsg;
          listening.value = false;
        },
      );
    } catch (_) {
      // Desktop and browser builds may not provide speech recognition.
      _sttReady = false;
    }
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      _tts.setStartHandler(() => speaking.value = true);
      _tts.setCompletionHandler(() {
        speaking.value = false;
        spokenStart.value = -1;
        spokenEnd.value = -1;
      });
      _tts.setCancelHandler(() {
        speaking.value = false;
        spokenStart.value = -1;
        spokenEnd.value = -1;
      });
      _tts.setProgressHandler((text, start, end, word) {
        spokenStart.value = start;
        spokenEnd.value = end;
      });
      _ttsReady = true;
    } catch (_) {
      _ttsReady = false;
    }
  }

  Future<void> startListening({double rate = 0.9}) async {
    if (!_sttReady) return;
    _error = null;
    transcript.value = '';
    await _stt.listen(
      onResult: (SpeechRecognitionResult result) {
        transcript.value = result.recognizedWords;
      },
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: true,
        autoPunctuation: true,
      ),
    );
    listening.value = true;
  }

  Future<String> stopListening() async {
    if (_stt.isListening) await _stt.stop();
    listening.value = false;
    return transcript.value.trim();
  }

  Future<void> cancelListening() async {
    if (_stt.isListening) await _stt.cancel();
    listening.value = false;
  }

  Future<void> speak(String text, {double rate = 0.9}) async {
    if (!_ttsReady || text.trim().isEmpty) return;
    await stopSpeaking();
    await _tts.setSpeechRate(rate.clamp(0.3, 2.0));
    await _tts.speak(text);
  }

  Future<void> stopSpeaking() async {
    if (!_ttsReady) return;
    await _tts.stop();
    speaking.value = false;
    spokenStart.value = -1;
    spokenEnd.value = -1;
  }

  /// For "playback at adjustable speeds": reads text at a chosen rate and
  /// reports progress so words can be highlighted while they are spoken.
  Future<void> playAtSpeed(String text, double rate) => speak(text, rate: rate);

  void dispose() {
    _stt.cancel();
    _tts.stop();
    transcript.dispose();
    listening.dispose();
    spokenStart.dispose();
    spokenEnd.dispose();
    speaking.dispose();
  }
}
