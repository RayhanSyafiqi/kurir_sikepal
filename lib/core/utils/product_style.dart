import 'package:flutter/material.dart';

/// Urutan, warna & nama singkat produk — dipakai bersama oleh ringkasan
/// produk dan kartu toko agar tampilannya selalu seragam.
class ProductStyle {
  ProductStyle._();

  static int priority(String name) {
    final n = name.toLowerCase();
    if (n.contains('tuna') && n.contains('ped')) return 1;
    if (n.contains('tuna') && n.contains('may')) return 2;
    if (n.contains('ayam') && n.contains('may')) return 3;
    if (n.contains('ayam') && n.contains('ped')) return 4;
    return 99;
  }

  /// Pembanding untuk `sort`: urut prioritas, lalu abjad.
  static int compare(String a, String b) {
    final pa = priority(a);
    final pb = priority(b);
    return pa == pb ? a.compareTo(b) : pa.compareTo(pb);
  }

  static Color color(String name) {
    final n = name.toLowerCase();
    if (n.contains('tuna') && n.contains('ped')) return const Color(0xFFD81B60);
    if (n.contains('tuna') && n.contains('may')) return const Color(0xFF1976D2);
    if (n.contains('ayam') && n.contains('may')) return const Color(0xFFF57C00);
    if (n.contains('ayam') && n.contains('ped')) return const Color(0xFFD32F2F);
    if (n.contains('menu') || n.contains('bulan')) {
      return const Color(0xFF388E3C);
    }
    return const Color(0xFF616161);
  }

  /// "Tuna Pedas" → "TUNA PED"
  static String shortName(String name) {
    final words = name.trim().toUpperCase().split(RegExp(r'\s+'));
    if (words.length >= 2) {
      final second = words[1].length >= 3 ? words[1].substring(0, 3) : words[1];
      return '${words[0]} $second';
    }
    return name.toUpperCase();
  }
}

/// Kotak produk: angka qty di atas, nama produk satu baris di bawah,
/// berwarna sesuai produk. Mengisi lebar yang tersedia.
class ProductQtyChip extends StatelessWidget {
  final String name;
  final int qty;

  const ProductQtyChip({super.key, required this.name, required this.qty});

  @override
  Widget build(BuildContext context) {
    final color = ProductStyle.color(name);
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 7, 4, 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$qty',
            maxLines: 1,
            style: TextStyle(
              fontSize: 18,
              height: 1.1,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          // Nama selalu satu baris; mengecil bila tidak muat. Tinggi tetap
          // agar semua kotak dalam satu baris rata.
          SizedBox(
            height: 14,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                name.toUpperCase(),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: color,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Semua produk dalam satu baris, lebar rata, urut sesuai
/// [ProductStyle.compare]. Lebih dari [maxPerRow] produk → baris baru.
class ProductChipGrid extends StatelessWidget {
  final Map<String, int> products;
  final double spacing;
  final int maxPerRow;

  const ProductChipGrid({
    super.key,
    required this.products,
    this.spacing = 6,
    this.maxPerRow = 5,
  });

  @override
  Widget build(BuildContext context) {
    final entries = products.entries.toList()
      ..sort((a, b) => ProductStyle.compare(a.key, b.key));
    final perRow = entries.length <= maxPerRow
        ? entries.length
        : (entries.length / ((entries.length / maxPerRow).ceil())).ceil();
    final rows = <Widget>[];
    for (var i = 0; i < entries.length; i += perRow) {
      final chunk = entries.skip(i).take(perRow).toList();
      rows.add(Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : spacing),
        child: Row(
          children: [
            for (var j = 0; j < perRow; j++) ...[
              if (j > 0) SizedBox(width: spacing),
              Expanded(
                child: j < chunk.length
                    ? ProductQtyChip(name: chunk[j].key, qty: chunk[j].value)
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      ));
    }
    return Column(children: rows);
  }
}
