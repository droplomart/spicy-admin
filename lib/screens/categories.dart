import 'package:flutter/material.dart';

import '../api.dart';
import '../lang.dart';
import '../widgets.dart';

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  List<Map> _cats = [];
  bool _loading = true;
  Object? _error;
  final Set<int> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.get('categories.php');
      if (!mounted) return;
      setState(() {
        _cats = (d['categories'] as List).cast<Map>();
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

  Future<void> _toggle(Map c) async {
    final id = toNum(c['id']).toInt();
    final wasOn = toNum(c['is_active']) == 1;
    setState(() {
      _busyIds.add(id);
      c['is_active'] = wasOn ? 0 : 1;
    });
    try {
      await Api.post('categories.php', {'action': 'toggle', 'id': id});
      if (mounted) showMsg(context, wasOn ? 'Category is now hidden' : 'Category is now visible');
    } catch (e) {
      if (!mounted) return;
      setState(() => c['is_active'] = wasOn ? 1 : 0);
      showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  Future<void> _edit([Map? cat]) async {
    final en = TextEditingController(text: cat?['name_en']?.toString() ?? '');
    final ar = TextEditingController(text: cat?['name_ar']?.toString() ?? '');
    final sort = TextEditingController(text: cat?['sort_order']?.toString() ?? '');
    bool busy = false;

    final changed = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: Text(cat == null ? tr('categories') : Lang.I.pick(cat)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: en, decoration: const InputDecoration(labelText: 'Name (English)')),
                const SizedBox(height: 10),
                TextField(
                  controller: ar,
                  textDirection: TextDirection.rtl,
                  decoration: const InputDecoration(labelText: 'الاسم (عربي)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: sort,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Sort order (1, 2, 3...)'),
                ),
              ],
            ),
          ),
          actions: [
            if (cat != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                onPressed: busy
                    ? null
                    : () async {
                        if (!await confirm(c, Lang.I.pick(cat))) return;
                        setS(() => busy = true);
                        try {
                          await Api.post('categories.php', {'action': 'delete', 'id': cat['id']});
                          if (c.mounted) Navigator.pop(c, true);
                        } catch (e) {
                          setS(() => busy = false);
                          if (c.mounted) showMsg(c, e, error: true);
                        }
                      },
                child: const Icon(Icons.delete_outline),
              ),
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('cancel'))),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      setS(() => busy = true);
                      try {
                        await Api.post('categories.php', {
                          'action': 'save',
                          if (cat != null) 'id': cat['id'],
                          'name_en': en.text.trim(),
                          'name_ar': ar.text.trim(),
                          'sort_order': int.tryParse(sort.text.trim()) ?? 0,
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
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _edit(),
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Loading()
          : _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: _cats.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final c = _cats[i];
                      final on = toNum(c['is_active']) == 1;
                      final off = toNum(c['off_count']);
                      return ListTile(
                        onTap: () => _edit(c),
                        tileColor: on ? null : Colors.grey.shade200,
                        leading: CircleAvatar(
                          backgroundColor: on ? kRed : Colors.grey,
                          child: Text('${c['sort_order']}',
                              style: const TextStyle(color: Colors.white, fontSize: 12)),
                        ),
                        title: Text(
                          Lang.I.pick(c),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: on ? null : Colors.black45,
                          ),
                        ),
                        subtitle: Text(
                          '${tr('items')}: ${c['item_count']}'
                          '${off > 0 ? '   •   ${tr('off')}: $off' : ''}'
                          '${on ? '' : '   •   ${tr('hidden_cat')}'}',
                        ),
                        trailing: Switch(
                          value: on,
                          onChanged: _busyIds.contains(toNum(c['id']).toInt())
                              ? null
                              : (_) => _toggle(c),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
