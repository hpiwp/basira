import 'dart:io';
import 'dart:math';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:tesseract_ocr/ocr_engine_config.dart';
import 'package:tesseract_ocr/tesseract_ocr.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'gemini.dart';
import 'speaker.dart';

class Vision {
  static final ImagePicker _picker = ImagePicker();

  static Future<File?> _capture(String prompt) async {
    final st = await Permission.camera.request();
    if (!st.isGranted) {
      await Speaker.I.say('أحتاج إذن الكاميرا');
      return null;
    }
    await Speaker.I.say(prompt);
    final x = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 1600);
    if (x == null) {
      await Speaker.I.say('تم الإلغاء');
      return null;
    }
    return File(x.path);
  }

  static Future<String> _prepForOcr(File f) async {
    try {
      final bytes = await f.readAsBytes();
      var image = img.decodeImage(bytes);
      if (image == null) return f.path;
      image = img.copyResize(image, width: 2400);
      image = img.grayscale(image);
      image = img.normalize(image, min: 0, max: 255);
      final out = File('${f.path}_ocr.png');
      await out.writeAsBytes(img.encodePng(image));
      return out.path;
    } catch (_) {
      return f.path;
    }
  }

  static Future<void> readText() async {
    final f = await _capture('وجّه الكاميرا نحو النص ثم صوّر');
    if (f == null) return;
    await Speaker.I.say('جاري القراءة، انتظر شوي');
    try {
      final ocrPath = await _prepForOcr(f);
      final t = (await TesseractOcr.extractText(
        ocrPath,
        config: const OCRConfig(
          language: 'ara+eng',
          options: {'tessedit_pageseg_mode': '11'},
        ),
      ))
          .trim();
      if (t.isEmpty) {
        await Speaker.I.say('ما قدرت أقرأ أي نص. جرّب إضاءة أفضل وقرّب الكاميرا');
        return;
      }
      final hasArabic = RegExp(r'[\u0600-\u06FF]').hasMatch(t);
      await Speaker.I.say(t, lang: hasArabic ? 'ar' : 'en-US');
    } catch (_) {
      await Speaker.I.say('صار خطأ أثناء القراءة');
    }
  }

  static const Map<String, String> _ar = {
    'Person': 'شخص', 'Face': 'وجه', 'Hand': 'يد', 'Chair': 'كرسي', 'Table': 'طاولة',
    'Furniture': 'أثاث', 'Door': 'باب', 'Window': 'نافذة', 'Room': 'غرفة', 'Wall': 'جدار',
    'Floor': 'أرضية', 'Ceiling': 'سقف', 'Bed': 'سرير', 'Couch': 'كنبة', 'Sofa': 'كنبة',
    'Bottle': 'زجاجة', 'Cup': 'كوب', 'Plate': 'صحن', 'Food': 'طعام', 'Fruit': 'فاكهة',
    'Vegetable': 'خضار', 'Drink': 'مشروب', 'Car': 'سيارة', 'Vehicle': 'مركبة',
    'Bicycle': 'دراجة', 'Road': 'طريق', 'Street': 'شارع', 'Building': 'مبنى',
    'House': 'منزل', 'Tree': 'شجرة', 'Plant': 'نبتة', 'Flower': 'زهرة', 'Sky': 'سماء',
    'Cloud': 'غيم', 'Dog': 'كلب', 'Cat': 'قطة', 'Bird': 'طائر', 'Phone': 'هاتف',
    'Mobile phone': 'موبايل', 'Computer': 'كمبيوتر', 'Laptop': 'لابتوب',
    'Television': 'تلفزيون', 'Book': 'كتاب', 'Paper': 'ورق', 'Clothing': 'ملابس',
    'Shirt': 'قميص', 'Pants': 'بنطلون', 'Shoe': 'حذاء', 'Bag': 'حقيبة',
    'Glasses': 'نظارة', 'Watch': 'ساعة', 'Key': 'مفتاح', 'Stairs': 'درج',
    'Kitchen': 'مطبخ', 'Bathroom': 'حمام', 'Light': 'ضوء', 'Lamp': 'مصباح',
    'Mirror': 'مرآة', 'Box': 'علبة', 'Pen': 'قلم', 'Toy': 'لعبة', 'Sink': 'مغسلة',
    'Refrigerator': 'براد', 'Bread': 'خبز', 'Water': 'ماء', 'Grass': 'عشب',
    'Mountain': 'جبل', 'Sea': 'بحر', 'Fur': 'فرو', 'Pet': 'حيوان أليف',
  };

  static Future<void> describe() async {
    final f = await _capture('وجّه الكاميرا نحو ما أمامك ثم صوّر');
    if (f == null) return;
    final ai = await Gemini.describe(f);
    if (ai != null) {
      await Speaker.I.say(ai);
      return;
    }
    await Speaker.I.say('جاري التحليل');
    final labeler = ImageLabeler(options: ImageLabelerOptions(confidenceThreshold: 0.55));
    try {
      final labels = await labeler.processImage(InputImage.fromFilePath(f.path));
      if (labels.isEmpty) {
        await Speaker.I.say('ما قدرت أتعرف على شي واضح. جرّب زاوية ثانية');
        return;
      }
      labels.sort((a, b) => b.confidence.compareTo(a.confidence));
      final names = labels.take(4).map((l) => _ar[l.label] ?? l.label).toList();
      await Speaker.I.say('أرى: ${names.join('، ')}');
    } catch (_) {
      await Speaker.I.say('صار خطأ أثناء التحليل');
    } finally {
      await labeler.close();
    }
  }

  static Future<void> colorOfClothes() async {
    final f = await _capture('صوّر قطعة الملابس وخلّيها تملأ الصورة');
    if (f == null) return;
    try {
      final bytes = await f.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        await Speaker.I.say('تعذر قراءة الصورة');
        return;
      }
      final small = img.copyResize(decoded, width: 60);
      final w = small.width, h = small.height;
      double r = 0, g = 0, b = 0;
      int n = 0;
      for (var y = (h * 0.3).toInt(); y < (h * 0.7).toInt(); y++) {
        for (var x = (w * 0.3).toInt(); x < (w * 0.7).toInt(); x++) {
          final p = small.getPixel(x, y);
          r += p.r.toDouble();
          g += p.g.toDouble();
          b += p.b.toDouble();
          n++;
        }
      }
      if (n == 0) {
        await Speaker.I.say('تعذر تحديد اللون');
        return;
      }
      await Speaker.I.say('اللون هو ${_colorName(r / n, g / n, b / n)}');
    } catch (_) {
      await Speaker.I.say('صار خطأ أثناء تحديد اللون');
    }
  }

  static Future<void> recognizeMoney() async {
    final f = await _capture('وجّه الكاميرا نحو الورقة النقدية ثم صوّر');
    if (f == null) return;
    await Speaker.I.say('جاري التعرف على الفئة');
    final rec = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final res = await rec.processImage(InputImage.fromFilePath(f.path));
      // جمع كل الأرقام المكتشفة مع تكرارها
      final counts = <String, int>{};
      for (final block in res.blocks) {
        for (final line in block.lines) {
          for (final el in line.elements) {
            final digits = el.text.replaceAll(RegExp(r'[^0-9]'), '');
            if (digits.isEmpty || digits.length > 6) continue;
            final norm = digits.replaceFirst(RegExp(r'^0+'), '');
            if (norm.isEmpty) continue;
            counts[norm] = (counts[norm] ?? 0) + 1;
          }
        }
      }
      if (counts.isEmpty) {
        await Speaker.I.say('ما لقيت أرقام على الورقة. قرّب الكاميرا أكثر');
        return;
      }
      final entries = counts.entries.toList()
        ..sort((a, b) {
          final c = b.value.compareTo(a.value);
          if (c != 0) return c;
          return (int.tryParse(b.key) ?? 0).compareTo(int.tryParse(a.key) ?? 0);
        });
      final best = entries.first.key;
      await Speaker.I.say('فئة الورقة $best');
    } catch (_) {
      await Speaker.I.say('صار خطأ أثناء التعرف');
    } finally {
      await rec.close();
    }
  }

  static String _colorName(double r, double g, double b) {
    final rn = r / 255, gn = g / 255, bn = b / 255;
    final mx = max(rn, max(gn, bn));
    final mn = min(rn, min(gn, bn));
    final d = mx - mn;
    double h = 0;
    if (d != 0) {
      if (mx == rn) {
        h = 60 * (((gn - bn) / d) % 6);
      } else if (mx == gn) {
        h = 60 * (((bn - rn) / d) + 2);
      } else {
        h = 60 * (((rn - gn) / d) + 4);
      }
    }
    if (h < 0) h += 360;
    final s = mx == 0 ? 0.0 : d / mx;
    final v = mx;

    if (v < 0.18) return 'أسود';
    if (s < 0.12) {
      if (v > 0.85) return 'أبيض';
      if (v > 0.55) return 'رمادي فاتح';
      return 'رمادي غامق';
    }
    String base;
    if (h < 15 || h >= 345) {
      base = 'أحمر';
    } else if (h < 40) {
      base = v < 0.6 ? 'بني' : 'برتقالي';
    } else if (h < 65) {
      base = v < 0.55 ? 'زيتي' : 'أصفر';
    } else if (h < 165) {
      base = 'أخضر';
    } else if (h < 200) {
      base = 'تركوازي';
    } else if (h < 255) {
      base = 'أزرق';
    } else if (h < 290) {
      base = 'بنفسجي';
    } else {
      base = 'وردي';
    }
    if (v < 0.45) return '$base غامق';
    if (s < 0.35 && v > 0.75) return '$base فاتح';
    return base;
  }
}
