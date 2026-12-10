import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../lang.dart';
import '../widgets.dart';
import 'printer_page.dart';

// =====================================================
// অর্ডারের লিস্ট
// =====================================================
class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  static const _filters = ['all', 'pending', 'running', 'delivered', 'cancelled'];

  String _status = 'all';
  String _q = '';
  final List<Map> _orders = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
    newOrderTick.addListener(_onNewOrder);
  }

  @override
  void dispose() {
    newOrderTick.removeListener(_onNewOrder);
    _search.dispose();
    super.dispose();
  }

  void _onNewOrder() => _load(silent: true);

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final d = await Api.get('orders.php', {'status': _status, 'q': _q, 'page': 1});
      if (!mounted) return;
      setState(() {
        _orders
          ..clear()
          ..addAll((d['orders'] as List).cast<Map>());
        _page = 1;
        _hasMore = d['has_more'] == true;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (!silent) _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      final d = await Api.get('orders.php', {'status': _status, 'q': _q, 'page': _page + 1});
      if (!mounted) return;
      setState(() {
        _orders.addAll((d['orders'] as List).cast<Map>());
        _page++;
        _hasMore = d['has_more'] == true;
      });
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  String _filterLabel(String f) {
    switch (f) {
      case 'pending':
        return tr('new_orders');
      case 'running':
        return tr('running');
      case 'delivered':
        return tr('delivered');
      case 'cancelled':
        return tr('cancelled');
      default:
        return tr('all');
    }
  }

  Future<void> _open(Map o) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => OrderDetailPage(id: toNum(o['id']).toInt())),
    );
    _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ---------- সার্চ ----------
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) {
              _q = v.trim();
              _load();
            },
            decoration: InputDecoration(
              hintText: tr('search_orders'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _q.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _search.clear();
                        _q = '';
                        _load();
                      },
                    ),
            ),
          ),
        ),
        // ---------- ফিল্টার ----------
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              for (final f in _filters)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(_filterLabel(f)),
                    selected: _status == f,
                    onSelected: (_) {
                      setState(() => _status = f);
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        // ---------- লিস্ট ----------
        Expanded(
          child: _loading
              ? const Loading()
              : _error != null
                  ? ErrorView(error: _error!, onRetry: _load)
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: _orders.isEmpty
                          ? ListView(children: [
                              const SizedBox(height: 80),
                              EmptyView(text: tr('no_orders'), icon: Icons.receipt_long),
                            ])
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                              itemCount: _orders.length + (_hasMore ? 1 : 0),
                              itemBuilder: (c, i) {
                                if (i == _orders.length) {
                                  return Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: _loadingMore
                                        ? const Loading()
                                        : OutlinedButton(
                                            onPressed: _loadMore,
                                            child: Text(tr('load_more')),
                                          ),
                                  );
                                }
                                return _OrderCard(o: _orders[i], onTap: () => _open(_orders[i]));
                              },
                            ),
                    ),
        ),
      ],
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Map o;
  final VoidCallback onTap;
  const _OrderCard({required this.o, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final status = '${o['status']}';
    final isNew = status == 'pending';
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isNew
            ? BorderSide(color: Colors.orange.shade700, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('#${o['order_no']}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(width: 8),
                  StatusChip(status),
                  const Spacer(),
                  Text(shortTime(o['created_at']),
                      style: const TextStyle(color: Colors.black54)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 18, color: Colors.black54),
                  const SizedBox(width: 4),
                  Expanded(child: Text('${o['customer_name']}  •  ${o['phone']}')),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 18, color: Colors.black54),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text('${o['address']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('${tr('items')}: ${o['item_count'] ?? '-'}',
                      style: const TextStyle(color: Colors.black54)),
                  const SizedBox(width: 12),
                  if (o['rider_name'] != null) ...[
                    const Icon(Icons.delivery_dining, size: 18, color: Colors.teal),
                    const SizedBox(width: 2),
                    Text('${o['rider_name']}', style: const TextStyle(color: Colors.teal)),
                  ],
                  const Spacer(),
                  Text(
                    Lang.I.money(toNum(o['total'])),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: kRed),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================
// একটা অর্ডারের বিস্তারিত
// =====================================================
class OrderDetailPage extends StatefulWidget {
  final int id;
  const OrderDetailPage({super.key, required this.id});

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  Map? _o;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.get('orders.php', {'id': widget.id});
      if (!mounted) return;
      setState(() {
        _o = d as Map;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _setStatus(String status) async {
    if (status == 'cancelled' && !await confirm(context, tr('cancel_order'))) return;
    setState(() => _busy = true);
    try {
      final d = await Api.post('orders.php', {'action': 'status', 'id': widget.id, 'status': status});
      if (!mounted) return;
      setState(() => _o = d as Map);
      showMsg(context, 'Status updated');
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _assignRider() async {
    List<Map> riders;
    try {
      final d = await Api.get('riders.php');
      riders = (d['riders'] as List).cast<Map>().where((r) => toNum(r['is_active']) == 1).toList();
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
      return;
    }
    if (!mounted) return;

    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (c) => SafeArea(
        child: riders.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(tr('no_riders'), textAlign: TextAlign.center),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(tr('choose_rider'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                  for (final r in riders)
                    ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.delivery_dining)),
                      title: Text('${r['name']}'),
                      subtitle: Text('${tr('running')}: ${r['running']}   •   '
                          '${tr('cash_in_hand')}: ${Lang.I.money(toNum(r['cash_in_hand']))}'),
                      selected: toNum(r['id']) == toNum(_o?['rider_id']),
                      onTap: () => Navigator.pop(c, toNum(r['id']).toInt()),
                    ),
                ],
              ),
      ),
    );
    if (picked == null) return;

    setState(() => _busy = true);
    try {
      final d = await Api.post('orders.php', {'action': 'assign', 'id': widget.id, 'rider_id': picked});
      if (!mounted) return;
      setState(() => _o = d as Map);
      showMsg(context, 'Rider assigned');
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _call(String phone) async {
    await launchUrl(Uri(scheme: 'tel', path: phone));
  }

  Future<void> _openMap() async {
    final o = _o!;
    final lat = o['lat'];
    final lng = o['lng'];
    final query = (lat != null && lng != null) ? '$lat,$lng' : '${o['address']}';
    final uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// এখনকার স্ট্যাটাস অনুযায়ী বোতাম
  List<Widget> _actions() {
    final s = '${_o!['status']}';
    final hasRider = _o!['rider_id'] != null;
    final btns = <Widget>[];

    Widget main(String label, IconData icon, Color color, VoidCallback onTap) => FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            minimumSize: const Size.fromHeight(48),
          ),
          onPressed: _busy ? null : onTap,
          icon: Icon(icon),
          label: Text(label),
        );

    if (s == 'pending') {
      btns.add(main(tr('accept'), Icons.check, Colors.green.shade700, () => _setStatus('accepted')));
    }
    if (s == 'accepted') {
      btns.add(main(tr('start_cooking'), Icons.local_fire_department, Colors.purple.shade600,
          () => _setStatus('cooking')));
    }
    if ((s == 'accepted' || s == 'cooking') && hasRider) {
      btns.add(main(tr('send_out'), Icons.delivery_dining, Colors.teal.shade700,
          () => _setStatus('on_the_way')));
    }
    if (s == 'on_the_way') {
      btns.add(main(tr('mark_delivered'), Icons.done_all, Colors.green.shade800,
          () => _setStatus('delivered')));
    }
    if (s == 'pending' || s == 'accepted' || s == 'cooking') {
      btns.add(OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: _busy ? null : _assignRider,
        icon: const Icon(Icons.delivery_dining),
        label: Text(hasRider ? tr('change_rider') : tr('assign_rider')),
      ));
    }
    if (s != 'delivered' && s != 'cancelled') {
      btns.add(TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
        onPressed: _busy ? null : () => _setStatus('cancelled'),
        icon: const Icon(Icons.close),
        label: Text(tr('cancel_order')),
      ));
    }
    return btns;
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    return Scaffold(
      appBar: AppBar(
        title: Text(o == null ? tr('order') : '#${o['order_no']}'),
        actions: [if (o != null) PrintButton(order: o)],
      ),
      body: o == null
          ? (_error != null ? ErrorView(error: _error!, onRetry: _load) : const Loading())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  // ---------- স্ট্যাটাস ----------
                  Row(
                    children: [
                      StatusChip('${o['status']}'),
                      const Spacer(),
                      Text(shortTime(o['created_at']),
                          style: const TextStyle(color: Colors.black54)),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // ---------- কাস্টমার ----------
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('customer'), style: const TextStyle(color: Colors.black54)),
                          const SizedBox(height: 4),
                          Text('${o['customer_name']}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          Text('${o['phone']}'),
                          const SizedBox(height: 8),
                          Text('${o['address']}'),
                          if ((o['note'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text('${tr('note')}: ${o['note']}'),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _call('${o['phone']}'),
                                  icon: const Icon(Icons.call),
                                  label: Text(tr('call')),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _openMap,
                                  icon: const Icon(Icons.map_outlined),
                                  label: Text(tr('map')),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ---------- রাইডার ----------
                  if (o['rider_name'] != null)
                    Card(
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.delivery_dining)),
                        title: Text('${o['rider_name']}'),
                        subtitle: Text(tr('rider')),
                        trailing: IconButton(
                          icon: const Icon(Icons.call, color: Colors.green),
                          onPressed: () => _call('${o['rider_phone']}'),
                        ),
                      ),
                    ),

                  // ---------- আইটেম ----------
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          for (final i in (o['items'] as List).cast<Map>())
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: kRed,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text('${i['qty']}×',
                                        style: const TextStyle(
                                            color: Colors.white, fontWeight: FontWeight.bold)),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(Lang.I.pick(i, 'item_name'),
                                            style: const TextStyle(fontWeight: FontWeight.w600)),
                                        if (i['variant_en'] != null)
                                          Text(Lang.I.pick(i, 'variant'),
                                              style: const TextStyle(color: Colors.black54)),
                                      ],
                                    ),
                                  ),
                                  Text(Lang.I.money(toNum(i['line_total']))),
                                ],
                              ),
                            ),
                          const Divider(),
                          _sumRow(tr('subtotal'), toNum(o['subtotal'])),
                          _sumRow(tr('delivery_fee'), toNum(o['delivery_fee'])),
                          _sumRow(tr('total'), toNum(o['total']), bold: true),
                          const SizedBox(height: 4),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Chip(
                              avatar: const Icon(Icons.money, size: 18),
                              label: Text(tr('cod')),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // ---------- বোতাম ----------
                  for (final b in _actions())
                    Padding(padding: const EdgeInsets.only(bottom: 8), child: b),
                  if (_busy) const Loading(),
                ],
              ),
            ),
    );
  }

  Widget _sumRow(String label, num v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
            const Spacer(),
            Text(
              Lang.I.money(v),
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                fontSize: bold ? 18 : 14,
                color: bold ? kRed : null,
              ),
            ),
          ],
        ),
      );
}
