import 'package:hive_flutter/hive_flutter.dart';

const List<String> defaultActions = ['time', 'where', 'battery', 'call', 'torch', 'read'];

class Store {
  static late Box box;

  static Future<void> init() async {
    await Hive.initFlutter();
    box = await Hive.openBox('basira');
    if (!box.containsKey('contacts')) {
      await box.put('contacts', [
        {'name': 'الإسعاف', 'number': '', 'fav': false},
        {'name': 'الشرطة', 'number': '', 'fav': false},
        {'name': 'الإطفاء', 'number': '', 'fav': false},
        {'name': 'أمي', 'number': '', 'fav': true},
      ]);
    }
  }

  static List<Map<String, dynamic>> _list(String key) {
    final raw = box.get(key, defaultValue: []) as List;
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static List<Map<String, dynamic>> get contacts => _list('contacts');
  static Future<void> saveContacts(List<Map<String, dynamic>> l) => box.put('contacts', l);

  static List<Map<String, dynamic>> get items => _list('items');
  static Future<void> saveItems(List<Map<String, dynamic>> l) => box.put('items', l);

  static List<Map<String, dynamic>> get reminders => _list('reminders');
  static Future<void> saveReminders(List<Map<String, dynamic>> l) => box.put('reminders', l);

  static bool get notifyRead => box.get('notifyRead', defaultValue: false) as bool;
  static Future<void> setNotifyRead(bool v) => box.put('notifyRead', v);

  static List<String> get enabledActions =>
      List<String>.from(box.get('actions', defaultValue: defaultActions) as List);
  static Future<void> saveActions(List<String> l) => box.put('actions', l);

  static bool get shakeOn => box.get('shake', defaultValue: true) as bool;
  static Future<void> setShake(bool v) => box.put('shake', v);

  static double get rate => (box.get('rate', defaultValue: 0.45) as num).toDouble();
  static Future<void> setRate(double v) => box.put('rate', v);
}
