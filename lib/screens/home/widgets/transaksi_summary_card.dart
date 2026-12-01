import 'package:flutter/material.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/utils/formatters.dart'; // ✅ TAMBAHKAN INI
import '../../../models/user_model.dart';

class TransaksiSummaryCard extends StatelessWidget {
  final User? user;
  final int totalNotaTagihan;
  final int totalNotaTagihanKemarin;
  final int warningStores;
  final int totalSisaProducts;
  final double weeklyPerformance;
  final double totalAmount;
  final double totalPiutang;

  const TransaksiSummaryCard({
    super.key,
    required this.user,
    required this.totalNotaTagihan,
    required this.totalNotaTagihanKemarin,
    required this.warningStores,
    required this.totalSisaProducts,
    required this.weeklyPerformance,
    required this.totalAmount,
    required this.totalPiutang,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSizes.lg, 0, AppSizes.lg, 0),
      padding: const EdgeInsets.all(AppSizes.md + 2),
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
                  child: _kpiCardCount('TAGIHAN', totalNotaTagihan, 'Nota',
                      const Color(0xFF7B1FA2))),
              const SizedBox(width: AppSizes.sm),
              Expanded(
                  child: _kpiCardCount('TGK KEMARIN', totalNotaTagihanKemarin,
                      'Nota', const Color(0xFFC2185B))),
              const SizedBox(width: AppSizes.sm),
              Expanded(
                  child: _kpiCardCount('WARNING', warningStores, 'Toko',
                      const Color(0xFFD32F2F))),
            ],
          ),
          const SizedBox(height: AppSizes.md),
          Row(
            children: [
              Expanded(
                  child: _kpiCardCount('SISA PRODUK', totalSisaProducts, 'Pcs',
                      const Color(0xFFF57C00))),
              const SizedBox(width: AppSizes.md),
              Expanded(child: _kpiPerformance('MINGGUAN', weeklyPerformance)),
            ],
          ),
          const SizedBox(height: AppSizes.md),
          Container(
            padding: const EdgeInsets.all(AppSizes.md),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF7A4F00).withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.account_balance_wallet_rounded,
                        size: 16, color: Color(0xFFB78600)),
                    SizedBox(width: 6),
                    Text('METODE BAYAR',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1F2937),
                            letterSpacing: 0.4)),
                  ],
                ),
                const SizedBox(height: AppSizes.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // ✅ Dibungkus Expanded agar tidak overflow
                    Expanded(
                        child: _paymentItem('TOTAL UANG', totalAmount,
                            const Color(0xFF1F2937))),
                    Expanded(
                        child: _paymentItem(
                            'PIUTANG', totalPiutang, Colors.red.shade700)),
                  ],
                )
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiCardCount(String title, int count, String suffix, Color color) {
    return Container(
      padding: const EdgeInsets.all(AppSizes.sm + 2),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppSizes.radiusLg),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7A4F00).withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration:
                    BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF9CA3AF),
                      letterSpacing: 0.3),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: '$count',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w900, color: color),
                ),
                TextSpan(
                  text: ' $suffix',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: color.withValues(alpha: 0.75)),
                ),
              ]),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiPerformance(String title, double percentage) {
    return Container(
      padding: const EdgeInsets.all(AppSizes.sm + 2),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppSizes.radiusLg),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7A4F00).withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up_rounded,
                  size: 12, color: Color(0xFF673AB7)),
              const SizedBox(width: 4),
              Text(title,
                  style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF9CA3AF),
                      letterSpacing: 0.3)),
            ],
          ),
          const SizedBox(height: 8),
          Text('${percentage.toStringAsFixed(1)}%',
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF673AB7))),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (percentage / 100).clamp(0.0, 1.0),
              minHeight: 5,
              color: const Color(0xFF673AB7),
              backgroundColor: const Color(0xFF673AB7).withValues(alpha: 0.1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentItem(String label, double value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Color(0xFF9CA3AF))),
        const SizedBox(height: 4),
        // ✅ Dibungkus FittedBox agar angka yang panjang mengecil otomatis
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            Formatters.currency(value), // ✅ Ini sekarang sudah dikenali
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w800, color: color),
            maxLines: 1,
          ),
        ),
      ],
    );
  }
}
