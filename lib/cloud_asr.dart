import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'secrets.dart';

class CloudAsr {
  static const _apiKey = Secrets.groqKey;

  static bool get _enabled => _apiKey.isNotEmpty;

  static Future<String?> transcribe(File wav) async {
    if (!_enabled) return null;
    try {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.groq.com/openai/v1/audio/transcriptions'),
      );
      req.headers['Authorization'] = 'Bearer $_apiKey';
      req.fields['model'] = 'whisper-large-v3-turbo';
      req.fields['language'] = 'ar';
      req.fields['response_format'] = 'json';
      req.files.add(await http.MultipartFile.fromPath('file', wav.path));
      final streamed = await req.send().timeout(const Duration(seconds: 25));
      if (streamed.statusCode != 200) {
        debugPrint('CloudASR: status ${streamed.statusCode}');
        return null;
      }
      final body = await streamed.stream.bytesToString();
      final text = (jsonDecode(body)['text'] as String?)?.trim() ?? '';
      debugPrint('CloudASR: "$text"');
      return text.isEmpty ? null : text;
    } catch (e) {
      debugPrint('CloudASR: error $e');
      return null;
    }
  }
}
