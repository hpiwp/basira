import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'act.dart';
import 'asr.dart';
import 'gemini.dart';
import 'reminders.dart';
import 'speaker.dart';
import 'store.dart';
import 'vision.dart';

class Voice {
  static final SpeechToText _stt = SpeechToText();
  static bool _ready = false;

  static String fixDigits(String s) => s.replaceAllMapped(
      RegExp('[٠-٩]'),
      (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m.group(0)!)}');

  static String norm(String s) {
    var text = fixDigits(s);
    text = text.replaceAllMapped(RegExp(r'(\d{1,2}):00\b'), (m) => '${m[1]} ');
    text = text.replaceAllMapped(RegExp(r'(\d{1,2}):(\d{2})'), (m) => '${m[1]} و ${m[2]} دقيقة ');
    text = text
        .replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '')
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(RegExp(r'[^\u0621-\u064A\u0671-\u06D3\u06FA-\u06FFa-zA-Z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return text;
  }

  static String cleanWord(String w) =>
      w.replaceAll(RegExp(r'[^\u0621-\u064A\u0671-\u06D3\u06FA-\u06FFa-zA-Z0-9]'), '');

  static String _stripAl(String s) => s.startsWith('ال') ? s.substring(2) : s;

  static Future<String?> listenOnce() async {
    try {
      if (!await Permission.microphone.isGranted) {
        final status = await Permission.microphone.request();
        if (!status.isGranted) {
          await Speaker.I.say('أحتاج إذن الميكروفون للاستماع');
          return null;
        }
      }

      String? sttError;
      if (!_ready) {
        _ready = await _stt.initialize(
          onError: (e) {
            debugPrint('STT onError: ${e.errorMsg}');
            sttError = e.errorMsg;
          },
          onStatus: (s) => debugPrint('STT onStatus: $s'),
        );
      }

      if (_ready) {
        String? localeId;
        try {
          final locs = await _stt.locales();
          for (final l in locs) {
            final id = l.localeId.toLowerCase();
            if (id.startsWith('ar') || id.contains('_ar') || id.startsWith('arb')) {
              localeId = l.localeId;
              break;
            }
          }
        } catch (_) {}

        final targetLocale = localeId ?? 'ar-SA';
        final done = Completer<String>();
        var last = '';

        try {
          await _stt.listen(
            localeId: targetLocale,
            listenFor: const Duration(seconds: 15),
            pauseFor: const Duration(seconds: 4),
            partialResults: true,
            onResult: (r) {
              last = r.recognizedWords;
              if (r.finalResult && !done.isCompleted) done.complete(last);
            },
          );

          final result = await Future.any<String>([
            done.future,
            Future<String>.delayed(const Duration(seconds: 15), () => last),
          ]);
          await _stt.stop();

          if (result.trim().isNotEmpty) {
            return result.trim();
          }
        } catch (e) {
          debugPrint('STT listen error: $e');
        }

        return await Asr.listenOnce();
      }

      return await Asr.listenOnce();
    } catch (_) {
      return null;
    }
  }

  static const _digitWords = <String, int>{
    'صفر': 0, 'واحد': 1, 'وحده': 1, 'احد': 1,
    'اثنين': 2, 'اثنان': 2, 'تنين': 2, 'ثنين': 2,
    'تلاته': 3, 'ثلاثه': 3, 'اربعه': 4, 'اربع': 4,
    'خمسه': 5, 'خمس': 5, 'سته': 6, 'ست': 6,
    'سبعه': 7, 'سبع': 7, 'تمانيه': 8, 'ثمانيه': 8,
    'تمنيه': 8, 'تسعه': 9, 'تسع': 9,
    'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4,
    'five': 5, 'six': 6, 'seven': 7, 'eight': 8, 'nine': 9,
  };
  static const _numFillers = {
    'رقم', 'رقمه', 'تليفون', 'تلفون', 'موبايل', 'جوال', 'هاتف',
    'اضيف', 'ضيف', 'سجل', 'رقامي', 'رقمك',
  };
  static const _digitSpeak = [
    'صفر', 'واحد', 'تنين', 'تلاته', 'اربعه', 'خمسه', 'سته', 'سبعه', 'تمانيه', 'تسعه'
  ];

  static String parseDigits(String raw) {
    final buf = StringBuffer();
    for (final w in norm(raw).split(' ')) {
      if (w.isEmpty || _numFillers.contains(w)) continue;
      if (RegExp(r'^\d+$').hasMatch(w)) {
        buf.write(w);
      } else if (_digitWords.containsKey(w)) {
        buf.write(_digitWords[w]);
      }
    }
    return buf.toString();
  }

  static String _speakDigits(String d) =>
      d.split('').map((c) => _digitSpeak[int.tryParse(c) ?? 0]).join(' ');

  static Future<void> addContactByVoice() async {
    await Speaker.I.say('شو اسم صاحب الرقم؟');
    var name = (await listenOnce() ?? '').trim();
    name = name.replaceAll(RegExp(r'^(اسم|اسمو|اسمها|باسم)\s*'), '').trim();
    if (name.isEmpty) {
      await Speaker.I.say('ما سمعت الاسم. جرّب مرة ثانية');
      return;
    }

    String? digits;
    for (var attempt = 0; attempt < 2; attempt++) {
      await Speaker.I.say(attempt == 0
          ? 'تم تسجيل الاسم $name. شو رقمه؟ قل الأرقام واحد ورا الثاني'
          : 'ما فهمت الرقم. قل الأرقام مرة ثانية');
      final d = parseDigits(await listenOnce() ?? '');
      if (d.length >= 6) {
        digits = d.length > 15 ? d.substring(0, 15) : d;
        break;
      }
    }
    if (digits == null) {
      await Speaker.I.say('ما قدرت أسجل الرقم. ما حفظت شي');
      return;
    }

    await Speaker.I.say('الرقم المسجل: ${_speakDigits(digits)}. إذا صح قول نعم');
    final conf = norm(await listenOnce() ?? '');
    const yesWords = {
      'نعم', 'ايه', 'ايوه', 'اي', 'اه', 'صح', 'صحيح', 'تمام', 'اكيد',
      'زين', 'ماشي', 'اوكي', 'ok', 'yes', 'قبول', 'يلا', 'يالله',
      'جميل', 'ممتاز', 'حلو', 'منيح', 'تماما',
    };
    if (!conf.split(' ').any(yesWords.contains)) {
      final retry = parseDigits(conf);
      if (retry.length >= 6) {
        digits = retry.length > 15 ? retry.substring(0, 15) : retry;
      } else {
        await Speaker.I.say('ما سمعت تأكيد. ما حفظت شي');
        return;
      }
    }

    final list = Store.contacts;
    list.add({'name': name, 'number': digits, 'fav': false});
    await Store.saveContacts(list);
    await Speaker.I.say('تم حفظ $name برقمه');
  }

  static Future<void> askAi() async {
    if (!Gemini.ready) {
      await Speaker.I.say('المساعد الذكي غير مفعّل بعد. المفروض يفعّل قريباً');
      return;
    }
    await Speaker.I.say('اسأل سؤالك');
    final q = (await listenOnce() ?? '').trim();
    if (q.isEmpty) {
      await Speaker.I.say('ما سمعت السؤال');
      return;
    }
    await Speaker.I.say('ثواني عم أفكر');
    final a = await Gemini.ask(q);
    if (a == null || a.isEmpty) {
      await Speaker.I.say('ما قدرت أجاوب هلأ، جرّب مرة ثانية');
      return;
    }
    final spoken = a.length > 600 ? '${a.substring(0, 600)}...' : a;
    await Speaker.I.say(spoken);
  }

  static const _verbs = ['حطيت', 'وضعت', 'خبيت', 'تركت', 'حطيتها', 'سجلت', 'حطيت', 'خليت'];
  static const _fillers = ['انا', 'بدي', 'ابي', 'اريد', 'لو', 'سمحت', 'ممكن', 'تكرم', 'يا', 'هلا', 'مرحبا', 'بصيره', 'بصير'];
  static const _preps = ['في', 'علي', 'على', 'تحت', 'جوا', 'داخل', 'فوق', 'عند', 'ورا', 'جنب', 'قدام', 'قدام'];

  static Future<void> addItem(String item, String place) async {
    final list = Store.items;
    list.add({'item': item, 'place': place, 'at': DateTime.now().toIso8601String()});
    await Store.saveItems(list);
  }

  static Future<void> saveItem(String raw) async {
    final words = raw
        .trim()
        .split(RegExp(r'\s+'))
        .map(cleanWord)
        .where((w) => w.isNotEmpty)
        .toList();
    while (words.isNotEmpty &&
        (_verbs.contains(norm(words.first)) || _fillers.contains(norm(words.first)))) {
      words.removeAt(0);
    }
    if (words.isEmpty) {
      await Speaker.I.say('ما فهمت. قول مثلاً: حطيت المفاتيح في الدرج');
      return;
    }
    final idx = words.indexWhere((w) => _preps.contains(norm(w)));
    String item;
    String place;
    if (idx > 0) {
      item = words.sublist(0, idx).join(' ');
      place = words.sublist(idx).join(' ');
    } else {
      item = words.join(' ');
      place = '';
    }
    await addItem(item, place);
    await Speaker.I.say(place.isEmpty ? 'تمام، حفظت: $item' : 'تمام، حفظت: $item $place');
  }

  static const _qStop = {
    'وين', 'اين', 'مكان', 'مكاني', 'هو', 'هي', 'في', 'من', 'عن', 'شو', 'ايش', 'شنو',
    'قديش', 'عندي', 'عندك', 'بكرا', 'اليوم', 'هلق', 'هلا', 'تمام', 'طيب',
  };

  static Future<void> findItem(String raw) async {
    final q = norm(raw).replaceFirst(RegExp(r'^(وين|اين)\s*'), '').replaceAll('مكان', ' ').trim();
    final qTokens = q
        .split(' ')
        .where((w) => w.length >= 2 && !_qStop.contains(w))
        .toList();
    if (qTokens.isEmpty) {
      await Speaker.I.say('عن أي غرض تسأل؟');
      return;
    }
    String? bestItem;
    String? bestPlace;
    var bestScore = 0;
    for (final it in Store.items) {
      final name = norm(it['item'] as String);
      final tokens = name.split(' ').where((w) => w.isNotEmpty).toList();
      var score = 0;
      for (final qt in qTokens) {
        for (final t in tokens) {
          final match = t == qt ||
              (t.length >= 3 && qt.startsWith(t)) ||
              (qt.length >= 3 && t.startsWith(qt));
          if (match) {
            score++;
            break;
          }
        }
      }
      final flat = _stripAl(name);
      if (flat.isNotEmpty && (flat.contains(q) || q.contains(flat))) score += 10;
      if (score > bestScore) {
        bestScore = score;
        bestItem = it['item'] as String;
        bestPlace = it['place'] as String;
      }
    }
    if (bestScore > 0) {
      final place = bestPlace ?? '';
      await Speaker.I.say(place.isEmpty ? (bestItem ?? '') : '$bestItem $place');
      return;
    }
    await Speaker.I.say('ما لقيت شي محفوظ عن ${qTokens.join(' ')}');
  }

  static Future<void> addReminderFromSpeech(String raw, {bool isInteractivePrompt = false}) async {
    String input = raw.trim();

    if (isInteractivePrompt || input.isEmpty) {
      await Speaker.I.say('تفضل، شو التذكير وبأي ساعة؟ قول مثلاً: فكرني بالدواء الساعة 8 المسا أو بعد ربع ساعة');
      final spoken = await listenOnce();
      input = (spoken ?? '').trim();
      if (input.isEmpty) {
        if (spoken != null) await Speaker.I.say('ما سمعت شي');
        return;
      }
    }

    final parsed = ReminderParser.parse(input);
    if (parsed != null) {
      await Reminder.add(parsed.label, parsed.hour, parsed.minute);
      final hh = parsed.hour % 12 == 0 ? 12 : parsed.hour % 12;
      final period = parsed.hour < 12 ? 'صباحاً' : 'مساءً';
      final mm = parsed.minute.toString().padLeft(2, '0');
      if (parsed.isRelative && parsed.relativeMinutes != null) {
        await Speaker.I.say(
            'تم حفظ التذكير: ${parsed.label} بعد ${parsed.relativeMinutes} دقيقة، الساعة $hh:$mm $period');
      } else {
        await Speaker.I.say('تم حفظ التذكير: ${parsed.label} الساعة $hh:$mm $period');
      }
      return;
    }

    final possibleLabel = ReminderParser.extractLabelOnly(input);
    if (possibleLabel.isNotEmpty && possibleLabel != 'تذكير') {
      await Speaker.I.say('أي ساعة بدك نبهك على $possibleLabel؟');
    } else {
      await Speaker.I.say('تفضل، شو التذكير وبأي ساعة؟ قول مثلاً: فكرني بالدواء الساعة 8 المسا');
    }

    final followUpSpoken = await listenOnce();
    final followUp = (followUpSpoken ?? '').trim();
    if (followUp.isEmpty) {
      if (followUpSpoken != null) await Speaker.I.say('ما سمعت الوقت');
      return;
    }

    final followUpParsed = ReminderParser.parse(followUp);
    if (followUpParsed != null) {
      final finalLabel = (followUpParsed.label != 'تذكير')
          ? followUpParsed.label
          : (possibleLabel.isNotEmpty ? possibleLabel : 'تذكير');
      await Reminder.add(finalLabel, followUpParsed.hour, followUpParsed.minute);
      final hh = followUpParsed.hour % 12 == 0 ? 12 : followUpParsed.hour % 12;
      final period = followUpParsed.hour < 12 ? 'صباحاً' : 'مساءً';
      final mm = followUpParsed.minute.toString().padLeft(2, '0');
      if (followUpParsed.isRelative && followUpParsed.relativeMinutes != null) {
        await Speaker.I.say(
            'تم حفظ التذكير: $finalLabel بعد ${followUpParsed.relativeMinutes} دقيقة، الساعة $hh:$mm $period');
      } else {
        await Speaker.I.say('تم حفظ التذكير: $finalLabel الساعة $hh:$mm $period');
      }
      return;
    }

    await Speaker.I.say('ما قدرت أحدد الوقت. حاول مرة ثانية');
  }

  static Future<void> handle(String raw) async {
    final t = norm(raw);
    bool has(List<String> keys) => keys.any((k) => t.contains(k));

    final nWords = t.split(' ').where((w) => w.isNotEmpty).toList();
    final wantsReminder = nWords.any((w) =>
        w == 'فكرني' || w == 'ذكرني' || w == 'فكر' || w == 'ذكر' ||
        w.startsWith('فكرني') || w.startsWith('ذكرني') ||
        w == 'تذكير' || w == 'تذكيرات' || w == 'نبهني' || w == 'صحيني' ||
        w == 'منبه' || w == 'تنبيه' || w.startsWith('نبه') || w.startsWith('صحي')) ||
        has(['ضيف تذكير', 'اضف تذكير', 'حط تذكير', 'سجل تذكير', 'اعمل تذكير', 'سوي تذكير', 'بدي تذكير', 'تذكير جديد']);

    if (wantsReminder) {
      await addReminderFromSpeech(raw);
    } else if (_verbs.any((v) => t.startsWith(v))) {
      await saveItem(raw);
    } else if (has(['نجده', 'مساعده', 'ساعدوني', 'انقذوني'])) {
      await Act.sos();
    } else if (has(['وين انا', 'موقعي', 'وين اكون', 'اين انا'])) {
      await Act.whereAmI();
    } else if (t.startsWith('وين') || t.startsWith('اين')) {
      await findItem(raw);
    } else if (has(['اقرا', 'قراءه'])) {
      await Vision.readText();
    } else if (has(['قدامي', 'امامي', 'حولي', 'شو في'])) {
      await Vision.describe();
    } else if (has(['لون'])) {
      await Vision.colorOfClothes();
    } else if (has(['فئه', 'ورقه', 'نقود', 'فلوس', 'مصاري'])) {
      await Vision.recognizeMoney();
    } else if (has(['كشاف', 'فلاش', 'ضوء', 'نور'])) {
      await Act.torch();
    } else if (has(['اسال', 'اسأل', 'مساعد', 'جاوبني', 'جاوب', 'سوالي', 'سؤال'])) {
      await askAi();
    } else if (has(['ضيف رقم', 'اضف رقم', 'سجل رقم', 'رقم جديد', 'ضيف جهة', 'اضف جهه', 'سجل جهه'])) {
      await addContactByVoice();
    } else if (has(['اتصل', 'كلم'])) {
      await Act.callFavorite();
    } else if (has(['بطاريه', 'شحن'])) {
      await Act.battery();
    } else if (has(['ساعه', 'وقت'])) {
      await Act.time();
    } else if (has(['تاريخ', 'يوم'])) {
      await Act.date();
    } else {
      await Speaker.I.say('ما فهمت. جرّب: كم الساعة، اقرأ لي، شو قدامي، شو لون لبسي، فئة الورقة، وين المفاتيح، ضيف رقم، أو فكرني بالدواء');
    }
  }
}

class _RelResult {
  final int hour;
  final int minute;
  final int totalMinutes;
  final Set<int> consumedIndices;

