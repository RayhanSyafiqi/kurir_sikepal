import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:kurir_sikepal_app/core/utils/formatters.dart';
import 'package:kurir_sikepal_app/models/order_model.dart';
import 'package:kurir_sikepal_app/screens/store_detail/widgets/sisa_sheets.dart';

Order _order(Map<String, dynamic> extra) => Order.fromJson({
      'id': 'o1',
      'date': '2026-12-02T00:00:00.000Z',
      'status': 'DELIVERED',
      'totalQuantity': 40,
      'shippedQuantity': 40,
      'price': 7000,
      'totalAmount': 280000,
      ...extra,
    });

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  test('isDelivered: daftar order hanya punya waktu bukti kirim', () {
    expect(_order({}).isDelivered, isFalse);
    expect(
      _order({'status': 'DRAFT', 'deliveryProofAt': '2026-12-02T03:00:00Z'})
          .isDelivered,
      isTrue,
    );
    expect(_order({'status': 'COMPLETED'}).isDelivered, isTrue);
  });

  test('isSisaReported dari sisaReportedAt', () {
    expect(_order({}).isSisaReported, isFalse);
    final o = _order({
      'sisaQuantity': 5,
      'sisaReportedAt': '2026-12-03T02:00:00Z',
    });
    expect(o.isSisaReported, isTrue);
    expect(o.sisaQuantity, 5);
    expect(o.hasSisaProof, isFalse); // foto hanya ada di detail
  });

  testWidgets('Sheet lapor sisa: hitung tagihan & validasi maksimum',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        ctx = c;
        return const Scaffold();
      }),
    ));

    showSisaReportSheet(ctx, _order({'status': 'COMPLETED'}));
    await tester.pumpAndSettle();

    expect(find.text('Laporan Sisa'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
    expect(find.text('Lewati'), findsNothing);
    expect(find.textContaining('Retur'), findsNothing);
    expect(find.text('Maks 40 pcs'), findsOneWidget);

    // Sisa 5 → terjual 35 → tagihan 35 × 7.000
    await tester.enterText(find.byType(TextField), '5');
    await tester.pump();
    expect(find.text('35 pcs'), findsOneWidget);
    expect(find.text(Formatters.currency(245000)), findsOneWidget);
    expect(find.textContaining('ambil foto'), findsOneWidget);

    // Melebihi terkirim → error & tombol nonaktif
    await tester.enterText(find.byType(TextField), '41');
    await tester.pump();
    expect(find.text('Melebihi jumlah terkirim'), findsOneWidget);
    final btn = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(btn.onPressed, isNull);

    // Sisa 0 → tidak perlu foto
    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    expect(find.textContaining('tidak perlu foto'), findsOneWidget);
  });

  testWidgets('Sheet lapor sisa bisa ditutup tanpa error', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        ctx = c;
        return const Scaffold();
      }),
    ));
    final result = showSisaReportSheet(ctx, _order({'status': 'COMPLETED'}));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '3');
    await tester.pump();

    Navigator.pop(tester.element(find.text('Laporan Sisa')));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
    expect(tester.takeException(), isNull);
  });
}
