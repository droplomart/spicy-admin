import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../lang.dart';
import '../widgets.dart';

// =====================================================
// রাইডারের লিস্ট
// =====================================================
class RidersPage extends StatefulWidget {
  const RidersPage({super.key});

  @override
  State<RidersPage> createState() => _RidersPageState();
}

class _RidersPageState extends State<RidersPage> {
  List<Map> _riders = [];
  num _totalCash = 0;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.get('riders.php');
      if (!mounted) return;
      setState(() {
        _riders = (d['riders'] as List).cast<Map>();
        _totalCash = toNum(d['total_cash']);
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _add() async {
    if (await riderForm(context)) _load();
  }

  Future<void> _open(Map r) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RiderDetailPage(id: toNum(r['id']).toInt())),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.person_add_alt_1),
        label: Text(tr('add_rider')),
      ),
      body: _loading
          ? const Loading()
          : _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                    children: [
                      Card(
                        color: kRed,
                        child: ListTile(
                          leading: const Icon(Icons.account_balance_wallet, color: Colors.white),
                          title: Text(tr('total_rider_cash'),
                              style: const TextStyle(color: Colors.white70)),
                          trailing: Text(
                            Lang.I.money(_totalCash),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_riders.isEmpty)
                        EmptyView(text: tr('no_riders'), icon: Icons.delivery_dining),
                      for (final r in _riders)
                        Card(
                          child: ListTile(
                            onTap: () => _open(r),
                            leading: CircleAvatar(
                              backgroundColor: toNum(r['is_active']) == 1
                                  ? Colors.teal.shade100
                                  : Colors.grey.shade300,
                              child: Icon(
                                Icons.delivery_dining,
                                color: toNum(r['is_active']) == 1
                                    ? Colors.teal.shade800
                                    : Colors.grey,
                              ),
                            ),
                            title: Text('${r['name']}',
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(
                              '${r['phone']}\n'
                              '${tr('today_delivered')}: ${r['today_delivered']}   •   '
                              '${tr('running')}: ${r['running']}'
                              '${toNum(r['is_active']) == 1 ? '' : '   •   ${tr('disabled')}'}',
                            ),
                            isThreeLine: true,
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(tr('cash_in_hand'),
                                    style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                Text(
                                  Lang.I.money(toNum(r['cash_in_hand'])),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: toNum(r['cash_in_hand']) > 0
                                        ? kRed
                                        : Colors.green.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}

// =====================================================
// রাইডার যোগ / এডিট ফর্ম (সেভ হলে true ফেরত দেয়)
// =====================================================
Future<bool> riderForm(BuildContext context, [Map? rider]) async {
  final name = TextEditingController(text: rider?['name']?.toString() ?? '');
  final phone = TextEditingController(text: rider?['phone']?.toString() ?? '');
  final pass = TextEditingController();
  bool busy = false;

  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: Text(rider == null ? tr('add_rider') : tr('edit_rider')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: InputDecoration(labelText: tr('name'))),
              const SizedBox(height: 10),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr('phone'), hintText: '05XXXXXXXX'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pass,
                decoration: InputDecoration(
                  labelText: rider == null ? tr('password') : tr('password_keep'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('cancel'))),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    setS(() => busy = true);
                    try {
                      await Api.post('riders.php', {
                        'action': 'save',
                        if (rider != null) 'id': rider['id'],
                        'name': name.text.trim(),
                        'phone': phone.text.trim(),
                        'password': pass.text,
                      });
                      if (c.mounted) Navigator.pop(c, true);
                    } catch (e) {
                      setS(() => busy = false);
                      if (c.mounted) showMsg(c, e, error: true);
                    }
                  },
            child: Text(tr('save')),
          ),
        ],
      ),
    ),
  );
  if (ok == true && context.mounted) showMsg(context, 'Rider saved');
  return ok == true;
}

// =====================================================
// একজন রাইডারের বিস্তারিত + টাকা জমা নেওয়া
// =====================================================
class RiderDetailPage extends StatefulWidget {
  final int id;
  const RiderDetailPage({super.key, required this.id});

  @override
  State<RiderDetailPage> createState() => _RiderDetailPageState();
}

class _RiderDetailPageState extends State<RiderDetailPage> {
  Map? _r;
  List<Map> _deposits = [];
  List<Map> _orders = [];
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.get('riders.php', {'id': widget.id});
      if (!mounted) return;
      setState(() {
        _r = d['rider'] as Map;
        _deposits = (d['deposits'] as List).cast<Map>();
        _orders = (d['orders'] as List).cast<Map>();
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _receiveCash() async {
    final cash = toNum(_r!['cash_in_hand']);
    final amount = TextEditingController(text: cash > 0 ? '$cash' : '');
    final note = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('receive_cash')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${tr('cash_in_hand')}: ${Lang.I.money(cash)}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: '${tr('amount')} (${tr('aed')})'),
            ),
            const SizedBox(height: 10),
            TextField(controller: note, decoration: InputDecoration(labelText: tr('note_optional'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('save'))),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await Api.post('riders.php', {
        'action': 'deposit',
        'rider_id': widget.id,
        'amount': amount.text.trim(),
        'note': note.text.trim(),
      });
      if (mounted) showMsg(context, 'Cash received');
      await _load();
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle() async {
    final active = toNum(_r!['is_active']) == 1;
    if (!await confirm(context, active ? tr('disable') : tr('enable'))) return;
    setState(() => _busy = true);
    try {
      await Api.post('riders.php', {'action': 'toggle', 'id': widget.id});
      if (mounted) showMsg(context, active ? 'Rider disabled' : 'Rider activated');
      await _load();
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return Scaffold(
      appBar: AppBar(
        title: Text(r == null ? tr('rider') : '${r['name']}'),
        actions: [
          if (r != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                if (await riderForm(context, r)) _load();
              },
            ),
        ],
      ),
      body: r == null
          ? (_error != null ? ErrorView(error: _error!, onRetry: _load) : const Loading())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  // ---------- হাতের ক্যাশ ----------
                  Card(
                    color: toNum(r['cash_in_hand']) > 0 ? kRed : Colors.green.shade700,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(tr('cash_in_hand'), style: const TextStyle(color: Colors.white70)),
                          const SizedBox(height: 4),
                          Text(
                            Lang.I.money(toNum(r['cash_in_hand'])),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black87,
                              minimumSize: const Size.fromHeight(46),
                            ),
                            onPressed: _busy || toNum(r['cash_in_hand']) <= 0 ? null : _receiveCash,
                            icon: const Icon(Icons.payments_outlined),
                            label: Text(tr('receive_cash')),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ---------- হিসাব ----------
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          title: tr('today_delivered'),
                          value: '${r['today_delivered']}',
                          icon: Icons.check_circle_outline,
                          color: Colors.green.shade700,
                        ),
                      ),
                      Expanded(
                        child: StatCard(
                          title: tr('running'),
                          value: '${r['running']}',
                          icon: Icons.delivery_dining,
                          color: Colors.teal.shade700,
                        ),
                      ),
                      Expanded(
                        child: StatCard(
                          title: tr('today_collected'),
                          value: '${toNum(r['today_collected'])}',
                          icon: Icons.attach_money,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),

                  // ---------- কল + চালু/বন্ধ ----------
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => launchUrl(Uri(scheme: 'tel', path: '${r['phone']}')),
                          icon: const Icon(Icons.call),
                          label: Text('${r['phone']}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor:
                                toNum(r['is_active']) == 1 ? Colors.red.shade700 : Colors.green.shade700,
                          ),
                          onPressed: _busy ? null : _toggle,
                          icon: Icon(toNum(r['is_active']) == 1 ? Icons.block : Icons.check_circle),
                          label: Text(toNum(r['is_active']) == 1 ? tr('disable') : tr('enable')),
                        ),
                      ),
                    ],
                  ),

                  // ---------- টাকা জমার ইতিহাস ----------
                  const SizedBox(height: 16),
                  Text(tr('deposits'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  if (_deposits.isEmpty)
                    const Padding(padding: EdgeInsets.all(12), child: Text('—')),
                  for (final dp in _deposits)
                    ListTile(
                      dense: true,
                      leading: Icon(Icons.south_west, color: Colors.green.shade700),
                      title: Text(Lang.I.money(toNum(dp['amount'])),
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: (dp['note'] ?? '').toString().isEmpty ? null : Text('${dp['note']}'),
                      trailing: Text(shortTime(dp['created_at'])),
                    ),

                  // ---------- শেষ অর্ডারগুলো ----------
                  const SizedBox(height: 16),
                  Text(tr('recent_orders'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  if (_orders.isEmpty)
                    const Padding(padding: EdgeInsets.all(12), child: Text('—')),
                  for (final o in _orders)
                    ListTile(
                      dense: true,
                      title: Text('#${o['order_no']}  •  ${o['customer_name']}'),
                      subtitle: Text(shortTime(o['delivered_at'] ?? o['created_at'])),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(Lang.I.money(toNum(o['total']))),
                          const SizedBox(width: 8),
                          StatusChip('${o['status']}'),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
