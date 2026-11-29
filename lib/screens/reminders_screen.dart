import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../reminders.dart';
import '../speaker.dart';
import '../store.dart';
import '../voice.dart';
import '../widgets.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    await safeRun(job);
    if (mounted) setState(() => _busy = false);
  }

  String _fmt(int h, int m) {
    final period = h < 12 ? 'ص' : 'م';
    var hh = h % 12;
    if (hh == 0) hh = 12;
    return '$hh:${m.toString().padLeft(2, '0')} $period';
  }

  Future<void> _voiceAdd() => _run(() async {
        await Voice.addReminderFromSpeech('', isInteractivePrompt: true);
      });

  Future<void> _add(BuildContext ctx) async {
    final labelC = TextEditingController();
    TimeOfDay? time;
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: const Text('تذكير جديد'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: labelC,
                style: const TextStyle(fontSize: 20),
                decoration: const InputDecoration(labelText: 'التذكير (مثال: دواء الضغط)'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.access_time),
                label: Text(time == null ? 'اختر الوقت' : _fmt(time!.hour, time!.minute),
                    style: const TextStyle(fontSize: 20)),
                onPressed: () async {
                  final t = await showTimePicker(context: c, initialTime: TimeOfDay.now());
                  if (t != null) setS(() => time = t);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final label = labelC.text.trim().isEmpty ? 'تذكير' : labelC.text.trim();
    if (time == null) {
      await Speaker.I.say('اختر وقت التذكير');
      return;
    }
    await Reminder.add(label, time!.hour, time!.minute);
    await Speaker.I.say('تم حفظ التذكير');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('التذكيرات'),
        actions: [
          IconButton(
            tooltip: 'تذكير صوتي',
            iconSize: 32,
            icon: const Icon(Icons.mic),
            onPressed: _voiceAdd,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.edit_calendar),
        label: const Text('إضافة يدوية', style: TextStyle(fontSize: 18)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: SizedBox(
              height: 120,
              child: BigButton(
                label: 'أضف تذكير بالصوت',
                icon: Icons.mic,
                onTap: _voiceAdd,
              ),
            ),
          ),
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: Store.box.listenable(keys: ['reminders']),
              builder: (context, _, __) {
                final list = Store.reminders;
                if (list.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'ما في تذكيرات حالياً.\nاضغط الزر بالأعلى وتكلّم لإضافة تذكير',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 22),
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final r = list[i];
                    final h = r['hour'] as int;
                    final m = r['minute'] as int;
                    final label = (r['label'] as String?) ?? 'تذكير';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(12),
                        leading: const Icon(Icons.alarm, size: 36, color: Color(0xFF1565C0)),
                        title: Text(_fmt(h, m),
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                        subtitle: Text(label, style: const TextStyle(fontSize: 20)),
                        onTap: () => Speaker.I.say('التذكير ${_fmt(h, m)}: $label'),
                        trailing: IconButton(
                          tooltip: 'حذف',
                          iconSize: 30,
                          icon: const Icon(Icons.delete),
                          onPressed: () => _run(() async {
                            await Reminder.remove(r['id'] as int);
                            await Speaker.I.say('تم حذف تذكير $label');
                          }),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
