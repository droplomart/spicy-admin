import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../lang.dart';
import '../printer_service.dart';
import '../receipt.dart';
import '../widgets.dart';

const _failText = 'Could not print. Check that the printer is on, near the phone and has paper.';

/// Top bar icon: green = ready, red = problem, hidden = no printer
class PrinterIcon extends StatelessWidget {
  final VoidCallback onTap;
  const PrinterIcon({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: PrinterService.I,
        builder: (context, _) {
          final s = PrinterService.I;
          if (!s.hasPrinter) return const SizedBox.shrink();
          return IconButton(
            tooltip: tr(s.problem ? 'Printer problem' : 'Printer'),
            onPressed: onTap,
            icon: Badge(
              isLabelVisible: s.problem,
              label: const Text('!'),
              backgroundColor: Colors.black,
              child: Icon(s.problem ? Icons.print_disabled : Icons.print),
            ),
          );
        },
      );
}

/// Print button on the order page
class PrintButton extends StatefulWidget {
  final Map order;
  const PrintButton({super.key, required this.order});

  @override
  State<PrintButton> createState() => _PrintButtonState();
}

class _PrintButtonState extends State<PrintButton> {
  bool _busy = false;

  Future<void> _print() async {
    if (!PrinterService.I.hasPrinter) {
      showMsg(context, 'Choose a printer first: Menu > Printer', error: true);
      return;
    }
    setState(() => _busy = true);
    final ok = await PrinterService.I.printOrder(widget.order);
    if (!mounted) return;
    setState(() => _busy = false);
    showMsg(context, ok ? 'Printed' : _failText, error: !ok);
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tr('Print receipt'),
        onPressed: _busy ? null : _print,
        icon: const Icon(Icons.print),
      );
}

class PrinterPage extends StatefulWidget {
  const PrinterPage({super.key});

  @override
  State<PrinterPage> createState() => _PrinterPageState();
}

class _PrinterPageState extends State<PrinterPage> {
  final _s = PrinterService.I;
  List<BluetoothInfo> _list = [];
  Object? _error;
  bool _loading = true;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _list = await _s.paired();
      _error = null;
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _test() async {
    setState(() => _testing = true);
    final ok = await _s.printBytes(await buildTest(_s.cols));
    if (!mounted) return;
    setState(() => _testing = false);
    showMsg(context, ok ? 'Printed' : _failText, error: !ok);
  }

  @override
  Widget build(BuildContext context) {
    const title = TextStyle(fontWeight: FontWeight.bold, fontSize: 16);
    return AnimatedBuilder(
      animation: _s,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_s.problem)
            Card(
              color: Colors.red.shade50,
              child: ListTile(
                leading: const Icon(Icons.print_disabled, color: Colors.red),
                title: Text(tr(_failText)),
              ),
            ),
          Text(tr('Choose printer'), style: title),
          const SizedBox(height: 4),
          Text(tr('First pair the printer in the phone Bluetooth settings.')),
          const SizedBox(height: 8),
          if (_loading)
            const Loading()
          else if (_error != null)
            ErrorView(error: _error!, onRetry: _load)
          else if (_list.isEmpty)
            EmptyView(text: tr('No paired devices found'), icon: Icons.bluetooth_disabled)
          else
            for (final d in _list)
              Card(
                child: ListTile(
                  leading: Icon(
                    d.macAdress == _s.mac ? Icons.check_circle : Icons.print_outlined,
                    color: d.macAdress == _s.mac ? Colors.green : null,
                  ),
                  title: Text(d.name.isEmpty ? d.macAdress : d.name),
                  subtitle: Text(d.macAdress),
                  onTap: () => _s.choose(d.macAdress, d.name),
                ),
              ),
          if (!_loading && _error == null)
            TextButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: Text(tr('Refresh list')),
            ),
          const Divider(height: 32),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Print new orders automatically')),
            subtitle: Text(tr('Keep this app open. The screen stays on.')),
            value: _s.auto,
            onChanged: _s.setAuto,
          ),
          const SizedBox(height: 12),
          Text(tr('Paper size'), style: title),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 32, label: Text('58 mm')),
              ButtonSegment(value: 48, label: Text('80 mm')),
            ],
            selected: {_s.cols},
            onSelectionChanged: (v) => _s.setCols(v.first),
          ),
          const SizedBox(height: 16),
          Text(tr('Copies'), style: title),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 1, label: Text('1')),
              ButtonSegment(value: 2, label: Text('2')),
              ButtonSegment(value: 3, label: Text('3')),
            ],
            selected: {_s.copies},
            onSelectionChanged: (v) => _s.setCopies(v.first),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: !_s.hasPrinter || _testing ? null : _test,
              icon: const Icon(Icons.print),
              label: Text(tr('Test print')),
            ),
          ),
        ],
      ),
    );
  }
}
