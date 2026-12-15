import 'package:flutter_tts/flutter_tts.dart';

import 'sim_bridge.dart';

/// Spoken guidance in Arabic or English (specification 7.2).
class VoiceCoach {
  VoiceCoach(this.language);

  final String language;
  final FlutterTts _tts = FlutterTts();
  final Map<String, DateTime> _spoken = {};
  bool _available = true;

  Future<void> init() async {
    try {
      await _tts.setLanguage(language == 'ar' ? 'ar' : 'en-US');
      await _tts.setSpeechRate(0.5);
    } catch (_) {
      // Without a speech engine the on-screen messages remain.
      _available = false;
    }
  }

  Future<void> speak(SimEvent event) async {
    if (!_available || event.code == 'CHECKPOINT') return;
    final now = DateTime.now();
    final last = _spoken[event.code];
    if (last != null && now.difference(last) < const Duration(seconds: 5)) return;
    _spoken[event.code] = now;
    try {
      await _tts.stop();
      await _tts.speak(event.message(language));
    } catch (_) {
      _available = false;
    }
  }

  Future<void> dispose() async {
    try {
      await _tts.stop();
    } catch (_) {
      _available = false;
    }
  }
}
