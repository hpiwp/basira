import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:notification_listener/notification_listener.dart';
import '../quick_actions.dart';
import '../speaker.dart';
import '../store.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double _rate = Store.rate;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إعدادات')),
      body: ValueListenableBuilder(
        valueListenable: Store.box.listenable(),
        builder: (context, _, __) {
          final enabled = Store.enabledActions;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.vibration, size: 30),
                title: const Text('نجدة بهزّ الهاتف 3 مرات', style: TextStyle(fontSize: 22)),
                subtitle: const Text('تعمل والتطبيق مفتوح'),
                value: Store.shakeOn,
                onChanged: (v) => Store.setShake(v),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.notifications_active, size: 30),
                title: const Text('قراءة الإشعارات بصوت عالٍ', style: TextStyle(fontSize: 22)),
                subtitle: const Text('يتطلب تفعيل "وصول الإشعارات" من الإعدادات'),
                value: Store.notifyRead,
                onChanged: (v) async {
                  await Store.setNotifyRead(v);
                  if (v) {
                    final granted = await AndroidNotificationListener.isGranted();
                    if (!granted) {
                      await AndroidNotificationListener.request();
                      await Speaker.I.say('فعّل بصيرة في صفحة وصول الإشعارات ثم عُد للتطبيق');
                    } else {
                      await Speaker.I.say('تم تفعيل قراءة الإشعارات');
                    }
                  }
                },
              ),
              const Divider(),
              const ListTile(
                leading: Icon(Icons.record_voice_over, size: 30),
                title: Text('سرعة الصوت', style: TextStyle(fontSize: 22)),
              ),
              Slider(
                value: _rate,
                min: 0.2,
                max: 0.8,
                divisions: 12,
                label: _rate.toStringAsFixed(2),
                onChanged: (v) => setState(() => _rate = v),
                onChangeEnd: (v) async {
                  await Store.setRate(v);
                  await Speaker.I.setRate(v);
                  await Speaker.I.say('هذه سرعة الصوت');
                },
              ),
              const Divider(),
              const ListTile(
                leading: Icon(Icons.dashboard_customize, size: 30),
                title: Text('أزرار صفحة الوصول السريع', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              ),
              for (final a in allActions)
                CheckboxListTile(
                  secondary: Icon(a.icon, size: 26),
                  title: Text(a.label, style: const TextStyle(fontSize: 20)),
                  value: enabled.contains(a.id),
                  onChanged: (v) async {
                    final l = Store.enabledActions;
                    if (v == true) {
                      if (!l.contains(a.id)) l.add(a.id);
                    } else {
                      l.remove(a.id);
                    }
                    await Store.saveActions(l);
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}
