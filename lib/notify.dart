import 'dart:async';
import 'package:notification_listener/notification_listener.dart';
import 'package:notification_listener/models/notification.dart';
import 'speaker.dart';
import 'store.dart';

class Notify {
  static StreamSubscription<AndroidNotificationEvent>? _sub;

  static void init() {
    try {
      _sub ??= AndroidNotificationListener.accessStream.listen(
        _onEvent,
        onError: (_) {},
      );
    } catch (_) {}
  }

  static void _onEvent(AndroidNotificationEvent e) {
    try {
      if (!Store.notifyRead) return;
      if (e.hasRemoved == true || e.isOngoing == true) return;
      final pkg = e.packageName ?? '';
      if (pkg.isEmpty || pkg == 'com.example.basira') return;
      final title = (e.title ?? '').trim();
      final content = (e.content ?? '').trim();
      if (title.isEmpty && content.isEmpty) return;
      final msg = [title, content].where((s) => s.isNotEmpty).join(': ');
      final short = msg.length > 300 ? '${msg.substring(0, 300)}…' : msg;
      Speaker.I.say(short);
    } catch (_) {}
  }
}
