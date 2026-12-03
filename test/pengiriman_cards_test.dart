import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kurir_sikepal_app/core/utils/product_style.dart';
import 'package:kurir_sikepal_app/models/order_model.dart';
import 'package:kurir_sikepal_app/models/store_model.dart';
import 'package:kurir_sikepal_app/screens/home/widgets/pengiriman_summary_card.dart';
import 'package:kurir_sikepal_app/screens/home/widgets/store_summary_card.dart';
import 'package:kurir_sikepal_app/screens/pengiriman/widgets/pengiriman_preview_sheets.dart';

Store _store() => Store.fromJson({
      'id': 's1',
      'name': 'SD Negeri 1 Sukamaju Kecamatan Panjang Sekali',
      'grade': 'A',
      'category': 'SCHOOL',
      'price': 'SEVEN_THOUSAND',
      'paymentMethod': 'DAILY',
      'picName': 'Bu Ani',
      'address': 'Jl. Merdeka No. 10',
    });

Order _order({required String status, String? proof}) => Order.fromJson({
      'id': 'o1',
      'date': '2026-12-02T00:00:00.000Z',
      'status': status,
      'totalQuantity': 40,
      'shippedQuantity': 38,
      'returQuantity': 2,
      'totalAmount': 266000,
      'deliveryProof': proof,
      'items': [
        {
          'id': 'i1',
          'quantity': 10,
          'product': {'name': 'Ayam Pedas'}
        },
        {
          'id': 'i2',
          'quantity': 10,
          'product': {'name': 'Tuna Mayo'}
        },
        {
          'id': 'i3',
          'quantity': 10,
          'product': {'name': 'Ayam Mayo'}
        },
        {
          'id': 'i4',
          'quantity': 8,
          'product': {'name': 'Tuna Pedas'}
        },
      ],
    });

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(360, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ));
}

void main() {
  test('ProductStyle.compare: tuna pedas, tuna mayo, ayam mayo, ayam pedas',
      () {
    final names = [
      'Ayam Pedas',
      'Menu Bulanan',
      'Tuna Mayo',
      'Ayam Mayo',
      'Tuna Pedas'
    ]..sort(ProductStyle.compare);
    expect(names,
        ['Tuna Pedas', 'Tuna Mayo', 'Ayam Mayo', 'Ayam Pedas', 'Menu Bulanan']);
  });

  testWidgets('Kartu toko belum dikirim: label & urutan produk',
      (tester) async {
    await _pump(
      tester,
      StoreSummaryCard(
          store: _store(), todayOrder: _order(status: 'DELIVERED')),
    );

    expect(find.text('PRODUK YANG HARUS DIKIRIM'), findsOneWidget);
    expect(find.text('40 pcs'), findsOneWidget); // qty awal
    expect(find.text('Grade A'), findsOneWidget);
    expect(find.text('Sekolah'), findsOneWidget);
    expect(find.textContaining('Pengiriman Hari Ini'), findsNothing);

    // Urutan chip sama dengan ringkasan produk
    final chips = tester
        .widgetList<ProductQtyChip>(find.byType(ProductQtyChip))
        .map((c) => c.name)
        .toList();
    expect(chips, ['Tuna Pedas', 'Tuna Mayo', 'Ayam Mayo', 'Ayam Pedas']);
  });

  testWidgets('Kartu toko selesai: label produk terkirim', (tester) async {
    await _pump(
      tester,
      StoreSummaryCard(
          store: _store(), todayOrder: _order(status: 'COMPLETED')),
    );
    expect(find.text('PRODUK TERKIRIM'), findsOneWidget);
    expect(find.text('38 pcs'), findsOneWidget); // real kirim
  });

  testWidgets('Ringkasan pengiriman: terkirim/target, target, real, sisa',
      (tester) async {
    await _pump(
      tester,
      const PengirimanSummaryCard(
        user: null,
        productSummary: {'Ayam Pedas': 10, 'Tuna Pedas': 8},
        targetQty: 120,
        deliveredQty: 38,
        realShippedQty: 115,
        returQty: 6,
        totalStoresToday: 3,
        deliveredStores: 1,
        dailyPerformance: 33.3,
      ),
    );

    // KPI: jumlah terkirim / jumlah yang harus dikirim
    expect(find.text('38 / 120 pcs', findRichText: true), findsOneWidget);
    expect(find.text('120'), findsOneWidget); // TARGET
    expect(find.text('115'), findsOneWidget); // REAL KIRIM
    expect(find.text('6'), findsOneWidget); // SISA = retur
    expect(find.text('-5'), findsOneWidget); // SELISIH = 115 - 120
    expect(find.text('SELISIH'), findsOneWidget);
  });

  testWidgets('Chip produk sebaris rata', (tester) async {
    await _pump(
      tester,
      const ProductChipGrid(products: {
        'Ayam Pedas': 1,
        'Tuna Mayo': 2,
        'Ayam Mayo': 3,
        'Tuna Pedas': 4,
        'Menu Bulanan': 5,
      }),
    );
    final chips = find.byType(ProductQtyChip);
    expect(chips, findsNWidgets(5));
    Rect r(String name) =>
        tester.getRect(find.widgetWithText(ProductQtyChip, name.toUpperCase()));
    // Semua dalam satu baris, urut & lebarnya sama
    final order = [
      'Tuna Pedas',
      'Tuna Mayo',
      'Ayam Mayo',
      'Ayam Pedas',
      'Menu Bulanan'
    ];
    for (var i = 1; i < order.length; i++) {
      expect(r(order[i]).top, r(order.first).top);
      expect(r(order[i]).left, greaterThan(r(order[i - 1]).left));
      expect(r(order[i]).width, closeTo(r(order.first).width, 0.01));
    }
    expect(tester.takeException(), isNull); // tidak ada overflow
  });

  testWidgets('Preview produk belum terkirim & status toko', (tester) async {
    final done = _order(status: 'COMPLETED');
    final pending = Order.fromJson({
      'id': 'o2',
      'date': '2026-12-02T00:00:00.000Z',
      'status': 'DELIVERED',
      'totalQuantity': 15,
      'store': {'id': 's2', 'name': 'Toko Belum'},
      'items': [
        {
          'id': 'x',
          'quantity': 15,
          'product': {'name': 'Tuna Mayo'}
        },
      ],
    });
    final stores = [
      _store(),
      Store.fromJson({'id': 's2', 'name': 'Toko Belum'}),
    ];

    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        ctx = c;
        return const Scaffold();
      }),
    ));

    showPendingProductsSheet(ctx, orders: [done, pending]);
    await tester.pumpAndSettle();
    expect(find.text('Produk Belum Terkirim'), findsOneWidget);
    expect(find.text('15 pcs dari 1 toko'), findsOneWidget);
    Navigator.pop(ctx);
    await tester.pumpAndSettle();

    showStoreStatusSheet(ctx,
        stores: stores, orders: [pending], onStoreTap: (_) {});
    await tester.pumpAndSettle();
    expect(find.text('0 dari 2 toko sudah dikirim'), findsOneWidget);
    expect(find.text('Belum dikirim • 15 pcs'), findsOneWidget);
    expect(find.text('Belum ada order'), findsOneWidget);
  });
}
