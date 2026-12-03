import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kurir_sikepal_app/core/printing/escpos.dart';
import 'package:kurir_sikepal_app/core/printing/nota_builder.dart';
import 'package:kurir_sikepal_app/core/utils/image_stamp.dart';
import 'package:kurir_sikepal_app/main.dart';
import 'package:kurir_sikepal_app/models/order_model.dart';

/// Ambil baris teks yang tercetak (buang perintah ESC/POS).
List<String> _lines(List<int> bytes) {
  final out = <int>[];
  for (var i = 0; i < bytes.length; i++) {
    final b = bytes[i];
    if (b == 0x1B || b == 0x1D) {
      // ESC @ (2 byte), ESC a/E n & GS ! n (3 byte), GS V B 0 (4 byte)
      final cmd = bytes[i + 1];
      i += cmd == 0x40 ? 1 : (cmd == 0x56 ? 3 : 2);
      continue;
    }
    out.add(b);
  }
  return ascii.decode(out).split('\n');
}

Order _order() => Order.fromJson({
      'id': 'ckxyzorder12345678',
      'date': '2026-12-03T00:00:00.000Z',
      'status': 'DRAFT',
      'courierId': 'c1',
      'name': 'Order',
      'totalQuantity': 25,
      'shippedQuantity': 25,
      'price': 7000,
      'totalAmount': 175000,
      'remaining': 0,
      'paymentStatus': 'UNPAID',
      'store': {'id': 's1', 'name': 'SDN Cibinong 01 Kabupaten Bogor'},
      'items': [
        {
          'id': 'i1',
          'quantity': 10,
          'product': {'name': 'Ayam Pedas'}
        },
        {
          'id': 'i2',
          'quantity': 15,
          'product': {'name': 'Tuna Pedas'}
        },
      ],
    });

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  test('Baris kiri-kanan pas selebar kertas', () {
    final p = EscPos(width: 32)..row('TOTAL', 'Rp 175.000');
    final line = _lines(p.bytes).first;
    expect(line.length, 32);
    expect(line, startsWith('TOTAL'));
    expect(line, endsWith('Rp 175.000'));
  });

  test('Karakter non-ASCII diganti, spasi Rupiah aman', () {
    expect(EscPos.encode('Rp 7.000'), ascii.encode('Rp 7.000'));
    expect(EscPos.encode('é'), [0x3F]);
  });

  test('Nota 58mm: isi seperti invoice & tidak melebihi lebar', () {
    final lines = _lines(NotaBuilder.build(_order(),
        width: 32, courierName: 'Budi', printedAt: DateTime(2026, 12, 3)));
    final text = lines.join('\n');

    expect(text, contains('SIKEPAL APP'));
    expect(text, contains('NOTA PENGIRIMAN'));
    expect(text, contains('Kurir : Budi'));
    expect(text, contains('SDN CIBINONG 01'));
    // Urutan produk mengikuti aplikasi: Tuna Pedas sebelum Ayam Pedas
    expect(text.indexOf('TUNA PEDAS'), lessThan(text.indexOf('AYAM PEDAS')));
    expect(text, contains('15 x Rp'));
    expect(lines.any((l) => l.startsWith('TOTAL') && l.contains('175.000')),
        isTrue);
    expect(text, contains('25 pcs'));
    for (final l in lines) {
      expect(l.length, lessThanOrEqualTo(32), reason: l);
    }
  });

  test('Nota 80mm memakai 48 kolom', () {
    final lines = _lines(NotaBuilder.build(_order(), width: 48));
    expect(lines.where((l) => l.length == 48), isNotEmpty);
    for (final l in lines) {
      expect(l.length, lessThanOrEqualTo(48));
    }
  });

  test('Stempel foto selalu WIB, apa pun zona waktu HP', () {
    final t = DateTime.utc(2026, 12, 3, 20, 30); // 03:30 WIB besok
    final w = ImageStamp.wib(t);
    expect([w.day, w.hour, w.minute], [4, 3, 30]);
    expect(ImageStamp.zoneLabel, contains('WIB'));
  });

  testWidgets('Tombol bawah tidak tertutup tombol navigasi HP',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.view.viewPadding = const FakeViewPadding(bottom: 144); // 48dp
    tester.view.padding = const FakeViewPadding(bottom: 144);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => SystemNavInset(child: child!),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => const Align(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    height: 40,
                    child: Text('SIMPAN', key: Key('btn')),
                  ),
                ),
              ),
              child: const Text('buka'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();

    // Layar 800dp, navigasi 48dp → tombol harus di atas y = 752
    final bottom = tester.getBottomLeft(find.byKey(const Key('btn'))).dy;
    expect(bottom, lessThanOrEqualTo(800 - 48));
  });
}
