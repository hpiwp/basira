import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'act.dart';
import 'notify.dart';
import 'reminders.dart';
import 'speaker.dart';
import 'store.dart';
import 'nav.dart';
import 'screens/home_screen.dart';
import 'screens/quick_screen.dart';
import 'screens/numbers_screen.dart';
import 'screens/items_screen.dart';
import 'screens/reminders_screen.dart';
import 'screens/settings_screen.dart';
import 'splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.init();
  await Speaker.I.init();
  await Reminder.init();
  Notify.init();
  runApp(const BasiraApp());
}

class BasiraApp extends StatelessWidget {
  const BasiraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navKey,
      title: 'بصيرة',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF1565C0),
          elevation: 0,
          scrolledUnderElevation: 1,
          titleTextStyle: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF1565C0)),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 1.5,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: Color(0xFFE3F0FF),
          labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const SplashScreen(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;
  StreamSubscription? _sub;
  final List<DateTime> _shakes = [];

  static const _pageNames = [
    'الرئيسية',
    'وصول سريع',
    'أرقام مهمة',
    'أغراضي',
    'تذكيرات',
    'إعدادات',
  ];

  final _pages = const [
    HomeScreen(),
    QuickScreen(),
    NumbersScreen(),
    ItemsScreen(),
    RemindersScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await [
      Permission.camera,
      Permission.microphone,
      Permission.locationWhenInUse,
      Permission.notification,
      Permission.phone,
    ].request();
    _listenShake();
    await Speaker.I.say('أهلاً بك في بصيرة');
  }

  void _listenShake() {
    _sub = accelerometerEventStream().listen((e) {
      if (!Store.shakeOn) return;
      final g = sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
      if (g > 25) {
        final now = DateTime.now();
        if (_shakes.isNotEmpty && now.difference(_shakes.last).inMilliseconds < 250) return;
        _shakes.add(now);
        _shakes.removeWhere((t) => now.difference(t).inMilliseconds > 2000);
        if (_shakes.length >= 3) {
          _shakes.clear();
          Act.sos();
        }
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: _pages[_index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          setState(() => _index = i);
          Speaker.I.say('صفحة ${_pageNames[i]}');
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.flash_on), label: 'وصول سريع'),
          NavigationDestination(icon: Icon(Icons.phone), label: 'أرقام مهمة'),
          NavigationDestination(icon: Icon(Icons.key), label: 'أغراضي'),
          NavigationDestination(icon: Icon(Icons.alarm), label: 'تذكيرات'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'إعدادات'),
        ],
      ),
    );
  }
}
