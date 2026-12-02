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

/// Chip produk: angka qty + nama produk, berwarna sesuai produk.
/// Mengisi lebar yang tersedia (dipakai di dalam [ProductChipGrid]).
class ProductQtyChip extends StatelessWidget {
  final String name;
  final int qty;

  const ProductQtyChip({super.key, required this.name, required this.qty});

  @override
  Widget build(BuildContext context) {
    final color = ProductStyle.color(name);
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 28),
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              '$qty',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Grid chip produk 2 kolom, urut sesuai [ProductStyle.compare].
class ProductChipGrid extends StatelessWidget {
  final Map<String, int> products;
  final double spacing;

  const ProductChipGrid({
    super.key,
    required this.products,
    this.spacing = 6,
  });

  @override
  Widget build(BuildContext context) {
    final entries = products.entries.toList()
      ..sort((a, b) => ProductStyle.compare(a.key, b.key));
    final rows = <Widget>[];
    for (var i = 0; i < entries.length; i += 2) {
      final left = entries[i];
      final right = i + 1 < entries.length ? entries[i + 1] : null;
      rows.add(Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : spacing),
        child: Row(
          children: [
            Expanded(child: ProductQtyChip(name: left.key, qty: left.value)),
            SizedBox(width: spacing),
            Expanded(
              child: right == null
                  ? const SizedBox.shrink()
                  : ProductQtyChip(name: right.key, qty: right.value),
            ),
          ],
        ),
      ));
    }
    return Column(children: rows);
  }
}
