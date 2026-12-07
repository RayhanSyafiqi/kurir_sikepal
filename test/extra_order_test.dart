import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurir_sikepal_app/models/extra_order_model.dart';
import 'package:kurir_sikepal_app/widgets/extra_order_summary_card.dart';

ExtraOrder _extra(String status, String payment) => ExtraOrder.fromJson({
      'id': 'e1',
      'date': '2026-12-07T00:00:00.000Z',
      'customerName': 'Pembeli di jalan',
      'totalQuantity': 3,
      'totalAmount': 21000,
      'status': status,
      'paymentStatus': payment,
    });

void main() {
  test('Extra order selesai tetap bisa dibayar sampai lunas', () {
    expect(_extra('COMPLETED', 'UNPAID').canPay, isTrue);
    expect(_extra('COMPLETED', 'PAID').canPay, isFalse);
    expect(_extra('CANCELLED', 'UNPAID').canPay, isFalse);
  });

  testWidgets('Extra order langsung selesai, termasuk data lama',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final status in ['COMPLETED', 'DELIVERED']) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ExtraOrderSummaryCard(order: _extra(status, 'UNPAID')),
        ),
      ));
      expect(find.text('SELESAI'), findsOneWidget);
      expect(find.text('PERLU DIKIRIM'), findsNothing);
      expect(find.text('BELUM DIBAYAR'), findsOneWidget);
    }
  });
}
