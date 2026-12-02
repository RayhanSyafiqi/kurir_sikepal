import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kurir_sikepal_app/models/performa_model.dart';
import 'package:kurir_sikepal_app/models/setoran_model.dart';
import 'package:kurir_sikepal_app/screens/home/widgets/payment_method_card.dart';
import 'package:kurir_sikepal_app/widgets/date_nav_bar.dart';
import 'package:kurir_sikepal_app/widgets/month_nav_bar.dart';

void main() {
  group('SetoranHarian.fromJson', () {
    test('membaca total, pembayaran cash & pengeluaran', () {
      final d = SetoranHarian.fromJson({
        'date': '2026-12-04',
        'isToday': true,
        'pendingCash': 350000,
        'pendingCashCount': 5,
        'totals': {'cash': 210000, 'expense': 15000, 'net': 195000},
        'cashPayments': [
          {
            'id': 'o1',
            'type': 'ORDER',
            'name': 'Toko A',
            'route': 'BGR001',
            'orderDate': '2026-12-03T00:00:00.000Z',
            'amount': 210000,
            'paidAt': '2026-12-04T02:15:00.000Z',
            'deposited': false,
          },
        ],
        'expenses': [
          {
            'id': 'e1',
            'amount': 5000,
            'description': 'Parkir',
            'createdAt': '2026-12-04T03:00:00.000Z',
          },
          {'id': 'e2', 'amount': 10000, 'description': 'Bensin'},
        ],
      });

      expect(d.isToday, isTrue);
      expect(d.pendingCash, 350000);
      expect(d.netTotal, 195000);
      expect(d.cashPayments.single.deposited, isFalse);
      expect(d.cashPayments.single.orderDate!.day, 3); // tidak bergeser zona
      expect(d.expenses.length, 2);
      expect(d.expenses.last.createdAt, isNull);
      expect(d.expenses.first.proof, isNull); // foto hanya di detail
    });
  });

  group('PerformaResult.fromJson', () {
    test('rate null tetap null (bukan 0)', () {
      final r = PerformaResult.fromJson({
        'performa': {
          'orders': 10,
          'withProof': 8,
          'sales': 500000,
          'collected': 400000,
          'attendanceRate': null,
          'proofRate': 80,
          'score': 80,
        },
        'rank': 2,
        'totalCouriers': 5,
      });
      expect(r.rank, 2);
      expect(r.performa!.attendanceRate, isNull);
      expect(r.performa!.proofRate, 80);
    });

    test('kurir tanpa aktivitas → performa null', () {
      final r = PerformaResult.fromJson(
          {'performa': null, 'rank': null, 'totalCouriers': 3});
      expect(r.performa, isNull);
      expect(r.rank, isNull);
    });
  });

  group('Navigasi tanggal', () {
    test('MonthNavBar.range bulan lalu = tanggal 1 s/d akhir bulan', () {
      final now = DateTime.now();
      final lastMonth = DateTime(now.year, now.month - 1, 1);
      final (start, end) = MonthNavBar.range(lastMonth);
      expect(start, DateTime(lastMonth.year, lastMonth.month, 1));
      expect(end, DateTime(lastMonth.year, lastMonth.month + 1, 0));
    });

    test('MonthNavBar.range bulan ini berhenti di hari ini', () {
      final now = DateTime.now();
      final (_, end) = MonthNavBar.range(DateTime(now.year, now.month, 1));
      expect(end, DateTime(now.year, now.month, now.day));
    });

    test('DateNavBar.isSameDay mengabaikan jam', () {
      expect(
        DateNavBar.isSameDay(
            DateTime(2026, 12, 2, 1), DateTime(2026, 12, 2, 23)),
        isTrue,
      );
    });
  });

  testWidgets('PaymentMethodCard menampilkan cash & transfer', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: PaymentMethodCard(
          cashAmount: 75000,
          cashCount: 3,
          transferAmount: 25000,
          transferCount: 1,
        ),
      ),
    ));

    expect(find.text('UANG DITERIMA'), findsOneWidget);
    expect(find.text('CASH'), findsOneWidget);
    expect(find.text('TRANSFER'), findsOneWidget);
    expect(find.text('3 nota'), findsOneWidget);
    expect(find.text('1 nota'), findsOneWidget);
  });
}
