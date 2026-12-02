import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/utils/formatters.dart';

/// Kartu uang yang diterima kurir. Total hanya dari CASH, karena pembayaran
/// TRANSFER langsung masuk ke rekening perusahaan (tidak dipegang kurir).
class PaymentMethodCard extends StatelessWidget {
  final double cashAmount;
  final int cashCount;
  final double transferAmount;
  final int transferCount;

  const PaymentMethodCard({
    super.key,
    required this.cashAmount,
    required this.cashCount,
    required this.transferAmount,
    required this.transferCount,
  });

  static const _cashColor = Color(0xFF2E7D32);
  static const _transferColor = Color(0xFF1976D2);

  @override
  Widget build(BuildContext context) {
    // Uang yang dipegang kurir = cash saja
    final total = cashAmount;
    final allPaid = cashAmount + transferAmount;
    final cashRatio = allPaid == 0 ? 0.0 : cashAmount / allPaid;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
        boxShadow: AppColors.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.account_balance_wallet_rounded,
                    size: 16, color: AppColors.accent),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'UANG DITERIMA',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    Formatters.currency(total),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Uang tunai yang dipegang kurir',
            style: TextStyle(fontSize: 11, color: AppColors.textHint),
          ),
          const SizedBox(height: AppSizes.md),

          // Bar proporsi cash vs transfer
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              child: allPaid == 0
                  ? Container(color: AppColors.border)
                  : Row(
                      children: [
                        Expanded(
                          flex: (cashRatio * 1000).round(),
                          child: Container(color: _cashColor),
                        ),
                        Expanded(
                          flex: ((1 - cashRatio) * 1000).round(),
                          child: Container(color: _transferColor),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: AppSizes.md),

          Row(
            children: [
              Expanded(
                child: _methodTile(
                  icon: Icons.payments_rounded,
                  label: 'CASH',
                  amount: cashAmount,
                  count: cashCount,
                  color: _cashColor,
                ),
              ),
              const SizedBox(width: AppSizes.sm + 2),
              Expanded(
                child: _methodTile(
                  icon: Icons.account_balance_rounded,
                  label: 'TRANSFER',
                  amount: transferAmount,
                  count: transferCount,
                  color: _transferColor,
                  note: 'Ke rekening perusahaan',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _methodTile({
    required IconData icon,
    required String label,
    required double amount,
    required int count,
    required Color color,
    String? note,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSizes.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 14, color: Colors.white),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              Formatters.currency(amount),
              maxLines: 1,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$count nota',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(
              note,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: color.withValues(alpha: 0.8),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
