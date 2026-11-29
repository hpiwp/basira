import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../act.dart';
import '../speaker.dart';
import '../store.dart';
import '../widgets.dart';
import 'contact_editor.dart';

class NumbersScreen extends StatelessWidget {
  const NumbersScreen({super.key});

  Future<void> _edit(BuildContext ctx, int? index) async {
    await Navigator.push(
        ctx,
        MaterialPageRoute(
            builder: (_) => ContactEditorScreen(index: index),
            fullscreenDialog: true));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('أرقام مهمة')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, null),
        icon: const Icon(Icons.add),
        label: const Text('إضافة رقم', style: TextStyle(fontSize: 18)),
      ),
      body: ValueListenableBuilder(
        valueListenable: Store.box.listenable(keys: ['contacts']),
        builder: (context, _, __) {
          final list = Store.contacts;
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final c = list[i];
              final number = (c['number'] as String).trim();
              final fav = c['fav'] == true;
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  title: Text(c['name'] as String,
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
                  subtitle: Text(number.isEmpty ? 'اضغط تعديل لإضافة الرقم' : number,
                      style: const TextStyle(fontSize: 20)),
                  onTap: () {
                    if (number.isEmpty) {
                      _edit(context, i);
                    } else {
                      safeRun(() async {
                        await Speaker.I.say('اتصال بـ ${c['name']}');
                        await Act.dial(number);
                      });
                    }
                  },
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: fav ? 'إلغاء المفضلة' : 'تعيين كمفضل ولنداء النجدة',
                        iconSize: 32,
                        icon: Icon(fav ? Icons.star : Icons.star_border, color: Colors.amber.shade700),
                        onPressed: () async {
                          final l = Store.contacts;
                          l[i]['fav'] = !fav;
                          await Store.saveContacts(l);
                          await Speaker.I.say(
                              !fav ? 'تم تعيين ${c['name']} كمفضل للنجدة' : 'تم إلغاء تفضيل ${c['name']}');
                        },
                      ),
                      IconButton(
                        tooltip: 'تعديل',
                        iconSize: 28,
                        icon: const Icon(Icons.edit),
                        onPressed: () => _edit(context, i),
                      ),
                      IconButton(
                        tooltip: 'حذف',
                        iconSize: 28,
                        icon: const Icon(Icons.delete),
                        onPressed: () async {
                          final l = Store.contacts;
                          l.removeAt(i);
                          await Store.saveContacts(l);
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