  _RelResult(this.hour, this.minute, this.totalMinutes, this.consumedIndices);
}

class ParsedReminder {
  final String label;
  final int hour;
  final int minute;
  final bool isRelative;
  final int? relativeMinutes;

  ParsedReminder({
    required this.label,
    required this.hour,
    required this.minute,
    this.isRelative = false,
    this.relativeMinutes,
  });
}

class ReminderParser {
  static const _numWords = <String, int>{
   
    'واحد': 1, 'وحده': 1, 'واحده': 1, 'احد': 1, 'اول': 1, 'الاولى': 1, 'الاول': 1, 'الواحدة': 1, 'الواحده': 1,
    'تنتين': 2, 'التنتين': 2, 'ثنتين': 2, 'الثنتين': 2, 'اثنتين': 2, 'الاثنتين': 2,
    'اثنين': 2, 'الاثنين': 2, 'اتنين': 2, 'الاتنين': 2, 'ثنين': 2, 'اثنان': 2, 'ثنان': 2, 'هنتين': 2,
    'تلاته': 3, 'ثلاثه': 3, 'تلات': 3, 'ثلاث': 3, 'التالتة': 3, 'التالته': 3, 'الثالثة': 3, 'الثالثه': 3,
    'اربعه': 4, 'اربع': 4, 'الرابعة': 4, 'الرابعه': 4,
    'خمسه': 5, 'خمس': 5, 'الخامسة': 5, 'الخامسه': 5,
    'سته': 6, 'ست': 6, 'السادسة': 6, 'السادسه': 6,
    'سبعه': 7, 'سبع': 7, 'السابعة': 7, 'السابعه': 7,
    'تمانيه': 8, 'ثمانيه': 8, 'تمنيه': 8, 'تمان': 8, 'تمن': 8, 'ثمان': 8, 'الثامنة': 8, 'الثامنه': 8,
    'تسعه': 9, 'تسع': 9, 'التاسعة': 9, 'التاسعه': 9,
    'عشره': 10, 'عشر': 10, 'العاشرة': 10, 'العاشره': 10,
    'حداعش': 11, 'احداعش': 11, 'دعش': 11, 'احدعش': 11, 'حداشر': 11, 'احداشر': 11, 'احدعشر': 11, 'احدعشره': 11,
    'طناعش': 12, 'طنعش': 12, 'اطناعش': 12, 'اطنعش': 12, 'اثناعش': 12, 'اثنعش': 12, 'تناعش': 12, 'تنعش': 12, 'اتناعش': 12, 'اتنعش': 12, 'اثنا عشر': 12, 'اثني عشر': 12, 'اثنعشر': 12, 'اتناشر': 12,
    'تلاتعش': 13, 'ثلاثطعش': 13, 'اربعتعش': 14, 'خمسطعش': 15, 'ستعش': 16, 'سبعتعش': 17, 'تمنتعش': 18, 'تسعتعش': 19,
    'عشرين': 20, 'واحد وعشرين': 21, 'تنين وعشرين': 22, 'اثنين وعشرين': 22, 'تلاته وعشرين': 23, 'ثلاثة وعشرين': 23,
  };

