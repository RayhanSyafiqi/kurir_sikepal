import 'package:flutter/material.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/user_model.dart';

class TransaksiSummaryCard extends StatelessWidget {
  final User? user;

  /// Nota yang sudah ditagih (lunas).
  final int collectedNota;

  /// Jumlah semua nota pada tanggal ini.
  final int totalNota;

  /// Qty yang benar-benar terkirim pada tanggal ini (default: kemarin).
  final int realShippedQty;

  /// Jumlah toko yang melewati tenggat pembayaran.
  final int warningStores;

  /// Total sisa (tidak terjual) semua toko pada tanggal ini.
  final int returQty;

  /// Total uang yang sudah ditagih.
  final double collectedAmount;

  /// Total piutang (sudah dikirim, belum ditagih).
  final double piutangAmount;

  const TransaksiSummaryCard({
    super.key,
    required this.user,
    required this.collectedNota,
    required this.totalNota,
    required this.realShippedQty,
    required this.warningStores,
    required this.returQty,
    required this.collectedAmount,
    required this.piutangAmount,
  });

  static const _muted = Color(0xFF9CA3AF);
  static const _green = Color(0xFF16A34A);
  static const _red = Color(0xFFDC2626);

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
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _tagihanCard()),
                const SizedBox(width: AppSizes.sm + 2),
                Expanded(
                  child: _countCard(
                    title: 'REAL KIRIM',
                    value: realShippedQty,
                    suffix: 'pcs',
                    color: _green,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSizes.sm + 2),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _countCard(
                    title: 'WARNING',
                    value: warningStores,
                    suffix: 'toko',
                    caption: 'lewat tenggat',
                    color: warningStores > 0 ? _red : _muted,
                  ),
                ),
                const SizedBox(width: AppSizes.sm + 2),
                Expanded(
                  child: _countCard(
                    title: 'SISA PRODUK',
                    value: returQty,
                    suffix: 'pcs',
                    color: const Color(0xFFF57C00),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSizes.sm + 2),
          _pendapatanCard(),
        ],
      ),
    );
  }

  // ============ TAGIHAN ============
  Widget _tagihanCard() {
    final pct = totalNota == 0 ? 0.0 : collectedNota / totalNota;
    return _whiteBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('TAGIHAN'),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$collectedNota',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: _green,
                    ),
                  ),
                  const TextSpan(
                    text: ' / ',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _muted,
                    ),
                  ),
                  TextSpan(
                    text: '$totalNota',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const TextSpan(
                    text: ' nota',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          _bar(pct, _green),
        ],
      ),
    );
  }

  Widget _countCard({
    required String title,
    required int value,
    required String suffix,
    String? caption,
    required Color color,
  }) {
    return _whiteBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(title),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$value',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                  TextSpan(
                    text: ' $suffix',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            _caption(caption),
          ],
        ],
      ),
    );
  }

  // ============ PENDAPATAN ============
  Widget _pendapatanCard() {
    final total = collectedAmount + piutangAmount;
    final pct = total == 0 ? 0.0 : collectedAmount / total;
    return _whiteBox(
      padding: const EdgeInsets.all(AppSizes.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('PENDAPATAN'),
          const SizedBox(height: AppSizes.md),
          Row(
            children: [
              Expanded(
                child: _money('SUDAH TERTAGIH', collectedAmount, _green),
              ),
              Container(width: 1, height: 34, color: const Color(0xFFE5E7EB)),
              const SizedBox(width: AppSizes.md),
              Expanded(
                child: _money(
                  'PIUTANG',
                  piutangAmount,
                  piutangAmount > 0 ? _red : _muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.md),
          _bar(pct, _green),
        ],
      ),
    );
  }

  Widget _money(String label, double value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _caption(label),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            Formatters.currency(value),
            maxLines: 1,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  // ============ HELPER ============
  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: _muted,
          letterSpacing: 0.6,
        ),
      );

  Widget _caption(String text) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: _muted,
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
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7A4F00).withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}
