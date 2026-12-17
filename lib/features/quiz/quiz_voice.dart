import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Word sounds for the Quiz (owner 2026-12-17): the phone's or browser's
/// own Mandarin voice, so nothing is downloaded or paid for. A device with
/// no Mandarin voice simply gets no speaker buttons and no listening
/// questions.
abstract class QuizVoice {
  /// True when the device has a Mandarin voice.
  Future<bool> ready();

  Future<void> say(String text);

  Future<void> stop();
}

/// Picks the Mandarin voice: mainland first, then Taiwan or Singapore;
/// never Cantonese (zh-HK, yue). Returns null when there is none.
@visibleForTesting
String? pickMandarin(Iterable<String> languages) {
  String? fallback;
  for (final raw in languages) {
    final tag = raw.toLowerCase().replaceAll('_', '-');
    if (tag == 'zh-cn' || tag.startsWith('zh-cn-') || tag == 'cmn-cn' || tag.startsWith('zh-hans')) {
      return raw;
    }
    final mandarin = (tag.startsWith('zh') || tag.startsWith('cmn')) &&
        !tag.contains('-hk') && !tag.contains('yue') && !tag.contains('-mo');
    if (mandarin) fallback ??= raw;
  }
  return fallback;
}

class DeviceQuizVoice implements QuizVoice {
  DeviceQuizVoice._();

  static final DeviceQuizVoice instance = DeviceQuizVoice._();

  final FlutterTts _tts = FlutterTts();
  Future<bool>? _ready;

  @override
  Future<bool> ready() => _ready ??= _setUp();

  Future<bool> _setUp() async {
    try {
      // Browsers load their voices a moment after the page; ask a few times.
      String? lang;
      for (var tryNo = 0; tryNo < 4 && lang == null; tryNo++) {
        if (tryNo > 0) await Future<void>.delayed(const Duration(milliseconds: 400));
        final list = await _tts.getLanguages.timeout(const Duration(seconds: 3));
        lang = pickMandarin([if (list is List) for (final l in list) '$l']);
      }
      if (lang == null) return false;
      await _tts.setLanguage(lang);
      await _tts.setSpeechRate(kIsWeb ? 0.8 : 0.42);
      await _tts.awaitSpeakCompletion(false);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> say(String text) async {
    if (text.trim().isEmpty || !await ready()) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      // A voice that fails once just stays quiet.
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
