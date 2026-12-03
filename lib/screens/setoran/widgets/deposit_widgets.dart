import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/setoran_model.dart';
import '../../../services/report_service.dart';
import 'expense_sheets.dart';

const _green = Color(0xFF16A34A);

({String label, Color color, IconData icon}) depositStatusInfo(Deposit d) {
  if (d.isApproved) {
    return (
      label: 'Disetujui',
      color: _green,
      icon: Icons.check_circle_rounded
    );
  }
  if (d.isRejected) {
    return (label: 'Ditolak', color: expenseColor, icon: Icons.cancel_rounded);
  }
  return (
    label: 'Menunggu admin',
    color: AppColors.info,
    icon: Icons.hourglass_top_rounded
  );
}

/// Riwayat singkat pengajuan setoran (menunggu dulu, lalu terbaru).
class DepositHistory extends StatelessWidget {
  final List<Deposit> deposits;
  final ValueChanged<Deposit> onTap;

  const DepositHistory(
      {super.key, required this.deposits, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sorted = [...deposits]..sort((a, b) {
        if (a.isPending != b.isPending) return a.isPending ? -1 : 1;
        return (b.createdAt ?? DateTime(0))
            .compareTo(a.createdAt ?? DateTime(0));
      });
    final shown = sorted.take(3).toList();

    return Padding(
      padding:
          const EdgeInsets.fromLTRB(AppSizes.lg, AppSizes.md, AppSizes.lg, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              'PENGAJUAN SETORAN',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: AppColors.textHint,
                letterSpacing: 0.6,
              ),
            ),
          ),
          for (final d in shown) ...[
            _DepositTile(deposit: d, onTap: () => onTap(d)),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}

class _DepositTile extends StatelessWidget {
  final Deposit deposit;
  final VoidCallback onTap;
  const _DepositTile({required this.deposit, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final info = depositStatusInfo(deposit);
    final d = deposit;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppSizes.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        child: Container(
          padding: const EdgeInsets.all(AppSizes.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSizes.radiusLg),
            border: Border.all(color: info.color.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Icon(info.icon, color: info.color, size: 22),
              const SizedBox(width: AppSizes.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: info.color,
                      ),
                    ),
                    Text(
                      d.isRejected && (d.rejectReason?.isNotEmpty ?? false)
                          ? 'Alasan: ${d.rejectReason}'
                          : '${d.cashPayments.length} toko'
                              '${d.createdAt == null ? '' : ' • ${Formatters.dateTime(d.createdAt!)}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Text(
                Formatters.currency(d.amount),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.textHint, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rincian satu pengajuan setoran.
Future<void> showDepositDetailSheet(BuildContext context, Deposit d) {
  final info = depositStatusInfo(d);
  // Foto bukti hanya ada di detail → ambil sekali
  final proof = d.hasProof ? ReportService.getDepositProof(d.id) : null;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (ctx, scroll) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(
              AppSizes.xl, AppSizes.md, AppSizes.xl, AppSizes.xl),
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                margin: const EdgeInsets.only(bottom: AppSizes.lg),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            Row(
              children: [
                Icon(info.icon, color: info.color),
                const SizedBox(width: 8),
                Text(
                  info.label,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: info.color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                if (d.createdAt != null)
                  'Diajukan ${Formatters.dateTime(d.createdAt!)}',
                if (d.reviewedAt != null)
                  '${d.isApproved ? 'Disetujui' : 'Diproses'} ${Formatters.dateTime(d.reviewedAt!)}'
                      '${d.reviewedBy == null ? '' : ' oleh ${d.reviewedBy}'}',
              ].join('\n'),
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary, height: 1.4),
            ),
            if (d.isRejected && (d.rejectReason?.isNotEmpty ?? false)) ...[
              const SizedBox(height: AppSizes.md),
              Container(
                padding: const EdgeInsets.all(AppSizes.md),
                decoration: BoxDecoration(
                  color: expenseColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                ),
                child: Text(
                  'Alasan ditolak: ${d.rejectReason}\n'
                  'Toko-toko ini bisa diajukan ulang.',
                  style: const TextStyle(
                      fontSize: 12, color: expenseColor, height: 1.4),
                ),
              ),
            ],
            const SizedBox(height: AppSizes.lg),
            _row('Cash (${d.cashPayments.length} toko)',
                '+${Formatters.currency(d.cashAmount)}', _green),
            if (d.expenseAmount > 0)
              _row('Pengeluaran (${d.expenses.length})',
                  '−${Formatters.currency(d.expenseAmount)}', expenseColor),
            const Divider(height: 20),
            _row('Uang diserahkan', Formatters.currency(d.amount),
                AppColors.textPrimary,
                bold: true),
            if (d.note?.isNotEmpty ?? false) ...[
              const SizedBox(height: AppSizes.md),
              Text('Catatan: ${d.note}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
            ],
            const SizedBox(height: AppSizes.lg),
            if (proof != null) ...[
              const Text(
                'FOTO BUKTI SETORAN',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textHint,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 6),
              FutureBuilder<String?>(
                future: proof,
                builder: (ctx, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const SizedBox(
                      height: 160,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final data = snap.data;
                  if (data == null) {
                    return const Text('Foto bukti tidak dapat dimuat',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary));
                  }
                  try {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                      child: Image.memory(
                        base64Decode(data.startsWith('data:')
                            ? data.split(',').last
                            : data),
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    );
                  } catch (_) {
                    return const Text('Foto bukti rusak',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary));
                  }
                },
              ),
              const SizedBox(height: AppSizes.lg),
            ],
            for (final p in d.cashPayments)
              _row(p.name.toUpperCase(), Formatters.currency(p.amount),
                  AppColors.textPrimary),
            for (final e in d.expenses)
              _row(e.description, '−${Formatters.currency(e.amount)}',
                  expenseColor),
          ],
        ),
      ),
    ),
  );
}

Widget _row(String label, String value, Color color, {bool bold = false}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: bold ? 14 : 12,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
              color: bold ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 18 : 13,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    ),
  );
}
