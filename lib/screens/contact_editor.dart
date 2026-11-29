import 'package:flutter/material.dart';
import '../speaker.dart';
import '../store.dart';
import '../voice.dart';

const _digits = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];
const _digitNames = {
  '0': 'صفر', '1': 'واحد', '2': 'تنين', '3': 'تلاته', '4': 'اربعه',
  '5': 'خمسه', '6': 'سته', '7': 'سبعه', '8': 'تمانيه', '9': 'تسعه',
  '*': 'نجمة', '#': 'مربع',
};

class ContactEditorScreen extends StatefulWidget {
  final int? index;
  const ContactEditorScreen({super.key, this.index});

  @override
  State<ContactEditorScreen> createState() => _ContactEditorScreenState();
}

class _ContactEditorScreenState extends State<ContactEditorScreen> {
  late final TextEditingController _name;
  String _number = '';
  bool _fav = false;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    final i = widget.index;
    _name = TextEditingController(
        text: i == null ? '' : Store.contacts[i]['name'] as String? ?? '');
    _number = i == null ? '' : (Store.contacts[i]['number'] as String? ?? '');
    _fav = i != null && Store.contacts[i]['fav'] == true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Speaker.I.say('صفحة ${i == null ? 'إضافة' : 'تعديل'} رقم. اكتب الاسم أو اضغط المايك جنب الاسم، وبعدها اضغط الأرقام');
    });
  }

  Future<void> _voiceName() async {
    if (_listening) return;
    setState(() => _listening = true);
    await Speaker.I.say('احكي الاسم');
    final t = (await Voice.listenOnce() ?? '').trim();
    if (mounted) setState(() => _listening = false);
    if (t.isEmpty) {
      await Speaker.I.say('ما سمعت شي، جرّب مرة ثانية');
      return;
    }
    _name.text = t;
    await Speaker.I.say('الاسم: $t');
  }

  void _press(String d) {
    setState(() => _number += d);
    Speaker.I.say(_digitNames[d] ?? d);
  }

  void _backspace() {
    if (_number.isEmpty) return;
    setState(() => _number = _number.substring(0, _number.length - 1));
    Speaker.I.say('مسح');
  }

  void _clear() {
    if (_number.isEmpty) return;
    setState(() => _number = '');
    Speaker.I.say('تم مسح الرقم');
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      await Speaker.I.say('لازم تكتب الاسم أولاً');
      return;
    }
    final list = Store.contacts;
    final entry = {'name': name, 'number': _number.trim(), 'fav': _fav};
    if (widget.index == null) {
      list.add(entry);
    } else {
      list[widget.index!] = entry;
    }
    await Store.saveContacts(list);
    await Speaker.I.say('تم حفظ $name');
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.index == null ? 'إضافة رقم' : 'تعديل رقم')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _name,
                    style: const TextStyle(fontSize: 24),
                    decoration: const InputDecoration(labelText: 'الاسم'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  iconSize: 36,
                  style: IconButton.styleFrom(
                      backgroundColor: _listening ? Colors.red : cs.primary,
                      minimumSize: const Size(64, 64)),
                  icon: Icon(_listening ? Icons.stop : Icons.mic),
                  onPressed: _voiceName,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cs.primary.withOpacity(0.3)),
              ),
              child: Text(
                _number.isEmpty ? 'الرقم' : _number,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, letterSpacing: 2),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.backspace),
                    label: const Text('مسح', style: TextStyle(fontSize: 20)),
                    onPressed: _backspace,
                    onLongPress: _clear,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: Icon(_fav ? Icons.star : Icons.star_border,
                        color: Colors.amber.shade700),
                    label: Text(_fav ? 'مفضل ✓' : 'نجمة للنجدة',
                        style: const TextStyle(fontSize: 18)),
                    onPressed: () async {
                      setState(() => _fav = !_fav);
                      await Speaker.I.say(_fav
                          ? 'تم التحديد كمفضل للنجدة'
                          : 'تم إلغاء التفضيل');
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.2,
              children: [
                for (final d in _digits)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: cs.primary,
                      side: BorderSide(color: cs.primary.withOpacity(0.4)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _press(d),
                    child: Text(d,
                        style: const TextStyle(
                            fontSize: 34, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18)),
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('إلغاء', style: TextStyle(fontSize: 22)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 18)),
                    onPressed: _save,
                    child: const Text('حفظ', style: TextStyle(fontSize: 22)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }
}