  static const _hourTriggers = {
    'ساعه', 'الساعه', 'عالساعه', 'بالساعه', 'عساعه',
    'ساعة', 'الساعة', 'عالساعة', 'بالساعة', 'عساعة',
  };

  static int? toInt(String tok) {
    if (RegExp(r'^[0-9]+$').hasMatch(tok)) return int.tryParse(tok);
    return _numWords[tok];
  }

  static ParsedReminder? parse(String raw, {DateTime? now}) {
    now ??= DateTime.now();
    final n = Voice.norm(raw);
    final tokens = n.split(' ').where((w) => w.isNotEmpty).toList();
    if (tokens.isEmpty) return null;

    final rel = _checkRelative(tokens, now);
    if (rel != null) {
      final label = _extractLabel(tokens, rel.consumedIndices);
      return ParsedReminder(
        label: label,
        hour: rel.hour,
        minute: rel.minute,
        isRelative: true,
        relativeMinutes: rel.totalMinutes,
      );
    }

    return _checkAbsolute(tokens, now);
  }

  static String extractLabelOnly(String raw) {
    final n = Voice.norm(raw);
    final tokens = n.split(' ').where((w) => w.isNotEmpty).toList();
    return _extractLabel(tokens, {});
  }

  static _RelResult? _checkRelative(List<String> tokens, DateTime now) {
    final idx = tokens.indexOf('بعد');
    if (idx < 0 || idx >= tokens.length - 1) return null;

    final consumed = <int>{idx};
    int? minutes;

    if (idx + 1 < tokens.length && (tokens[idx + 1] == 'نص' || tokens[idx + 1] == 'نصف')) {
      consumed.add(idx + 1);
      if (idx + 2 < tokens.length && (tokens[idx + 2] == 'ساعه' || tokens[idx + 2] == 'ساعة')) {
        consumed.add(idx + 2);
      }
      minutes = 30;
    } else if (idx + 1 < tokens.length && tokens[idx + 1] == 'ربع') {
      consumed.add(idx + 1);
      if (idx + 2 < tokens.length && (tokens[idx + 2] == 'ساعه' || tokens[idx + 2] == 'ساعة')) {
        consumed.add(idx + 2);
      }
      minutes = 15;
    } else if (idx + 1 < tokens.length && tokens[idx + 1] == 'ثلث') {
      consumed.add(idx + 1);
      if (idx + 2 < tokens.length && (tokens[idx + 2] == 'ساعه' || tokens[idx + 2] == 'ساعة')) {
        consumed.add(idx + 2);
      }
      minutes = 20;
    } else if (idx + 1 < tokens.length && (tokens[idx + 1] == 'ساعه' || tokens[idx + 1] == 'ساعة')) {
      consumed.add(idx + 1);
      minutes = 60;
    } else if (idx + 1 < tokens.length && (tokens[idx + 1] == 'ساعتين' || tokens[idx + 1] == 'ساعتان')) {
      consumed.add(idx + 1);
      minutes = 120;
    } else if (idx + 1 < tokens.length && (tokens[idx + 1] == 'دقيقه' || tokens[idx + 1] == 'دقيقة')) {
      consumed.add(idx + 1);
      minutes = 1;
    } else if (idx + 1 < tokens.length && (tokens[idx + 1] == 'دقيقتين' || tokens[idx + 1] == 'دقيقتان')) {
      consumed.add(idx + 1);
      minutes = 2;
    } else {
      final val = toInt(tokens[idx + 1]);
      if (val != null) {
        consumed.add(idx + 1);
        if (idx + 2 < tokens.length) {
          final unit = tokens[idx + 2];
          if (['دقيقه', 'دقيقة', 'دقايق', 'دقائق'].contains(unit)) {
            consumed.add(idx + 2);
            minutes = val;
          } else if (['ساعه', 'ساعة', 'ساعات'].contains(unit)) {
            consumed.add(idx + 2);
            minutes = val * 60;
          } else {
            minutes = val;
          }
        } else {
          minutes = val;
        }
      }
    }

    if (minutes == null) return null;
    final target = now.add(Duration(minutes: minutes));
    return _RelResult(target.hour, target.minute, minutes, consumed);
  }

