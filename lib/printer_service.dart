import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'api.dart';
import 'receipt.dart';
import 'widgets.dart';

/// Bluetooth printer + automatic printing of new orders
class PrinterService extends ChangeNotifier {
  PrinterService._();
  static final PrinterService I = PrinterService._();

  String mac = '';
  String name = '';
  int cols = 32; // 32 = 58mm, 48 = 80mm
  int copies = 1;
  bool auto = true;
  bool problem = false;

  int _lastId = -1; // -1 = start from the next new order
  bool _running = false;
  Map _shop = {};
  Future<void> _queue = Future.value();

  bool get hasPrinter => mac.isNotEmpty;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    mac = p.getString('pr_mac') ?? '';
    name = p.getString('pr_name') ?? '';
    cols = p.getInt('pr_cols') ?? 32;
    copies = p.getInt('pr_copies') ?? 1;
    auto = p.getBool('pr_auto') ?? true;
    _lastId = p.getInt('pr_last') ?? -1;
    await _screen();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('pr_mac', mac);
    await p.setString('pr_name', name);
    await p.setInt('pr_cols', cols);
    await p.setInt('pr_copies', copies);
    await p.setBool('pr_auto', auto);
    await p.setInt('pr_last', _lastId);
    await _screen();
    notifyListeners();
  }

  /// Keep the screen on while automatic printing is on
  Future<void> _screen() async {
    try {
      await WakelockPlus.toggle(enable: hasPrinter && auto);
    } catch (_) {}
  }

  Future<void> choose(String newMac, String newName) async {
    if (!hasPrinter) _lastId = -1;
    mac = newMac;
    name = newName;
    problem = false;
    await _disconnect();
    await _save();
  }

  Future<void> setAuto(bool v) async {
    if (v && !auto) _lastId = -1;
    auto = v;
    await _save();
  }

  Future<void> setCols(int v) async {
    cols = v;
    await _save();
  }

  Future<void> setCopies(int v) async {
    copies = v;
    await _save();
  }

  Future<void> _permissions() async {
    await [Permission.bluetoothConnect, Permission.bluetoothScan].request();
  }

  /// Printers already paired in the phone's Bluetooth settings
  Future<List<BluetoothInfo>> paired() async {
    await _permissions();
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw ApiException('Please turn on Bluetooth');
    }
    return PrintBluetoothThermal.pairedBluetooths;
  }

  Future<void> _disconnect() async {
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {}
  }

  Future<bool> _send(List<int> data) async {
    if (!hasPrinter) return false;
    try {
      var on = await PrintBluetoothThermal.connectionStatus;
      if (!on) on = await PrintBluetoothThermal.connect(macPrinterAddress: mac);
      if (on && await PrintBluetoothThermal.writeBytes(data)) return true;
    } catch (_) {}
    await _disconnect(); // next try starts with a new connection
    return false;
  }

  /// One print job at a time
  Future<bool> printBytes(List<int> data) {
    final done = Completer<bool>();
    _queue = _queue.then((_) async {
      final ok = await _send(data);
      if (problem == ok) {
        problem = !ok;
        notifyListeners();
      }
      done.complete(ok);
    });
    return done.future;
  }

  Future<bool> printOrder(Map order, {int times = 1}) async {
    try {
      _shop = await Api.get('settings.php') as Map;
    } catch (_) {} // use the last known shop name
    final data = await buildReceipt(order, _shop, cols);
    for (var i = 0; i < times; i++) {
      if (!await printBytes(data)) return false;
    }
    return true;
  }

  Future<void> _setLast(int id) async {
    _lastId = id;
    final p = await SharedPreferences.getInstance();
    await p.setInt('pr_last', id);
  }

  /// Called every 10 seconds. An order that could not print is tried again.
  Future<void> autoRun() async {
    if (_running || !auto || !hasPrinter || !Api.isLoggedIn) return;
    _running = true;
    try {
      final fresh = <int>[];
      var page = 1;
      var more = true;
      while (more && page <= 5) {
        final d = await Api.get('orders.php', {'status': 'all', 'page': page});
        final ids = (d['orders'] as List).map((o) => toNum(o['id']).toInt()).toList();
        if (page == 1) {
          final newest = ids.isEmpty ? 0 : ids.first;
          if (_lastId < 0 || newest < _lastId) {
            await _setLast(newest);
            return;
          }
        }
        for (final id in ids) {
          if (id <= _lastId) {
            more = false;
            break;
          }
          fresh.add(id);
        }
        if (d['has_more'] != true) more = false;
        page++;
      }

      for (final id in fresh.reversed) {
        if (!auto || !hasPrinter) return;
        final o = await Api.get('orders.php', {'id': id}) as Map;
        final closed = o['status'] == 'cancelled' || o['status'] == 'delivered';
        if (!closed && !await printOrder(o, times: copies)) return;
        await _setLast(id);
      }
    } catch (_) {
      // no internet: try again next time
    } finally {
      _running = false;
    }
  }
}
