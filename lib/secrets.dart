/// مفاتيح API — تُمرَّر وقت البناء عبر --dart-define
/// بدونها يعمل التطبيق كامل تقريباً (التعرف الصوتي المحلي أوفلاين يبقى شغال)
/// مثال:
///   flutter build apk --debug ^
///     --dart-define=GROQ_KEY=gsk_xxx ^
///     --dart-define=GEMINI_KEY=AIza_xxx
class Secrets {
  static const groqKey = String.fromEnvironment('GROQ_KEY');
  static const geminiKey = String.fromEnvironment('GEMINI_KEY');
}
