import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kurir_sikepal_app/core/utils/formatters.dart';
import 'package:kurir_sikepal_app/models/store_model.dart';
import 'package:kurir_sikepal_app/screens/home/widgets/payment_method_card.dart';
import 'package:kurir_sikepal_app/screens/home/widgets/store_summary_card.dart';
import 'package:kurir_sikepal_app/screens/home/widgets/transaksi_summary_card.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(360, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ));
}

Store _store() => Store.fromJson({
      'id': 's1',
      'name': 'SD Negeri 1 Sukamaju',
      'grade': 'A',
      'category': 'SCHOOL',
      'price': 'SEVEN_THOUSAND',
    });

void main() {
  testWidgets('Ringkasan transaksi: tagihan, warning, sisa, pendapatan',
      (tester) async {
    await _pump(
      tester,
      const TransaksiSummaryCard(
        user: null,
        collectedNota: 3,
        totalNota: 7,
        realShippedQty: 120,
        warningStores: 2,
        returQty: 5,
        collectedAmount: 150000,
        piutangAmount: 350000,
      ),
    );

    expect(find.text('3 / 7 nota', findRichText: true), findsOneWidget);
    expect(find.text('REAL KIRIM'), findsOneWidget);
    expect(find.text('120 pcs', findRichText: true), findsOneWidget);
    expect(find.text('tertagih / belum tertagih'), findsNothing);
    expect(find.text('retur semua toko'), findsNothing);
    expect(find.text('TGK KEMARIN'), findsNothing);
    expect(find.text('MINGGUAN'), findsNothing);
    expect(find.text('2 toko', findRichText: true), findsOneWidget);
    expect(find.text('5 pcs', findRichText: true), findsOneWidget);
    expect(find.text('PENDAPATAN'), findsOneWidget);
    expect(find.text('METODE BAYAR'), findsNothing);
    expect(find.text(Formatters.currency(150000)), findsOneWidget);
    expect(find.text(Formatters.currency(350000)), findsOneWidget);
  });

  testWidgets('Uang diterima hanya menghitung cash', (tester) async {
    await _pump(
      tester,
      const PaymentMethodCard(
        cashAmount: 75000,
        cashCount: 3,
        transferAmount: 25000,
        transferCount: 1,
      ),
    );
    // Total di header = cash saja (juga muncul di tile CASH)
    expect(find.text(Formatters.currency(75000)), findsNWidgets(2));
    expect(find.text(Formatters.currency(100000)), findsNothing);
    expect(find.text('Ke rekening perusahaan'), findsOneWidget);
  });

  testWidgets('Status toko di Transaksi', (tester) async {
    await _pump(
      tester,
      Column(
        children: [
          StoreSummaryCard(
            store: _store(),
            billingStatus: StoreBillingStatus.toCollect,
            totalNota: 2,
            totalPiutang: 140000,
          ),
          StoreSummaryCard(
            store: _store(),
            billingStatus: StoreBillingStatus.collected,
            paidNota: 1,
            paidAmount: 70000,
          ),
          StoreSummaryCard(
            store: _store(),
            billingStatus: StoreBillingStatus.none,
          ),
        ],
      ),
    );

    expect(find.text('PERLU DITAGIH'), findsOneWidget);
    expect(find.text('SUDAH DITAGIH'), findsOneWidget);
    expect(find.text('BELUM ADA TAGIHAN'), findsOneWidget);
    expect(find.text('Tidak ada orderan di tanggal ini'), findsNothing);
    expect(find.textContaining('PRODUK'), findsNothing);
  });
}
