/// Penyusun perintah ESC/POS sederhana untuk printer thermal.
///
/// Hanya teks: rata kiri/tengah, tebal, ukuran ganda, garis pemisah,
/// baris kiri–kanan, dan potong kertas.
class EscPos {
  /// Jumlah karakter per baris (font A): 32 untuk kertas 58mm, 48 untuk 80mm.
  final int width;
  final List<int> _bytes = [];

  EscPos({this.width = 32}) {
    _bytes.addAll(const [0x1B, 0x40]); // ESC @ — reset printer
  }

  List<int> get bytes => List.unmodifiable(_bytes);

  void _align(int n) => _bytes.addAll([0x1B, 0x61, n]); // ESC a n
  void _bold(bool on) => _bytes.addAll([0x1B, 0x45, on ? 1 : 0]); // ESC E n
  void _size(bool big) => _bytes.addAll([0x1D, 0x21, big ? 0x11 : 0x00]);

  /// Teks ke byte ASCII. Karakter di luar ASCII diganti agar printer
  /// tidak mencetak simbol aneh (mis. spasi tak terputus dari format Rupiah).
  static List<int> encode(String s) => s
      .replaceAll(' ', ' ')
      .replaceAll(' ', ' ')
      .replaceAll('−', '-')
      .runes
      .map((r) => r >= 32 && r < 127 ? r : 0x3F)
      .toList();

  /// Satu baris teks.
  void text(
    String s, {
    bool center = false,
    bool bold = false,
    bool big = false,
  }) {
    _align(center ? 1 : 0);
    if (bold) _bold(true);
    if (big) _size(true);
    _bytes.addAll(encode(s));
    _bytes.add(0x0A);
    if (big) _size(false);
    if (bold) _bold(false);
    _align(0);
  }

  /// Teks kiri dan kanan dalam satu baris. Teks kiri yang terlalu panjang
  /// dipindah ke baris sendiri.
  void row(String left, String right, {bool bold = false}) {
    if (bold) _bold(true);
    final gap = width - left.length - right.length;
    if (gap >= 1) {
      _bytes.addAll(encode(left + ' ' * gap + right));
      _bytes.add(0x0A);
    } else {
      for (final line in wrap(left, width)) {
        _bytes.addAll(encode(line));
        _bytes.add(0x0A);
      }
      _bytes.addAll(encode(right.padLeft(width)));
      _bytes.add(0x0A);
    }
    if (bold) _bold(false);
  }

  /// Label berpasangan rata, mis. "Toko  : NAMA TOKO" (nilai panjang dibungkus).
  void field(String label, String value, {int labelWidth = 6}) {
    final prefix = '${label.padRight(labelWidth)}: ';
    final lines = wrap(value, width - prefix.length);
    for (var i = 0; i < lines.length; i++) {
      final head = i == 0 ? prefix : ' ' * prefix.length;
      _bytes.addAll(encode(head + lines[i]));
      _bytes.add(0x0A);
    }
  }

  void divider([String ch = '-']) {
    _bytes.addAll(encode(ch * width));
    _bytes.add(0x0A);
  }

  void feed([int lines = 1]) {
    for (var i = 0; i < lines; i++) {
      _bytes.add(0x0A);
    }
  }

  /// Dorong kertas lalu potong (diabaikan printer yang tidak punya pisau).
  void cut() {
    feed(3);
    _bytes.addAll(const [0x1D, 0x56, 0x42, 0x00]); // GS V B 0
  }

  /// Bungkus teks per kata agar muat [max] karakter per baris.
  static List<String> wrap(String s, int max) {
    final words = s.trim().split(RegExp(r'\s+'));
    final lines = <String>[];
    var cur = '';
    for (var w in words) {
      while (w.length > max) {
        if (cur.isNotEmpty) {
          lines.add(cur);
          cur = '';
        }
        lines.add(w.substring(0, max));
        w = w.substring(max);
      }
      if (cur.isEmpty) {
        cur = w;
      } else if (cur.length + 1 + w.length <= max) {
        cur = '$cur $w';
      } else {
        lines.add(cur);
        cur = w;
      }
    }
    if (cur.isNotEmpty || lines.isEmpty) lines.add(cur);
    return lines;
  }
}
