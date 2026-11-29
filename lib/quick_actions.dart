import 'package:flutter/material.dart';
import 'act.dart';
import 'vision.dart';

class QuickAction {
  final String id;
  final String label;
  final IconData icon;
  final Future<void> Function() run;
  const QuickAction(this.id, this.label, this.icon, this.run);
}

final List<QuickAction> allActions = [
  QuickAction('time', 'كم الساعة؟', Icons.access_time, Act.time),
  QuickAction('date', 'التاريخ', Icons.calendar_today, Act.date),
  QuickAction('where', 'وين أنا؟', Icons.my_location, Act.whereAmI),
  QuickAction('battery', 'البطارية', Icons.battery_full, Act.battery),
  QuickAction('call', 'اتصل بالمفضل', Icons.call, Act.callFavorite),
  QuickAction('torch', 'الكشاف', Icons.flashlight_on, Act.torch),
  QuickAction('read', 'اقرأ لي', Icons.menu_book, Vision.readText),
  QuickAction('front', 'شو قدامي؟', Icons.visibility, Vision.describe),
  QuickAction('color', 'لون لبسي', Icons.palette, Vision.colorOfClothes),
  QuickAction('money', 'فئة الورقة', Icons.payments, Vision.recognizeMoney),
];
