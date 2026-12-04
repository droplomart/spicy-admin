import 'package:flutter/material.dart';

import '../api.dart';
import '../lang.dart';
import '../widgets.dart';

// =====================================================
// আইটেমের লিস্ট: সার্চ + ON/OFF
// =====================================================
class ItemsPage extends StatefulWidget {
  const ItemsPage({super.key});

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  final _search = TextEditingController();
  List<Map> _items = [];
  List<Map> _cats = [];
  int _catId = 0;
  String _status = 'all';
  String _q = '';
  bool _loading = true;
  Object? _error;
  final Set<int> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _loadCats();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadCats() async {
    try {
      final d = await Api.get('categories.php');
      if (mounted) setState(() => _cats = (d['categories'] as List).cast<Map>());
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final d = await Api.get('items.php', {
        'q': _q,
        'category_id': _catId > 0 ? _catId : null,
        'status': _status,
      });
      if (!mounted) return;
      setState(() {
        _items = (d['items'] as List).cast<Map>();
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

  Future<void> _toggle(Map item, bool on) async {
    final id = toNum(item['id']).toInt();
    setState(() {
      _busyIds.add(id);
      item['is_available'] = on ? 1 : 0; // সাথে সাথে বদলে দেখাবে
    });
    try {
      await Api.post('items.php', {'action': 'toggle', 'id': id, 'is_available': on ? 1 : 0});
      if (mounted) showMsg(context, on ? 'Item is now available' : 'Item is now hidden');
    } catch (e) {
      if (!mounted) return;
      setState(() => item['is_available'] = on ? 0 : 1); // ভুল হলে আগের অবস্থায়
      showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  Future<void> _edit([Map? item]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ItemEditPage(item: item, cats: _cats)),
    );
    if (changed == true) _load();
  }

  String _priceText(Map item) {
    final vars = (item['variants'] as List).cast<Map>();
    if (vars.isEmpty) return Lang.I.money(toNum(item['price']));
    return vars.map((v) => '${Lang.I.pick(v)} ${toNum(v['price'])}').join('  •  ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _cats.isEmpty ? null : () => _edit(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // ---------- সার্চ ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) {
                _q = v.trim();
                _load();
              },
              decoration: InputDecoration(
                hintText: tr('search_items'),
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
          // ---------- ক্যাটাগরি + ON/OFF ফিল্টার ----------
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _catId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: tr('categories')),
                    items: [
                      DropdownMenuItem(value: 0, child: Text(tr('all'))),
                      for (final c in _cats)
                        DropdownMenuItem(
                          value: toNum(c['id']).toInt(),
                          child: Text(Lang.I.pick(c), overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) {
                      setState(() => _catId = v ?? 0);
                      _load();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: 'all', label: Text(tr('all'))),
                    ButtonSegment(value: 'off', label: Text(tr('off'))),
                  ],
                  selected: {_status},
                  onSelectionChanged: (s) {
                    setState(() => _status = s.first);
                    _load();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          // ---------- লিস্ট ----------
          Expanded(
            child: _loading
                ? const Loading()
                : _error != null
                    ? ErrorView(error: _error!, onRetry: _load)
                    : _items.isEmpty
                        ? EmptyView(text: tr('no_items'), icon: Icons.restaurant_menu)
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.only(bottom: 80),
                              itemCount: _items.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (c, i) {
                                final it = _items[i];
                                final on = toNum(it['is_available']) == 1;
                                final busy = _busyIds.contains(toNum(it['id']).toInt());
                                return ListTile(
                                  onTap: () => _edit(it),
                                  tileColor: on ? null : Colors.grey.shade200,
                                  leading: CircleAvatar(
                                    backgroundColor: on ? kRed : Colors.grey,
                                    child: Text(
                                      '${it['serial_no']}',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  title: Text(
                                    Lang.I.pick(it),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: on ? null : Colors.black45,
                                      decoration: on ? null : TextDecoration.lineThrough,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${Lang.I.pick(it, 'category')}\n${_priceText(it)}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  isThreeLine: true,
                                  trailing: Switch(
                                    value: on,
                                    onChanged: busy ? null : (v) => _toggle(it, v),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

// =====================================================
// আইটেম যোগ / এডিট (নাম, দাম, সাইজ)
// =====================================================
class ItemEditPage extends StatefulWidget {
  final Map? item;
  final List<Map> cats;
  const ItemEditPage({super.key, this.item, required this.cats});

  @override
  State<ItemEditPage> createState() => _ItemEditPageState();
}

class _VarRow {
  final TextEditingController en;
  final TextEditingController ar;
  final TextEditingController price;
  _VarRow(String e, String a, String p)
      : en = TextEditingController(text: e),
        ar = TextEditingController(text: a),
        price = TextEditingController(text: p);
}

class _ItemEditPageState extends State<ItemEditPage> {
  late final TextEditingController _serial;
  late final TextEditingController _nameEn;
  late final TextEditingController _nameAr;
  late final TextEditingController _desc;
  late final TextEditingController _price;
  late int _catId;
  final List<_VarRow> _vars = [];
  bool _busy = false;

  bool get _isNew => widget.item == null;

  @override
  void initState() {
    super.initState();
    final it = widget.item ?? {};
    _serial = TextEditingController(text: it['serial_no']?.toString() ?? '');
    _nameEn = TextEditingController(text: it['name_en']?.toString() ?? '');
    _nameAr = TextEditingController(text: it['name_ar']?.toString() ?? '');
    _desc = TextEditingController(text: it['description']?.toString() ?? '');
    _price = TextEditingController(text: it['price'] != null ? '${toNum(it['price'])}' : '');
    _catId = it['category_id'] != null
        ? toNum(it['category_id']).toInt()
        : toNum(widget.cats.first['id']).toInt();
    for (final v in ((it['variants'] as List?) ?? []).cast<Map>()) {
      _vars.add(_VarRow('${v['name_en'] ?? ''}', '${v['name_ar'] ?? ''}', '${toNum(v['price'])}'));
    }
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await Api.post('items.php', {
        'action': 'save',
        if (!_isNew) 'id': widget.item!['id'],
        'serial_no': _serial.text.trim(),
        'category_id': _catId,
        'name_en': _nameEn.text.trim(),
        'name_ar': _nameAr.text.trim(),
        'description': _desc.text.trim(),
        'price': _price.text.trim(),
        'sort_order': widget.item?['sort_order'] ?? 0,
        'variants': [
          for (final v in _vars)
            {'name_en': v.en.text.trim(), 'name_ar': v.ar.text.trim(), 'price': v.price.text.trim()},
        ],
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (!await confirm(context, Lang.I.pick(widget.item!))) return;
    setState(() => _busy = true);
    try {
      await Api.post('items.php', {'action': 'delete', 'id': widget.item!['id']});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? tr('items') : Lang.I.pick(widget.item!)),
        actions: [
          if (!_isNew)
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: _busy ? null : _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              SizedBox(
                width: 90,
                child: TextField(
                  controller: _serial,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: tr('serial')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _catId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: tr('categories')),
                  items: [
                    for (final c in widget.cats)
                      DropdownMenuItem(
                        value: toNum(c['id']).toInt(),
                        child: Text(Lang.I.pick(c), overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _catId = v ?? _catId),
                ),
              ),
            ],
          ),
          gap,
          TextField(controller: _nameEn, decoration: const InputDecoration(labelText: 'Name (English)')),
          gap,
          TextField(
            controller: _nameAr,
            textDirection: TextDirection.rtl,
            decoration: const InputDecoration(labelText: 'الاسم (عربي)'),
          ),
          gap,
          TextField(controller: _desc, decoration: const InputDecoration(labelText: 'Description')),
          gap,
          if (_vars.isEmpty)
            TextField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: '${tr('amount')} (${tr('aed')})'),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(tr('sizes'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Spacer(),
              TextButton.icon(
                onPressed: () => setState(() => _vars.add(_VarRow('', '', ''))),
                icon: const Icon(Icons.add),
                label: Text(tr('sizes')),
              ),
            ],
          ),
          for (int i = 0; i < _vars.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _vars[i].en,
                      decoration: const InputDecoration(labelText: 'Half / Small'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _vars[i].ar,
                      textDirection: TextDirection.rtl,
                      decoration: const InputDecoration(labelText: 'نص / صغير'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _vars[i].price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: tr('aed')),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                    onPressed: () => setState(() => _vars.removeAt(i)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(tr('save')),
            ),
          ),
        ],
      ),
    );
  }
}
