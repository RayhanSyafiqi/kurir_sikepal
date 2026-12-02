import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kurir_sikepal_app/screens/setoran/widgets/expense_sheets.dart';

TextEditingValue _type(String text) => RupiahInputFormatter()
    .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text));

void main() {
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
}
