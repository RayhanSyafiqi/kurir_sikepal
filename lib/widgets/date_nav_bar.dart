import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_sizes.dart';

/// Pemilih tanggal: tombol ‹ (mundur 1 hari), tanggal (buka kalender),
/// dan › (maju 1 hari). Tidak bisa melewati hari ini.
class DateNavBar extends StatelessWidget {
  final DateTime selectedDate;
  final ValueChanged<DateTime> onChanged;

  const DateNavBar({
    super.key,
    required this.selectedDate,
    required this.onChanged,
  });

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String format(DateTime d) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu'
    ];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]} ${d.year}';
  }

  /// Label tanggal: "Hari Ini • ...", "Kemarin • ...", atau tanggal saja.
  static String label(DateTime d) {
    final now = DateTime.now();
    if (isSameDay(d, now)) return 'Hari Ini • ${format(d)}';
    if (isSameDay(d, now.subtract(const Duration(days: 1)))) {
      return 'Kemarin • ${format(d)}';
    }
    return format(d);
  }

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(now.year - 2),
      lastDate: now, // tidak bisa pilih tanggal masa depan
    );
    if (picked != null && !isSameDay(picked, selectedDate)) onChanged(picked);
  }

  void _shift(int days) {
    final next = selectedDate.add(Duration(days: days));
    final now = DateTime.now();
    final tomorrow =
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    if (!next.isBefore(tomorrow)) return;
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final isToday = isSameDay(selectedDate, DateTime.now());
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(AppSizes.lg, AppSizes.md, AppSizes.lg, 0),
      child: Row(
        children: [
          _navBtn(Icons.chevron_left_rounded, () => _shift(-1)),
          const SizedBox(width: 8),
          Expanded(
            child: Material(
              color: Colors.white,
              elevation: 3,
              shadowColor: const Color(0x331F2937),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                onTap: () => _pick(context),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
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
                          label(selectedDate),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1F2937),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _navBtn(Icons.chevron_right_rounded, isToday ? null : () => _shift(1)),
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
