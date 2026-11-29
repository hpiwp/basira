import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:torch_light/torch_light.dart';
import 'package:url_launcher/url_launcher.dart';
import 'speaker.dart';
import 'store.dart';

class Act {
  static const _days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  static const _months = [
    'كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران',
    'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول'
  ];

  static Future<void> time() async {
    final n = DateTime.now();
    int h = n.hour % 12;
    if (h == 0) h = 12;
    final period = n.hour < 12 ? 'صباحاً' : 'مساءً';
    final mins = n.minute == 0 ? '' : ' و ${n.minute} دقيقة';
    await Speaker.I.say('الساعة الآن $h$mins $period');
  }

  static Future<void> date() async {
    final n = DateTime.now();
    await Speaker.I.say('اليوم ${_days[n.weekday - 1]}، ${n.day} ${_months[n.month - 1]} ${n.year}');
  }

  static Future<void> battery() async {
    final level = await Battery().batteryLevel;
    await Speaker.I.say('نسبة البطارية $level بالمئة');
  }

  static Future<Position?> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      await Speaker.I.say('خدمة الموقع مغلقة، فعّلها من إعدادات الهاتف');
      return null;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      await Speaker.I.say('أحتاج إذن الموقع');
      return null;
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      await Speaker.I.say('تعذر تحديد الموقع، جرّب في مكان مفتوح');
      return null;
    }
  }

  static Future<void> whereAmI() async {
    await Speaker.I.say('جاري تحديد موقعك');
    final pos = await _position();
    if (pos == null) return;
    String text;
    try {
      final pl = await Geocoding().placemarkFromCoordinates(pos.latitude, pos.longitude);
      final p = pl.first;
      final parts = [p.street, p.subLocality, p.locality]
          .whereType<String>()
          .where((e) => e.trim().isNotEmpty)
          .toList();
      text = parts.isEmpty ? 'مكان غير معروف' : parts.join('، ');
    } catch (_) {
      text = 'خط العرض ${pos.latitude.toStringAsFixed(3)} وخط الطول ${pos.longitude.toStringAsFixed(3)}';
    }
    await Speaker.I.say('أنت الآن في $text');
  }

  static bool _torchOn = false;
  static Future<void> torch() async {
    try {
      if (_torchOn) {
        await TorchLight.disableTorch();
        _torchOn = false;
        await Speaker.I.say('تم إطفاء الكشاف');
      } else {
        await TorchLight.enableTorch();
        _torchOn = true;
        await Speaker.I.say('تم تشغيل الكشاف');
      }
    } catch (_) {
      await Speaker.I.say('الكشاف غير متاح على هذا الهاتف');
    }
  }

  static const _callChannel = MethodChannel('basira/call');

  static Future<void> dial(String number) async {
    final n = number.replaceAll(RegExp(r'[^0-9+]'), '');
    if (n.isEmpty) {
      await Speaker.I.say('الرقم فارغ، أضفه من صفحة الأرقام المهمة');
      return;
    }
    try {
      final ok = await _callChannel
          .invokeMethod<bool>('callNow', {'number': n})
          .timeout(const Duration(seconds: 3), onTimeout: () => false);
      if (ok == true) return; 
    } catch (_) {}
    final launched = await launchUrl(Uri(scheme: 'tel', path: n));
    if (!launched) await Speaker.I.say('تعذر فتح الاتصال');
  }

  static List<Map<String, dynamic>> _withNumber() => Store.contacts
      .where((c) => (c['number'] as String? ?? '').trim().isNotEmpty)
      .toList();

  static List<Map<String, dynamic>> _favs() => _withNumber()
      .where((c) => c['fav'] == true)
      .toList();

  static Future<void> callFavorite() async {
    var favs = _favs();
    if (favs.isEmpty) {
      final all = _withNumber();
      if (all.isEmpty) {
        await Speaker.I.say('ما في رقم مفضل. أضف رقماً وضع عليه نجمة من صفحة الأرقام المهمة');
        return;
      }
      await Speaker.I.say('ما في رقم مفضل، رح اتصل بأول رقم محفوظ: ${all.first['name']}، صحيح؟');
      favs = [all.first];
    }
    await Speaker.I.say('أتصل بـ ${favs.first['name']}');
    await dial(favs.first['number'] as String);
  }

  static bool _sosBusy = false;
  static Future<void> sos() async {
    if (_sosBusy) return;
    _sosBusy = true;
    try {
      for (var i = 0; i < 3; i++) {
        await HapticFeedback.heavyImpact();
        await Future.delayed(const Duration(milliseconds: 250));
      }
      var favs = _favs();
      if (favs.isEmpty) {
        final all = _withNumber();
        if (all.isEmpty) {
          await Speaker.I.say('ما في أي رقم مسجل. روح صفحة الأرقام المهمة وضيف رقم');
          return;
        }
        await Speaker.I.say('ما في رقم مفضل، رح اتصل بأول رقم محفوظ');
        favs = [all.first];
      }
      final target = favs.first;
      await Speaker.I.say('جاري الاتصال بالنجدة: ${target['name']}');
      await dial(target['number'] as String);
    } finally {
      _sosBusy = false;
    }
  }
}