  static ParsedReminder? _checkAbsolute(List<String> tokens, DateTime now) {
    int? hour;
    int hourIdx = -1;
    final consumed = <int>{};

    for (var i = 0; i < tokens.length - 1; i++) {
      if (_hourTriggers.contains(tokens[i])) {
        if (i + 2 < tokens.length && tokens[i + 1] == 'احد' && tokens[i + 2] == 'عشر') {
          hour = 11;
          hourIdx = i;
          consumed.addAll([i, i + 1, i + 2]);
          break;
        }
        if (i + 2 < tokens.length && ['اثنا', 'اثني', 'اثنين', 'اتنين'].contains(tokens[i + 1]) && tokens[i + 2] == 'عشر') {
          hour = 12;
          hourIdx = i;
          consumed.addAll([i, i + 1, i + 2]);
          break;
        }
        final h = toInt(tokens[i + 1]);
        if (h != null && h >= 1 && h <= 24) {
          hour = h;
          hourIdx = i;
          consumed.addAll([i, i + 1]);
          break;
        }
      }
    }

    if (hour == null) {
      for (var i = tokens.length - 1; i >= 0; i--) {
        if (i > 0 && tokens[i - 1] == 'بعد') continue;
        final v = toInt(tokens[i]);
        if (v != null && v >= 1 && v <= 24) {
          hour = v;
          hourIdx = i;
          consumed.add(i);
          if (i > 0 && _hourTriggers.contains(tokens[i - 1])) {
            consumed.add(i - 1);
          }
          break;
        }
      }
    }

    if (hour == null || hour < 0 || hour > 24) return null;
    if (hour == 24) hour = 0;

    var pm = false;
    var am = false;
    for (var i = 0; i < tokens.length; i++) {
      final w = tokens[i];
      if (['ظهر', 'الظهر', 'ضهر', 'الضهر', 'عصر', 'العصر', 'مغرب', 'المغرب',
           'مسا', 'المسا', 'مساء', 'المساء', 'مساءا', 'ليل', 'الليل', 'بالليل',
           'عشا', 'العشا', 'عشاء', 'العشاء'].contains(w)) {
        pm = true;
        if (i > 0 && (tokens[i - 1] == 'صلاة' || tokens[i - 1] == 'صلاه')) {
        } else {
          consumed.add(i);
        }
      } else if (['صبح', 'الصبح', 'صباح', 'الصباح', 'صباحا', 'فجر', 'الفجر', 'ضحي', 'الضحي'].contains(w)) {
        am = true;
        if (i > 0 && (tokens[i - 1] == 'صلاة' || tokens[i - 1] == 'صلاه')) {
        } else {
          consumed.add(i);
        }
      }
    }

    var minute = 0;
    if (_hasPair(tokens, 'الا', 'ربع') || tokens.contains('الاربع')) {
      minute = 45;
      if (hour > 1) {
        hour--;
      } else {
        hour = 12;
      }
      _consumeTokens(tokens, consumed, ['الا', 'ربع', 'الاربع']);
    } else if (_hasPair(tokens, 'الا', 'ثلث')) {
      minute = 40;
      if (hour > 1) {
        hour--;
      } else {
        hour = 12;
      }
      _consumeTokens(tokens, consumed, ['الا', 'ثلث']);
    } else if (_hasPair(tokens, 'الا', 'عشره') || _hasPair(tokens, 'الا', 'عشر')) {
      minute = 50;
      if (hour > 1) {
        hour--;
      } else {
        hour = 12;
      }
      _consumeTokens(tokens, consumed, ['الا', 'عشره', 'عشر', 'دقايق', 'دقائق']);
    } else if (_hasPair(tokens, 'الا', 'خمسه') || _hasPair(tokens, 'الا', 'خمس')) {
      minute = 55;
      if (hour > 1) {
        hour--;
      } else {
        hour = 12;
      }
      _consumeTokens(tokens, consumed, ['الا', 'خمسه', 'خمس', 'دقايق', 'دقائق']);
    } else if (_hasSequence(tokens, ['ونص', 'وخمسه']) || _hasSequence(tokens, ['نص', 'وخمسه'])) {
      minute = 35;
      _consumeTokens(tokens, consumed, ['ونص', 'نص', 'وخمسه', 'خمسه']);
    } else if (_hasSequence(tokens, ['ونص', 'الا', 'خمسه']) || _hasSequence(tokens, ['نص', 'الا', 'خمسه'])) {
      minute = 25;
      _consumeTokens(tokens, consumed, ['ونص', 'نص', 'الا', 'خمسه', 'خمس']);
    } else if (tokens.any((w) => ['ونص', 'والنص', 'ونصف', 'والنصف', 'نص', 'نصف'].contains(w))) {
      minute = 30;
      _consumeTokens(tokens, consumed, ['ونص', 'والنص', 'ونصف', 'والنصف', 'نص', 'نصف']);
    } else if (tokens.any((w) => ['وثلث', 'والثلث', 'ثلث'].contains(w))) {
      minute = 20;
      _consumeTokens(tokens, consumed, ['وثلث', 'والثلث', 'ثلث']);
    } else if (tokens.any((w) => ['وربع', 'والربع', 'ربع'].contains(w))) {
      minute = 15;
      _consumeTokens(tokens, consumed, ['وربع', 'والربع', 'ربع']);
    } else {
      for (var i = 0; i < tokens.length; i++) {
        if (i == hourIdx || i == hourIdx + 1) continue;
        final tok = tokens[i];
        if (tok.startsWith('و')) {
          final rest = tok.substring(1);
          final mVal = toInt(rest);
          if (mVal != null && mVal >= 1 && mVal <= 59) {
            minute = mVal;
            consumed.add(i);
            if (i + 1 < tokens.length && ['دقيقه', 'دقيقة', 'دقايق', 'دقائق'].contains(tokens[i + 1])) {
              consumed.add(i + 1);
            }
            break;
          }
        } else if (i > 0 && tokens[i - 1] == 'و') {
          final mVal = toInt(tok);
          if (mVal != null && mVal >= 1 && mVal <= 59) {
            minute = mVal;
            consumed.add(i - 1);
            consumed.add(i);
            if (i + 1 < tokens.length && ['دقيقه', 'دقيقة', 'دقايق', 'دقائق'].contains(tokens[i + 1])) {
              consumed.add(i + 1);
            }
            break;
          }
        }
      }
    }

    if (pm && hour < 12) hour += 12;
    if (am && hour == 12) hour = 0;
    if (!am && !pm && hour < 12) {
      if (now.hour >= 12 && now.hour < 22 && hour <= 6) {
        hour += 12;
      }
    }

    final label = _extractLabel(tokens, consumed);
    return ParsedReminder(label: label, hour: hour, minute: minute);
  }

