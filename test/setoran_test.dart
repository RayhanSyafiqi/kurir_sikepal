import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:intl/date_symbol_data_local.dart';
import 'package:kurir_sikepal_app/models/setoran_model.dart';
import 'package:kurir_sikepal_app/screens/setoran/widgets/deposit_widgets.dart';
import 'package:kurir_sikepal_app/screens/setoran/widgets/expense_sheets.dart';

TextEditingValue _type(String text) => RupiahInputFormatter()
    .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text));

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  test('Input rupiah diberi titik ribuan', () {
    expect(_type('5000').text, '5.000');
    expect(_type('1250000').text, '1.250.000');
    expect(_type('007').text, '7');
    expect(_type('12a3').text, '123');
    expect(_type('').text, '');
    expect(RupiahInputFormatter.parse('1.250.000'), 1250000);
    expect(RupiahInputFormatter.parse(''), 0);
  });

  test('Ikon pengeluaran mengikuti keterangan', () {
    expect(expenseIcon('Parkir pasar'), Icons.local_parking_rounded);
    expect(expenseIcon('isi BENSIN'), Icons.local_gas_station_rounded);
    expect(expenseIcon('Bayar tol'), Icons.toll_rounded);
    expect(expenseIcon('Fotokopi nota'), Icons.receipt_long_rounded);
  });

  testWidgets('Sheet pengeluaran bisa ditutup tanpa error', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        ctx = c;
        return const Scaffold();
      }),
    ));

    final result = showAddExpenseSheet(ctx);
    await tester.pumpAndSettle();
    expect(find.text('Tambah Pengeluaran'), findsOneWidget);

    await tester.tap(find.text('Parkir'));
    await tester.enterText(find.byType(TextField).first, '5000');
    await tester.pump();
    expect(find.text('5.000'), findsOneWidget);
    expect(find.text('Lengkapi foto bukti dulu'), findsOneWidget);

    // Tutup sheet (seperti setelah simpan) → animasi selesai tanpa error
    Navigator.pop(tester.element(find.text('Tambah Pengeluaran')));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
    expect(tester.takeException(), isNull);
  });

  test('Deposit.fromJson: rincian toko, pengeluaran & status', () {
    final d = Deposit.fromJson({
      'id': 'd1',
      'status': 'REJECTED',
      'cashAmount': 210000,
      'expenseAmount': 5000,
      'amount': 205000,
      'rejectReason': 'Uang kurang 20 ribu',
      'createdAt': '2026-12-05T03:00:00.000Z',
      'orders': [
        {
          'id': 'o1',
          'date': '2026-12-04T00:00:00.000Z',
          'totalAmount': 140000,
          'paymentStatus': 'PAID',
          'store': {'name': 'Toko A'},
          'route': {'name': 'BGR001'},
        },
      ],
      'extraOrders': [
        {'id': 'e1', 'totalAmount': 70000, 'customerName': 'Bu Sari'},
      ],
      'expenses': [
        {'id': 'x1', 'amount': 5000, 'description': 'Parkir'},
      ],
    });
    expect(d.isRejected, isTrue);
    expect(d.cashPayments.length, 2);
    expect(d.cashPayments.first.name, 'Toko A');
    expect(d.cashPayments.last.isExtra, isTrue);
    expect(d.expenses.single.description, 'Parkir');
    expect(d.amount, 205000);
  });

  test('Status pembayaran: menunggu persetujuan admin', () {
    final p = CashPayment.fromJson({
      'id': 'o1',
      'amount': 1000,
      'deposited': false,
      'depositStatus': 'PENDING',
    });
    expect(p.awaitingApproval, isTrue);
    final done = CashPayment.fromJson({
      'id': 'o2',
      'amount': 1000,
      'deposited': true,
      'depositStatus': 'APPROVED',
    });
    expect(done.awaitingApproval, isFalse);
  });

  testWidgets('Riwayat pengajuan: menunggu tampil paling atas', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Deposit dep(String id, String status, String at) => Deposit.fromJson({
          'id': id,
          'status': status,
          'cashAmount': 100000,
          'expenseAmount': 0,
          'amount': 100000,
          'createdAt': at,
          'rejectReason': status == 'REJECTED' ? 'Uang kurang' : null,
        });

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DepositHistory(
          deposits: [
            dep('a', 'APPROVED', '2026-12-05T05:00:00Z'),
            dep('b', 'PENDING', '2026-12-04T05:00:00Z'),
            dep('c', 'REJECTED', '2026-12-03T05:00:00Z'),
          ],
          onTap: (_) {},
        ),
      ),
    ));

    expect(find.text('Menunggu admin'), findsOneWidget);
    expect(find.text('Disetujui'), findsOneWidget);
    expect(find.text('Ditolak'), findsOneWidget);
    expect(find.text('Alasan: Uang kurang'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Menunggu admin')).dy,
      lessThan(tester.getTopLeft(find.text('Disetujui')).dy),
    );
  });
}
