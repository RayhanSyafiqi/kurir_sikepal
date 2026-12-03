import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kurir_sikepal_app/screens/attendance/attendance_menu_screen.dart';
import 'package:kurir_sikepal_app/screens/attendance/attendance_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    SharedPreferences.setMockInitialValues({});
  });

  test('Jenis foto dikirim & diambil dengan tipe yang benar', () {
    expect(AttendanceKind.attendance.apiType, 'ATTENDANCE');
    expect(AttendanceKind.photoBox.apiType, 'PHOTO_BOX');
    expect(AttendanceKind.photoBox.todayPath, endsWith('?type=PHOTO_BOX'));
    expect(AttendanceKind.photoBox.cameraHint, 'Kamera belakang');
    expect(AttendanceKind.attendance.cameraHint, 'Kamera depan');
  });

  testWidgets('Menu absensi menampilkan pilihan Absensi & Foto Box',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AttendanceMenuScreen()));
    await tester.pumpAndSettle();

    expect(find.text('ABSENSI'), findsOneWidget);
    expect(find.text('FOTO BOX'), findsOneWidget);
    // Tanpa server: status dianggap belum ada
    expect(find.text('Belum hari ini'), findsNWidgets(2));
  });

  testWidgets('Halaman Foto Box memakai teks foto box', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: AttendanceScreen(kind: AttendanceKind.photoBox)));
    await tester.pumpAndSettle();

    expect(find.text('Foto Box'), findsOneWidget); // judul header
    expect(find.text('Belum Foto Box Hari Ini'), findsOneWidget);
    expect(find.text('Kamera belakang'), findsOneWidget);
    expect(find.text('Buka Kamera & Foto Box'), findsOneWidget);
  });
}
