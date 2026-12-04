import 'package:flutter/material.dart';

import '../api.dart';
import '../lang.dart';
import '../widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _fee = TextEditingController();
  final _min = TextEditingController();
  final _curPass = TextEditingController();
  final _newPass = TextEditingController();
  bool _open = true;
  bool _loading = true;
  bool _saving = false;
  bool _savingPass = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _fee, _min, _curPass, _newPass]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final d = await Api.get('settings.php');
      if (!mounted) return;
      setState(() {
        _name.text = '${d['shop_name'] ?? ''}';
        _phone.text = '${d['shop_phone'] ?? ''}';
        _fee.text = '${toNum(d['delivery_fee'])}';
        _min.text = '${toNum(d['min_order'])}';
        _open = toNum(d['shop_open']) == 1;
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

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await Api.post('settings.php', {
        'action': 'save',
        'shop_name': _name.text.trim(),
        'shop_phone': _phone.text.trim(),
        'delivery_fee': _fee.text.trim(),
        'min_order': _min.text.trim(),
        'shop_open': _open ? 1 : 0,
      });
      if (mounted) showMsg(context, 'Settings saved');
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePass() async {
    setState(() => _savingPass = true);
    try {
      await Api.post('settings.php', {
        'action': 'password',
        'current_password': _curPass.text,
        'new_password': _newPass.text,
      });
      _curPass.clear();
      _newPass.clear();
      if (mounted) showMsg(context, 'Password changed');
    } catch (e) {
      if (mounted) showMsg(context, e, error: true);
    } finally {
      if (mounted) setState(() => _savingPass = false);
    }
  }

  Widget _section(String title, IconData icon, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, color: kRed),
                  const SizedBox(width: 8),
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Loading();
    if (_error != null) return ErrorView(error: _error!, onRetry: _load);

    const gap = SizedBox(height: 12);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // ---------- ভাষা ----------
        _section(tr('language'), Icons.language, [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'en', label: Text('English')),
              ButtonSegment(value: 'ar', label: Text('العربية')),
            ],
            selected: {Lang.I.code},
            onSelectionChanged: (s) => Lang.I.setLang(s.first),
          ),
        ]),

        // ---------- দোকান ----------
        _section(tr('settings'), Icons.storefront, [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _open,
            activeColor: Colors.green.shade700,
            title: Text(
              tr(_open ? 'shop_open' : 'shop_closed'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _open ? Colors.green.shade800 : Colors.red.shade800,
              ),
            ),
            onChanged: (v) => setState(() => _open = v),
          ),
          gap,
          TextField(controller: _name, decoration: InputDecoration(labelText: tr('shop_name'))),
          gap,
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: tr('shop_phone')),
          ),
          gap,
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _fee,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: tr('delivery_fee'),
                    suffixText: tr('aed'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _min,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: tr('min_order'),
                    suffixText: tr('aed'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(tr('save')),
            ),
          ),
        ]),

        // ---------- পাসওয়ার্ড ----------
        _section(tr('change_password'), Icons.lock_outline, [
          TextField(
            controller: _curPass,
            obscureText: true,
            decoration: InputDecoration(labelText: tr('current_password')),
          ),
          gap,
          TextField(
            controller: _newPass,
            obscureText: true,
            decoration: InputDecoration(labelText: tr('new_password')),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _savingPass ? null : _changePass,
              icon: const Icon(Icons.key),
              label: Text(tr('change_password')),
            ),
          ),
        ]),

        const SizedBox(height: 12),
        Center(
          child: Text(
            'Spicy Admin v1.0  •  ${Api.username ?? ''}',
            style: const TextStyle(color: Colors.black45, fontSize: 12),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
