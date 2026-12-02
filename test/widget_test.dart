import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kurir_sikepal_app/models/performa_model.dart';
import 'package:kurir_sikepal_app/models/setoran_model.dart';
import 'package:kurir_sikepal_app/screens/home/widgets/payment_method_card.dart';
import 'package:kurir_sikepal_app/widgets/date_nav_bar.dart';
import 'package:kurir_sikepal_app/widgets/month_nav_bar.dart';

void main() {
  group('SetoranData.fromJson', () {
    test('membaca totals, pending & done dari API', () {
      final d = SetoranData.fromJson({
        'totals': {
          'pendingAmount': 150000,
          'pendingCash': 100000,
          'pendingTransfer': 50000,
          'pendingCount': 2,
          'doneAmount': 0,
          'doneCount': 0,
        },
        'pending': [
          {
            'id': 'o1',
            'type': 'ORDER',
            'date': '2026-12-01T00:00:00.000Z',
            'name': 'Toko A',
            'route': 'Jalur 1',
            'amount': 100000,
            'paymentMethod': 'CASH',
            'paidAt': '2026-12-01T09:00:00.000Z',
            'paymentStatus': 'PAID',
          },
          {
            'id': 'e1',
            'type': 'EXTRA',
            'date': '2026-12-01T00:00:00.000Z',
            'name': 'Bu Sari',
            'route': null,
            'amount': 50000,
            'paymentMethod': 'TRANSFER',
            'paidAt': null,
            'paymentStatus': 'PAID',
          },
        ],
        'done': [],
      });

      expect(d.pendingAmount, 150000);
      expect(d.pendingCount, 2);
      expect(d.doneCash, 0); // field lama tanpa doneCash tetap aman
      expect(d.pending.length, 2);
      expect(d.pending.first.paymentMethod, 'CASH');
      expect(d.pending.last.isExtra, isTrue);
      expect(d.pending.last.paidAt, isNull);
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

  testWidgets('PaymentMethodCard menampilkan cash & transfer',
      (tester) async {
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
