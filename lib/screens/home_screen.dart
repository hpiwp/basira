import 'package:flutter/material.dart';
import '../act.dart';
import '../speaker.dart';
import '../vision.dart';
import '../voice.dart';
import '../widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _busy = false;
  String _status = 'اضغط الزر الكبير وتكلّم';

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    await safeRun(job);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _voice() => _run(() async {
        setState(() => _status = 'أسمعك...');
        await Speaker.I.say('تفضل');
        final text = await Voice.listenOnce();
        final t = (text ?? '').trim();
        if (mounted) setState(() => _status = t.isEmpty ? 'ما سمعت شي' : t);
        if (t.isEmpty) {
          if (text != null) {
            await Speaker.I.say('ما سمعتك، جرّب مرة ثانية');
          }
          return;
        }
        await Voice.handle(t);
      });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('بصيرة', textAlign: TextAlign.center, style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
        const SizedBox(height: 4),
        Text('مساعدك الذكي اليومي', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        SizedBox(
          height: 170,
          child: BigButton(
            label: 'اضغط وتكلّم',
            icon: Icons.mic,
            onTap: _voice,
          ),
        ),
        const SizedBox(height: 8),
        Text(_status, textAlign: TextAlign.center, style: TextStyle(fontSize: 20, color: Theme.of(context).colorScheme.onSurface)),
        const SizedBox(height: 16),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          children: [
            BigButton(label: 'اقرأ لي', icon: Icons.menu_book, onTap: () => _run(Vision.readText)),
            BigButton(label: 'شو قدامي؟', icon: Icons.visibility, onTap: () => _run(Vision.describe)),
            BigButton(label: 'لون لبسي', icon: Icons.palette, onTap: () => _run(Vision.colorOfClothes)),
            BigButton(label: 'فئة الورقة', icon: Icons.payments, onTap: () => _run(Vision.recognizeMoney)),
            BigButton(label: 'نجدة', icon: Icons.warning, color: Colors.red.shade700, onTap: () => _run(Act.sos)),
          ],
        ),
      ],
    );
  }
}
