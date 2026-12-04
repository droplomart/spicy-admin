import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../lang.dart';
import '../widgets.dart';

class DashboardPage extends StatefulWidget {
  final VoidCallback onOpenOrders;
  const DashboardPage({super.key, required this.onOpenOrders});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Map<String, dynamic>? _data;
  Object? _error;
  bool _loading = true;
  bool _toggling = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    // প্রতি ৩০ সেকেন্ডে নিজে থেকে আপডেট
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load(silent: true));
    newOrderTick.addListener(_onNewOrder);
  }

  @override
  void dispose() {
    _timer?.cancel();
    newOrderTick.removeListener(_onNewOrder);
    super.dispose();
  }

  void _onNewOrder() => _load(silent: true);

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final d = await Api.get('dashboard.php');
      if (!mounted) return;
      setState(() {
        _data = Map<String, dynamic>.from(d as Map);
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (!silent || _data == null) _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _toggleShop(bool open) async {
    setState(() => _toggling = true);
    try {
      await Api.post('settings.php', {'action': 'save', 'shop_open': open ? 1 : 0});
      await _load(silent: true);
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _data == null) return const Loading();
    if (_error != null && _data == null) return ErrorView(error: _error!, onRetry: _load);

    final d = _data!;
    final t = Map<String, dynamic>.from(d['today'] as Map);
    final riders = (d['riders'] as List).cast<Map>();
    final shopOpen = toNum(d['shop_open']) == 1;
    final itemsOff = toNum((d['items'] as Map)['off']);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // ---------- দোকান খোলা / বন্ধ ----------
          Card(
            color: shopOpen ? Colors.green.shade50 : Colors.red.shade50,
            child: SwitchListTile(
              value: shopOpen,
              onChanged: _toggling ? null : _toggleShop,
              activeColor: Colors.green.shade700,
              secondary: Icon(
                shopOpen ? Icons.storefront : Icons.store_mall_directory_outlined,
                color: shopOpen ? Colors.green.shade700 : Colors.red.shade700,
              ),
              title: Text(
                tr(shopOpen ? 'shop_open' : 'shop_closed'),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: shopOpen ? Colors.green.shade800 : Colors.red.shade800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // ---------- আজকের হিসাব ----------
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              '${tr('today')} • ${d['date']}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.05,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            children: [
              StatCard(
                title: tr('new_orders'),
                value: '${t['new_orders']}',
                icon: Icons.fiber_new,
                color: Colors.orange.shade800,
                onTap: widget.onOpenOrders,
              ),
              StatCard(
                title: tr('running'),
                value: '${t['running_orders']}',
                icon: Icons.local_fire_department,
                color: Colors.purple.shade600,
                onTap: widget.onOpenOrders,
              ),
              StatCard(
                title: tr('delivered'),
                value: '${t['delivered_orders']}',
                icon: Icons.check_circle_outline,
                color: Colors.green.shade700,
              ),
              StatCard(
                title: tr('total_orders'),
                value: '${t['total_orders']}',
                icon: Icons.receipt_long,
                color: Colors.blue.shade700,
              ),
              StatCard(
                title: tr('cancelled'),
                value: '${t['cancelled_orders']}',
                icon: Icons.cancel_outlined,
                color: Colors.grey.shade700,
              ),
              StatCard(
                title: tr('items_off'),
                value: '$itemsOff',
                icon: Icons.visibility_off_outlined,
                color: Colors.brown,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // ---------- বিক্রি + রাইডারদের কাছে ক্যাশ ----------
          Row(
            children: [
              Expanded(
                child: _BigCard(
                  title: tr('sales'),
                  value: Lang.I.money(toNum(t['sales'])),
                  color: Colors.green.shade700,
                  icon: Icons.payments_outlined,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _BigCard(
                  title: tr('total_rider_cash'),
                  value: Lang.I.money(toNum(d['total_rider_cash'])),
                  color: kRed,
                  icon: Icons.account_balance_wallet_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ---------- রাইডারদের হিসাব ----------
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(tr('riders'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
          if (riders.isEmpty)
            EmptyView(text: tr('no_riders'), icon: Icons.delivery_dining)
          else
            for (final r in riders) _RiderRow(r: r),
        ],
      ),
    );
  }
}

class _BigCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;
  const _BigCard({required this.title, required this.value, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) => Card(
        color: color,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(height: 6),
              Text(value,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              Text(title, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
      );
}

class _RiderRow extends StatelessWidget {
  final Map r;
  const _RiderRow({required this.r});

  @override
  Widget build(BuildContext context) {
    final active = toNum(r['is_active']) == 1;
    final cash = toNum(r['cash_in_hand']);
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: active ? Colors.teal.shade100 : Colors.grey.shade300,
          child: Icon(Icons.delivery_dining,
              color: active ? Colors.teal.shade800 : Colors.grey),
        ),
        title: Text('${r['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          '${tr('today_delivered')}: ${r['today_delivered']}   •   '
          '${tr('running')}: ${r['running']}\n'
          '${tr('today_collected')}: ${Lang.I.money(toNum(r['today_collected']))}',
        ),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(tr('cash_in_hand'), style: const TextStyle(fontSize: 11, color: Colors.black54)),
            Text(
              Lang.I.money(cash),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: cash > 0 ? kRed : Colors.green.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
