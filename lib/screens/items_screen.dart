import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../speaker.dart';
import '../store.dart';
import '../voice.dart';
import '../widgets.dart';

class ItemsScreen extends StatefulWidget {
  const ItemsScreen({super.key});
  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {
  final _itemC = TextEditingController();
  final _placeC = TextEditingController();
  bool _busy = false;

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    await safeRun(job);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _voiceSave() => _run(() async {
        await Speaker.I.say('قول مثلاً: حطيت المفاتيح في الدرج');
        final text = await Voice.listenOnce();
        final t = (text ?? '').trim();
        if (t.isEmpty) {
          if (text != null) await Speaker.I.say('ما سمعتك');
          return;
        }
        await Voice.saveItem(t);
      });

  Future<void> _voiceFind() => _run(() async {
        await Speaker.I.say('قول مثلاً: وين المفاتيح');
        final text = await Voice.listenOnce();
        final t = (text ?? '').trim();
        if (t.isEmpty) {
          if (text != null) await Speaker.I.say('ما سمعتك');
          return;
        }
        await Voice.findItem(t);
      });

  Future<void> _typedAdd() async {
    final item = _itemC.text.trim();
    final place = _placeC.text.trim();
    if (item.isEmpty || place.isEmpty) return;
    await Voice.addItem(item, place);
    _itemC.clear();
    _placeC.clear();
    await Speaker.I.say('تم الحفظ');
  }

  @override
  void dispose() {
    _itemC.dispose();
    _placeC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('أغراضي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            height: 130,
            child: Row(
              children: [
                Expanded(child: BigButton(label: 'سجّل غرض', icon: Icons.mic, onTap: _voiceSave)),
                const SizedBox(width: 12),
                Expanded(child: BigButton(label: 'وين غرضي؟', icon: Icons.search, onTap: _voiceFind)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _itemC,
            style: const TextStyle(fontSize: 20),
            decoration: const InputDecoration(labelText: 'الغرض (مثال: المفاتيح)'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _placeC,
            style: const TextStyle(fontSize: 20),
            decoration: const InputDecoration(labelText: 'مكانه (مثال: في الدرج)'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _typedAdd,
            child: const Padding(
              padding: EdgeInsets.all(10),
              child: Text('حفظ يدوياً', style: TextStyle(fontSize: 20)),
            ),
          ),
          const SizedBox(height: 16),
          ValueListenableBuilder(
            valueListenable: Store.box.listenable(keys: ['items']),
            builder: (context, _, __) {
              final list = Store.items;
              if (list.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('ما في أغراض محفوظة بعد', textAlign: TextAlign.center, style: TextStyle(fontSize: 20)),
                );
              }
              return Column(
                children: [
                  for (var i = list.length - 1; i >= 0; i--)
                    Card(
                      child: ListTile(
                        title: Text('${list[i]['item']}',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
                        subtitle: Text('${list[i]['place']}', style: const TextStyle(fontSize: 20)),
                        onTap: () => Speaker.I.say('${list[i]['item']} ${list[i]['place']}'),
                        trailing: IconButton(
                          tooltip: 'حذف',
                          icon: const Icon(Icons.delete),
                          onPressed: () async {
                            final l = Store.items;
                            l.removeAt(i);
                            await Store.saveItems(l);
                          },
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
