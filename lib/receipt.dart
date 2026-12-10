import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'widgets.dart';

/// ESC/POS receipt builder for 58mm / 80mm thermal printers
class Receipt {
  final int cols; // 32 = 58mm, 48 = 80mm
  final List<int> bytes = [0x1B, 0x40];

  Receipt(this.cols);

  static const _swap = {
    0x2022: '-', 0x2013: '-', 0x2014: '-', 0x00D7: 'x', //
    0x2018: "'", 0x2019: "'", 0x201C: '"', 0x201D: '"', 0x00A0: ' ',
  };

  static bool _plain(int c) => c == 10 || (c >= 32 && c < 127);

  static bool isPlain(String s) =>
      s.runes.every((c) => _plain(c) || _swap.containsKey(c));

  static String clean(String s) {
    final b = StringBuffer();
    for (final c in s.runes) {
      if (_plain(c)) {
        b.writeCharCode(c);
      } else {
        b.write(_swap[c] ?? '');
      }
    }
    return b.toString();
  }

  static List<String> wrap(String s, int width) {
    final out = <String>[];
    for (final para in clean(s).split('\n')) {
      var line = '';
      for (var word in para.split(' ')) {
        if (word.isEmpty) continue;
        while (word.length > width) {
          if (line.isNotEmpty) {
            out.add(line);
            line = '';
          }
          out.add(word.substring(0, width));
          word = word.substring(width);
        }
        if (line.isEmpty) {
          line = word;
        } else if (line.length + 1 + word.length <= width) {
          line = '$line $word';
        } else {
          out.add(line);
          line = word;
        }
      }
      out.add(line);
    }
    return out;
  }

  void _style({bool center = false, bool b = false, int size = 0}) {
    bytes.addAll([0x1B, 0x61, center ? 1 : 0]);
    bytes.addAll([0x1B, 0x45, b ? 1 : 0]);
    bytes.addAll([0x1D, 0x21, size]);
  }

  void _out(String s) {
    bytes.addAll(s.codeUnits);
    bytes.add(0x0A);
  }

  void text(String s,
      {bool center = false, bool b = false, bool big = false, bool tall = false}) {
    _style(center: center, b: b, size: big ? 0x11 : (tall ? 0x01 : 0));
    for (final l in wrap(s, big ? cols ~/ 2 : cols)) {
      _out(l);
    }
    _style();
  }

  void line() => text('-' * cols);

  void row(String left, String right, {bool b = false, bool tall = false}) {
    final r = clean(right);
    final lines = wrap(left, cols - r.length - 1);
    _style(b: b, size: tall ? 0x01 : 0);
    for (var i = 0; i < lines.length; i++) {
      _out(i == lines.length - 1 ? lines[i].padRight(cols - r.length) + r : lines[i]);
    }
    _style();
  }

  /// Arabic and other scripts are printed as a picture
  Future<void> any(String s, {bool center = false, bool b = false}) async {
    if (isPlain(s)) return text(s, center: center, b: b);
    final w = cols >= 48 ? 576 : 384;
    final rtl = RegExp(r'[\u0590-\u08FF]').hasMatch(s);
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: Colors.black,
          fontSize: 28,
          fontWeight: b ? FontWeight.bold : FontWeight.w500,
        ),
      ),
      textAlign: center ? TextAlign.center : TextAlign.start,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    )..layout(minWidth: w.toDouble(), maxWidth: w.toDouble());
    final h = tp.height.ceil() + 4;

    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.drawRect(
        Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = Colors.white);
    tp.paint(canvas, Offset.zero);
    final img = await rec.endRecording().toImage(w, h);
    final ByteData? px = await img.toByteData();
    if (px == null) return;

    final rb = w ~/ 8;
    for (var top = 0; top < h; top += 64) {
      final n = h - top < 64 ? h - top : 64;
      bytes.addAll([0x1D, 0x76, 0x30, 0, rb & 255, rb >> 8, n & 255, n >> 8]);
      for (var y = top; y < top + n; y++) {
        for (var x = 0; x < rb; x++) {
          var v = 0;
          for (var bit = 0; bit < 8; bit++) {
            if (px.getUint8((y * w + x * 8 + bit) * 4) < 140) v |= 0x80 >> bit;
          }
          bytes.add(v);
        }
      }
    }
  }

  void cut() {
    bytes.addAll([0x1B, 0x64, 4]);
    bytes.addAll([0x1D, 0x56, 0x42, 0]);
  }
}

String _m(dynamic v) => toNum(v).toStringAsFixed(2);

String _date(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}');
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

Future<List<int>> buildReceipt(Map o, Map shop, int cols) async {
  final p = Receipt(cols);
  final name = '${shop['shop_name'] ?? ''}'.trim();
  final phone = '${shop['shop_phone'] ?? ''}'.trim();

  if (name.isNotEmpty) await p.any(name, center: true, b: true);
  if (phone.isNotEmpty) p.text('Tel: $phone', center: true);
  p.text('#${o['order_no']}', center: true, b: true, big: true);
  p.text(_date(o['created_at']), center: true);
  p.line();

  await p.any('${o['customer_name']}', b: true);
  p.text('${o['phone']}');
  await p.any('${o['address']}');
  final note = '${o['note'] ?? ''}'.trim();
  if (note.isNotEmpty) {
    p.line();
    p.text('NOTE:', b: true, tall: true);
    await p.any(note, b: true);
  }
  p.line();

  for (final i in (o['items'] as List).cast<Map>()) {
    final size = '${i['variant_en'] ?? ''}'.trim();
    final title = '${i['qty']} x ${i['item_name']}${size.isEmpty ? '' : ' ($size)'}';
    if (Receipt.isPlain(title)) {
      p.row(title, _m(i['line_total']), b: true, tall: true);
    } else {
      await p.any(title, b: true);
      p.row('', _m(i['line_total']), b: true);
    }
  }
  p.line();

  p.row('Subtotal', _m(o['subtotal']));
  p.row('Delivery', _m(o['delivery_fee']));
  p.row('TOTAL', 'AED ${_m(o['total'])}', b: true, tall: true);
  if ('${o['payment_method'] ?? 'cod'}' == 'cod') {
    p.text('CASH ON DELIVERY', center: true, b: true);
  }
  p.text('Thank you!', center: true);
  p.cut();
  return p.bytes;
}

Future<List<int>> buildTest(int cols) async {
  final p = Receipt(cols);
  p.text('PRINTER TEST', center: true, b: true, big: true);
  p.line();
  p.row('Paper', cols == 32 ? '58mm' : '80mm');
  p.text('The dashed line must fit on one line.');
  await p.any('اختبار الطباعة', center: true, b: true);
  p.text('OK', center: true, b: true, big: true);
  p.cut();
  return p.bytes;
}
