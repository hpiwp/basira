import 'package:flutter_tts/flutter_tts.dart';
import 'store.dart';

class Speaker {
  Speaker._();
  static final Speaker I = Speaker._();
  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  Future<void> init() async {
    try {
      await _tts.setLanguage('ar');
      await _tts.setSpeechRate(Store.rate);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
      _ready = true;
    } catch (_) {}
  }

  Future<void> say(String text, {String lang = 'ar'}) async {
    try {
      if (!_ready) await init();
      await _tts.stop();
      await _tts.setLanguage(lang);
      await _tts.speak(text);
    } catch (_) {}
  }

  Future<void> setRate(double r) async {
    try {
      await _tts.setSpeechRate(r);
    } catch (_) {}
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