  static bool _hasPair(List<String> tokens, String a, String b) {
    for (var i = 0; i < tokens.length - 1; i++) {
      if (tokens[i] == a && tokens[i + 1] == b) return true;
    }
    return false;
  }

  static bool _hasSequence(List<String> tokens, List<String> seq) {
    if (seq.isEmpty || tokens.length < seq.length) return false;
    for (var i = 0; i <= tokens.length - seq.length; i++) {
      var match = true;
      for (var j = 0; j < seq.length; j++) {
        if (tokens[i + j] != seq[j]) {
          match = false;
          break;
        }
      }
      if (match) return true;
    }
    return false;
  }

  static void _consumeTokens(List<String> tokens, Set<int> consumed, List<String> targets) {
    for (var i = 0; i < tokens.length; i++) {
      if (targets.contains(tokens[i])) consumed.add(i);
    }
  }

  static String _extractLabel(List<String> tokens, Set<int> consumed) {
    const skipWords = {
      'فكرني', 'ذكرني', 'نبهني', 'صحيني', 'فكر', 'ذكر', 'بفكرني', 'بذكرني', 'بنبهني',
      'تذكير', 'تذكيرات', 'تنبيه', 'منبه', 'ضيف', 'اضف', 'اضافة', 'اضافه',
      'حط', 'سجل', 'اعمل', 'ساوي', 'سوي', 'بدي', 'اريد', 'ابي', 'انا',
      'لو', 'سمحت', 'ممكن', 'تكرم', 'يا', 'هلا', 'مرحبا', 'بصيره', 'بصيرة', 'بصير',
      'ساعه', 'ساعة', 'الساعه', 'الساعة', 'عالساعه', 'عالساعة', 'بالساعه', 'بالساعة', 'عساعه',
      'ع', 'في', 'علي', 'على', 'ب', 'من', 'عن', 'الي', 'الى', 'ل', 'حق',
      'بكرا', 'باجر', 'اليوم', 'بعد', 'خلال', 'دقيقه', 'دقيقة',
    };

    final words = <String>[];
    for (var i = 0; i < tokens.length; i++) {
      if (consumed.contains(i)) continue;
      final w = tokens[i];
      if (skipWords.contains(w)) continue;
      String clean = w;
      if (clean.startsWith('بال') && clean.length > 4) {
        clean = 'ال${clean.substring(3)}';
      } else if (clean.startsWith('ب') && clean.length > 3 && !['بيت', 'باب', 'بنت', 'بحر', 'بلوزة', 'بنطلون'].contains(clean)) {
        clean = clean.substring(1);
      }
      words.add(clean);
    }
    return words.isEmpty ? 'تذكير' : words.join(' ');
  }
}
