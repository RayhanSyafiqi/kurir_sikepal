import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_sizes.dart';

/// Pemilih bulan: ‹ Bulan Tahun ›. Tidak bisa melewati bulan ini.
class MonthNavBar extends StatelessWidget {
  /// Tanggal apa saja di dalam bulan terpilih (biasanya tanggal 1).
  final DateTime month;
  final ValueChanged<DateTime> onChanged;
  final EdgeInsetsGeometry padding;

  const MonthNavBar({
    super.key,
    required this.month,
    required this.onChanged,
    this.padding =
        const EdgeInsets.fromLTRB(AppSizes.lg, AppSizes.md, AppSizes.lg, 0),
  });

  static const _months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember'
  ];

  static String label(DateTime m) => '${_months[m.month - 1]} ${m.year}';

  /// Rentang tanggal bulan [m]: tanggal 1 s/d akhir bulan (atau hari ini).
  static (DateTime, DateTime) range(DateTime m) {
    final start = DateTime(m.year, m.month, 1);
    final last = DateTime(m.year, m.month + 1, 0);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return (start, last.isAfter(today) ? today : last);
  }

  static bool isCurrentMonth(DateTime m) {
    final now = DateTime.now();
    return m.year == now.year && m.month == now.month;
  }

  @override
  Widget build(BuildContext context) {
    final isCurrent = isCurrentMonth(month);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          _navBtn(
            Icons.chevron_left_rounded,
            () => onChanged(DateTime(month.year, month.month - 1, 1)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: AppColors.softShadow,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppColors.brandYellow.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.calendar_month_rounded,
                        size: 16, color: Color(0xFFB78600)),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isCurrent ? 'Bulan Ini • ${label(month)}' : label(month),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _navBtn(
            Icons.chevron_right_rounded,
            isCurrent
                ? null
                : () => onChanged(DateTime(month.year, month.month + 1, 1)),
          ),
        ],
      ),
    );
  }

  Widget _navBtn(IconData icon, VoidCallback? onTap) {
    final enabled = onTap != null;
    return Material(
      color: enabled ? Colors.white : const Color(0xFFF3F4F6),
      elevation: enabled ? 3 : 0,
      shadowColor: const Color(0x331F2937),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            icon,
            color: enabled ? AppColors.accent : const Color(0xFFD1D5DB),
          ),
        ),
      ),
    );
  }
}
