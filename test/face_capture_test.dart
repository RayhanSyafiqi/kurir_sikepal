import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kurir_sikepal_app/screens/attendance/face_capture_screen.dart';

Uint8List _solid(int w, int h, int r, int g, int b) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    out[i * 4] = r;
    out[i * 4 + 1] = g;
    out[i * 4 + 2] = b;
    out[i * 4 + 3] = 255;
  }
  return out;
}

void main() {
  test('rgbaToNv21: ukuran & nilai warna standar (BT.601)', () {
    final white = rgbaToNv21((_solid(4, 2, 255, 255, 255), 4, 4, 2));
    expect(white.length, 4 * 2 * 3 ~/ 2); // Y 8 + VU 4
    expect(white.sublist(0, 8), everyElement(235)); // Y putih
    expect(white.sublist(8), everyElement(128)); // U/V netral

    final black = rgbaToNv21((_solid(4, 2, 0, 0, 0), 4, 4, 2));
    expect(black.sublist(0, 8), everyElement(16));

    final red = rgbaToNv21((_solid(2, 2, 255, 0, 0), 2, 2, 2));
    expect(red[0], 82); // Y merah
    expect(red[4], 240); // V (urutan NV21: V dulu)
    expect(red[5], 90); // U
  });

  test('rgbaToNv21: lebar sumber ganjil dipotong ke genap', () {
    final out = rgbaToNv21((_solid(5, 3, 0, 0, 0), 5, 4, 2));
    expect(out.length, 4 * 2 * 3 ~/ 2);
  });

  test('Oval panduan di tengah atas layar', () {
    final oval = FaceCaptureScreen.ovalRect(const Size(360, 800));
    expect(oval.center.dx, closeTo(180, 0.01));
    expect(oval.center.dy, closeTo(336, 0.01));
    expect(oval.width, closeTo(259.2, 0.01));
    expect(oval.height, closeTo(336.96, 0.01));
  });
}
