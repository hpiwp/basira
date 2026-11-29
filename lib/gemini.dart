import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'secrets.dart';

class Gemini {
  static const apiKey = Secrets.geminiKey;
  static const model = 'gemini-3.6-flash';
  static const _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models';

  static bool get ready => apiKey.isNotEmpty;

  static Future<String?> _generate(List<Map<String, dynamic>> parts) async {
    if (!ready) return null;
    try {
      final res = await http
          .post(
            Uri.parse('$_endpoint/$model:generateContent?key=$apiKey'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {'parts': parts}
              ],
              'generationConfig': {'maxOutputTokens': 400, 'temperature': 0.4},
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(res.body);
      final list = j['candidates']?[0]?['content']?['parts'] as List?;
      final text = list
          ?.whereType<Map>()
          .map((p) => p['text'])
          .whereType<String>()
          .join('')
          .trim();
      return (text == null || text.isEmpty) ? null : text;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> describe(File image) async {
    try {
      var bytes = await image.readAsBytes();
      var mime = 'image/jpeg';
      try {
        var decoded = img.decodeImage(bytes);
        if (decoded != null) {
          decoded = img.copyResize(decoded, width: 1024);
          bytes = img.encodeJpg(decoded, quality: 80);
        }
      } catch (_) {}
      return await _generate([
        {
          'text': 'أنت مساعد شخص كفيف. صف المشهد أمامه بالعربية بجملتين '
              'قصيرتين فقط: شو في بالصورة، وأين وماذا يفعل. لا تذكر أي نص '
              'مكتوب إلا إذا كان مهماً. كن مفيداً ومباشراً.'
        },
        {
          'inline_data': {'mime_type': mime, 'data': base64Encode(bytes)}
        },
      ]);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> ask(String question) async {
    return await _generate([
      {
        'text': 'أنت مساعد شخص كفيف. أجب عن السؤال بالعربية بجمل قصيرة '
            'واضحة مناسبة للنطق الصوتي. لا تستخدم رموزاً أو تنسيقاً.'
      },
      {'text': question},
    ]);
  }
}
