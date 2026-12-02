import 'package:flutter/material.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/utils/product_style.dart';
import '../../../models/user_model.dart';

class PengirimanSummaryCard extends StatelessWidget {
  final User? user;

  /// Qty per produk (sesuai item order saat ini).
  final Map<String, int> productSummary;

  /// Qty awal pengiriman semua toko (sebelum real kirim diedit).
  final int targetQty;

  /// Qty yang benar-benar sudah terkirim (order selesai).
  final int deliveredQty;

  /// Total real kirim semua order.
  final int realShippedQty;

  /// Total retur semua toko.
  final int returQty;

  final int totalStoresToday;
  final int deliveredStores;
  final double dailyPerformance;

  /// Ketuk kotak "Produk Terkirim" → preview produk yang belum terkirim.
  final VoidCallback? onProdukTap;

  /// Ketuk kotak "Toko Selesai" → preview status semua toko.
  final VoidCallback? onTokoTap;

  const PengirimanSummaryCard({
    super.key,
    required this.user,
    required this.productSummary,
    required this.targetQty,
    required this.deliveredQty,
    required this.realShippedQty,
    required this.returQty,
    required this.totalStoresToday,
    required this.deliveredStores,
    required this.dailyPerformance,
    this.onProdukTap,
    this.onTokoTap,
  });

  static const _ink = Color(0xFF111827);
  static const _muted = Color(0xFF9CA3AF);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
      padding: const EdgeInsets.all(AppSizes.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFCA28), Color(0xFFFFB300), Color(0xFFFFA000)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFA000).withValues(alpha: 0.30),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _kpiCard(
                  title: 'PRODUK TERKIRIM',
                  current: deliveredQty,
                  total: targetQty,
                  suffix: 'pcs',
                  color: const Color(0xFF1976D2),
                  onTap: onProdukTap,
                ),
              ),
              const SizedBox(width: AppSizes.sm + 2),
              Expanded(
                child: _kpiCard(
                  title: 'TOKO SELESAI',
                  current: deliveredStores,
                  total: totalStoresToday,
                  suffix: 'toko',
                  color: const Color(0xFFE65100),
                  onTap: onTokoTap,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.sm + 2),
          _performaCard(),
          const SizedBox(height: AppSizes.sm + 2),
          _ringkasanCard(),
        ],
      ),
    );
  }

  // ============ KPI ============
  Widget _kpiCard({
    required String title,
    required int current,
    required int total,
    required String suffix,
    required Color color,
    VoidCallback? onTap,
  }) {
    final pct = total == 0 ? 0.0 : (current / total).clamp(0.0, 1.0);
    return _whiteBox(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _label(title)),
              if (onTap != null)
                const Icon(Icons.chevron_right_rounded,
                    size: 18, color: _muted),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$current',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                  TextSpan(
                    text: ' / $total $suffix',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          _bar(pct, color),
        ],
      ),
    );
  }

  Widget _performaCard() {
    const color = Color(0xFF00ACC1);
    return _whiteBox(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _label('PERFORMA HARIAN')),
              Text(
                '${dailyPerformance.toStringAsFixed(1)}%',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _bar((dailyPerformance / 100).clamp(0.0, 1.0), color),
        ],
      ),
    );
  }

  // ============ RINGKASAN PRODUK ============
  Widget _ringkasanCard() {
    final selisih = realShippedQty - targetQty;
    return _whiteBox(
      padding: const EdgeInsets.all(AppSizes.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('RINGKASAN PRODUK'),
          const SizedBox(height: AppSizes.md),
          if (productSummary.isEmpty)
            const Text(
              'Belum ada orderan',
              style: TextStyle(fontSize: 12, color: _muted),
            )
          else
            ProductChipGrid(products: productSummary),
          const SizedBox(height: AppSizes.lg),
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSizes.md),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(AppSizes.radiusMd),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  _stat('TARGET', '$targetQty', _ink),
                  _divider(),
                  _stat(
                      'REAL KIRIM', '$realShippedQty', const Color(0xFF16A34A)),
                  _divider(),
                  _stat(
                    'SELISIH',
                    selisih > 0 ? '+$selisih' : '$selisih',
                    selisih < 0
                        ? const Color(0xFFDC2626)
                        : selisih > 0
                            ? const Color(0xFF1976D2)
                            : _muted,
                  ),
                  _divider(),
                  _stat(
                    'SISA',
                    '$returQty',
                    returQty > 0 ? const Color(0xFFDC2626) : _muted,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String title, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: color,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: _muted,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  // ============ HELPER ============
  Widget _divider() => const VerticalDivider(
        width: 1,
        thickness: 1,
        color: Color(0xFFE5E7EB),
      );

  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: _muted,
          letterSpacing: 0.6,
        ),
      );

  Widget _bar(double value, Color color) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: value,
          minHeight: 6,
          color: color,
          backgroundColor: color.withValues(alpha: 0.12),
        ),
      );

  Widget _whiteBox({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(AppSizes.md),
    VoidCallback? onTap,
  }) {
    final radius = BorderRadius.circular(AppSizes.radiusLg);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7A4F00).withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
