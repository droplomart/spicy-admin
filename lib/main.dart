import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'printer_service.dart';
import 'push.dart';
import 'lang.dart';
import 'widgets.dart';
import 'screens/login.dart';
import 'screens/dashboard.dart';
import 'screens/orders.dart';
import 'screens/items.dart';
import 'screens/riders.dart';
import 'screens/categories.dart';
import 'screens/settings.dart';
import 'screens/printer_page.dart';

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Lang.I.load();
  await Api.load();
  await Push.init();
  await PrinterService.I.load();

  // অন্য ফোনে লগইন হলে এই ফোন লগইন পেজে ফিরবে
  Api.onUnauthorized = () {
    navKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  };

  runApp(const SpicyAdminApp());
}

class SpicyAdminApp extends StatelessWidget {
  const SpicyAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Lang.I,
      builder: (context, _) => MaterialApp(
        navigatorKey: navKey,
        debugShowCheckedModeBanner: false,
        title: 'Spicy Admin',
        theme: appTheme(),
        locale: Lang.I.locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Api.isLoggedIn ? const HomeShell() : const LoginPage(),
      ),
    );
  }
}

/// লগইনের পরের মূল পাতা: বাম পাশে Drawer (sidebar)
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  int _pending = 0;
  int _lastId = -1;
  Timer? _timer;
  final AudioPlayer _player = AudioPlayer();

  static const _titles = ['dashboard', 'orders', 'items', 'riders', 'categories', 'settings', 'Printer'];
  static const _icons = [
    Icons.dashboard_outlined,
    Icons.receipt_long_outlined,
    Icons.restaurant_menu,
    Icons.delivery_dining,
    Icons.category_outlined,
    Icons.settings_outlined,
    Icons.print_outlined,
  ];

  @override
  void initState() {
    super.initState();
    // এই ফোনে নোটিফিকেশন চালু (অ্যাপ বন্ধ থাকলেও অর্ডারের শব্দ)
    Push.register();
    _check();
    // প্রতি ১০ সেকেন্ডে নতুন অর্ডার চেক (অ্যাপ খোলা থাকলে)
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      final d = await Api.get('orders.php', {'check': 1});
      final count = (d['pending_count'] as num).toInt();
      final latest = (d['latest_pending_id'] as num).toInt();
      if (!mounted) return;

      final first = _lastId < 0;
      final ring = first ? count > 0 : latest > _lastId;
      if (first || latest > _lastId) _lastId = latest;

      setState(() => _pending = count);
      if (ring) _alert();
      PrinterService.I.autoRun();
    } catch (_) {
      // ইন্টারনেট না থাকলে চুপচাপ পরেরবার চেষ্টা করবে
    }
  }

  void _alert() {
    newOrderTick.value++;
    _player.play(AssetSource('sounds/new_order.wav'));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('new_order_alert')),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: tr('view'),
          textColor: Colors.white,
          onPressed: () => _go(1),
        ),
      ),
    );
  }

  void _go(int i) => setState(() => _index = i);

  Future<void> _logout() async {
    if (!await confirm(context, tr('logout'))) return;
    // এই ফোনে আর নোটিফিকেশন যাবে না
    await Push.unregister();
    await Api.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  Widget _page() {
    switch (_index) {
      case 1:
        return const OrdersPage();
      case 2:
        return const ItemsPage();
      case 3:
        return const RidersPage();
      case 4:
        return const CategoriesPage();
      case 5:
        return const SettingsPage();
      case 6:
        return const PrinterPage();
      default:
        return DashboardPage(onOpenOrders: () => _go(1));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(_titles[_index])),
        actions: [
          PrinterIcon(onTap: () => _go(6)),
          IconButton(
            tooltip: tr('orders'),
            onPressed: () => _go(1),
            icon: Badge(
              isLabelVisible: _pending > 0,
              label: Text('$_pending'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                child: Column(
                  children: [
                    Image.asset('assets/images/logo.png', height: 90),
                    const SizedBox(height: 8),
                    Text(
                      Api.username ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              for (int i = 0; i < _titles.length; i++)
                ListTile(
                  leading: i == 1
                      ? Badge(
                          isLabelVisible: _pending > 0,
                          label: Text('$_pending'),
                          child: Icon(_icons[i]),
                        )
                      : Icon(_icons[i]),
                  title: Text(tr(_titles[i])),
                  selected: _index == i,
                  onTap: () {
                    Navigator.pop(context);
                    _go(i);
                  },
                ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: Text(tr('logout'), style: const TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _logout();
                },
              ),
            ],
          ),
        ),
      ),
      body: _page(),
    );
  }
}
