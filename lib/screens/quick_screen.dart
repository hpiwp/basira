import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../quick_actions.dart';
import '../store.dart';
import '../widgets.dart';

class QuickScreen extends StatelessWidget {
  const QuickScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('وصول سريع')),
      body: ValueListenableBuilder(
        valueListenable: Store.box.listenable(keys: ['actions']),
        builder: (context, _, __) {
          final ids = Store.enabledActions;
          final list = allActions.where((a) => ids.contains(a.id)).toList();
          if (list.isEmpty) {
            return const Center(
              child: Text('اختر الأزرار من صفحة الإعدادات', style: TextStyle(fontSize: 22)),
            );
          }
          return GridView.count(
            padding: const EdgeInsets.all(16),
            crossAxisCount: 2,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            children: [
              for (final a in list)
                BigButton(label: a.label, icon: a.icon, onTap: () => safeRun(a.run)),
            ],
          );
        },
      ),
    );
  }
}
