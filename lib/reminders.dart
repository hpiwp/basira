import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'store.dart';

class Reminder {
  static final FlutterLocalNotificationsPlugin _fln = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'basira_reminders',
      'التذكيرات',
      channelDescription: 'تنبيهات وتذكيرات بصيرة',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('UTC'));
      }
      await _fln.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _ready = true;
      final android = _fln.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      try {
        await android?.requestNotificationsPermission();
        await android?.requestExactAlarmsPermission();
      } catch (_) {}
      await scheduleAll();
    } catch (_) {}
  }

  static tz.TZDateTime _next(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var t = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!t.isAfter(now)) t = t.add(const Duration(days: 1));
    return t;
  }

  static Future<void> _scheduleOne(Map<String, dynamic> r) async {
    final title = 'تذكير';
    final body = r['label'] as String;
    final when = _next(r['hour'] as int, r['minute'] as int);
    final id = r['id'] as int;
    try {
      await _fln.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      try {
        await _fln.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: when,
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } catch (_) {}
    }
  }

  static Future<void> scheduleAll() async {
    if (!_ready) return;
    for (final r in Store.reminders) {
      await _scheduleOne(r);
    }
  }

  static Future<void> add(String label, int hour, int minute) async {
    final list = Store.reminders;
    final maxId = list.fold<int>(0, (m, e) {
      final i = e['id'] as int? ?? 0;
      return i > m ? i : m;
    });
    final r = {'id': maxId + 1, 'label': label, 'hour': hour, 'minute': minute};
    list.add(r);
    await Store.saveReminders(list);
    if (!_ready) await init();
    await _scheduleOne(r);
  }

  static Future<void> remove(int id) async {
    final list = Store.reminders..removeWhere((r) => r['id'] == id);
    await Store.saveReminders(list);
    try {
      await _fln.cancel(id: id);
    } catch (_) {}
  }
}
