import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/formatters.dart';
import '../../models/performa_model.dart';
import '../../services/report_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/month_nav_bar.dart';
import '../../widgets/yellow_header.dart';

/// Performa kurir per bulan. Skor = rata-rata % penjualan (dibanding kurir
/// tertinggi) dan % tagihan tepat waktu (sama dengan dashboard admin).
class PerformaScreen extends StatefulWidget {
  const PerformaScreen({super.key});

  @override
  State<PerformaScreen> createState() => _PerformaScreenState();
}

class _PerformaScreenState extends State<PerformaScreen> {
  bool _loading = true;
  String? _error;
  PerformaResult? _result;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month, 1);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final (start, end) = MonthNavBar.range(_month);
      final r = await ReportService.getPerforma(startDate: start, endDate: end);
      if (!mounted) return;
      setState(() {
        _result = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _changeMonth(DateTime m) {
    setState(() => _month = m);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          YellowHeader(
            title: 'Performa Saya',
            subtitle: MonthNavBar.label(_month),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading && _result == null) return const LoadingState();
    if (_error != null && _result == null) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    final r = _result!;
    final p = r.performa;

    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.accent,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSizes.xl),
        children: [
          MonthNavBar(month: _month, onChanged: _changeMonth),
          if (_loading)
            const Padding(
              padding:
                  EdgeInsets.fromLTRB(AppSizes.lg, AppSizes.sm, AppSizes.lg, 0),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          const SizedBox(height: AppSizes.md),
          if (p == null)
            const Padding(
              padding: EdgeInsets.only(top: AppSizes.xl),
              child: EmptyState(
                icon: Icons.insights_rounded,
                message: 'Belum ada aktivitas di bulan ini',
              ),
            )
          else ...[
            _scoreCard(p, r),
            const SizedBox(height: AppSizes.md),
            _ratesCard(p),
            const SizedBox(height: AppSizes.md),
            _sectionTitle('PENGIRIMAN'),
            _statsGrid(p),
            const SizedBox(height: AppSizes.md),
            _sectionTitle('KEUANGAN'),
            _moneyCard(p),
          ],
        ],
      ),
    );
  }

  // ============ SKOR ============
  static String _scoreLabel(double? s) {
    if (s == null) return 'Belum ada data';
    if (s >= 85) return 'Sangat Baik';
    if (s >= 70) return 'Baik';
    if (s >= 50) return 'Cukup';
    return 'Perlu Ditingkatkan';
  }

  static String _pct(double? v) =>
      v == null ? '-' : '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)}%';

  Widget _scoreCard(Performa p, PerformaResult r) {
    final score = p.score;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        gradient: AppColors.accentGradient,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
        boxShadow: AppColors.glow(AppColors.accent),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: (score ?? 0) / 100,
                  strokeWidth: 9,
                  strokeCap: StrokeCap.round,
                  backgroundColor: Colors.white.withValues(alpha: 0.25),
                  valueColor: const AlwaysStoppedAnimation(Colors.white),
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        score == null ? '-' : score.toStringAsFixed(0),
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          height: 1,
                        ),
                      ),
                      Text(
                        'SKOR',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSizes.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _scoreLabel(score),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Dari penjualan & ketepatan waktu penagihan',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                if (r.rank != null) ...[
                  const SizedBox(height: AppSizes.md),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.emoji_events_rounded,
                            size: 14, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          'Peringkat ${r.rank} dari ${r.totalCouriers} kurir',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============ PERSENTASE ============
  Widget _ratesCard(Performa p) {
    return _whiteCard(
      child: Column(
        children: [
          _rateRow(
            icon: Icons.schedule_rounded,
            label: 'Tagihan Tepat Waktu',
            detail: '${p.lateNotes} dari ${p.notes} nota lewat tenggat',
            rate: p.onTimeRate,
            color: AppColors.warning,
          ),
          const Divider(height: AppSizes.xl),
          _rateRow(
            icon: Icons.how_to_reg_rounded,
            label: 'Kehadiran',
            detail: '${p.presentDays} dari ${p.assignedDays} hari tugas',
            rate: p.attendanceRate,
            color: AppColors.success,
          ),
          if (p.pendingAttendance > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  const Icon(Icons.hourglass_top_rounded,
                      size: 13, color: AppColors.warning),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${p.pendingAttendance} absensi menunggu persetujuan admin',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: AppSizes.xl),
          _rateRow(
            icon: Icons.payments_rounded,
            label: 'Tertagih',
            detail:
                '${Formatters.currency(p.collected)} dari ${Formatters.currency(p.billed)}',
            rate: p.collectionRate,
            color: AppColors.info,
          ),
          const Divider(height: AppSizes.xl),
          _rateRow(
            icon: Icons.photo_camera_rounded,
            label: 'Bukti Kirim',
            detail: '${p.withProof} dari ${p.proofOrders} order',
            rate: p.proofRate,
            color: AppColors.purple,
          ),
        ],
      ),
    );
  }

  Widget _rateRow({
    required IconData icon,
    required String label,
    required String detail,
    required double? rate,
    required Color color,
  }) {
    return Column(
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: AppSizes.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              _pct(rate),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: rate == null ? AppColors.textHint : color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: (rate ?? 0) / 100,
            minHeight: 6,
            backgroundColor: AppColors.border,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }

  // ============ STATISTIK PENGIRIMAN ============
  Widget _statsGrid(Performa p) {
    final stats = [
      (Icons.receipt_long_rounded, 'Order', '${p.orders}', AppColors.accent),
      (
        Icons.storefront_rounded,
        'Toko',
        '${p.stores}',
        const Color(0xFFF57C00)
      ),
      (
        Icons.local_shipping_rounded,
        'Terkirim',
        '${p.shipped} pcs',
        AppColors.info
      ),
      (
        Icons.assignment_return_rounded,
        'Retur',
        '${p.retur} pcs',
        AppColors.danger
      ),
      (Icons.inventory_2_rounded, 'Sisa', '${p.sisa} pcs', AppColors.warning),
      (
        Icons.flash_on_rounded,
        'Extra Order',
        '${p.extraCount}',
        AppColors.purple
      ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
      child: GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: AppSizes.sm + 2,
        mainAxisSpacing: AppSizes.sm + 2,
        childAspectRatio: 1.05,
        children: [
          for (final (icon, label, value, color) in stats)
            Container(
              padding: const EdgeInsets.all(AppSizes.sm + 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                boxShadow: AppColors.softShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, size: 20, color: color),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          value,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ============ KEUANGAN ============
  Widget _moneyCard(Performa p) {
    final notDeposited = (p.collected - p.deposited).clamp(0, double.infinity);
    final unpaid = (p.billed - p.collected).clamp(0, double.infinity);
    return _whiteCard(
      child: Column(
        children: [
          _moneyRow('Penjualan dari pengiriman', p.sales, AppColors.textPrimary,
              bold: true),
          if (p.extraSales > 0)
            _moneyRow('  termasuk extra order', p.extraSales,
                AppColors.textSecondary),
          const Divider(height: AppSizes.lg),
          _moneyRow(
              'Tagihan yang harus ditagih', p.billed, AppColors.textPrimary,
              bold: true),
          _moneyRow('Belum ditagih', unpaid.toDouble(), AppColors.danger),
          _moneyRow('Tertagih, belum disetor', notDeposited.toDouble(),
              AppColors.warning),
          _moneyRow('Sudah disetor ke admin', p.deposited, AppColors.success),
        ],
      ),
    );
  }

  Widget _moneyRow(String label, double amount, Color color,
      {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: bold ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
          Text(
            Formatters.currency(amount),
            style: TextStyle(
              fontSize: bold ? 15 : 13,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ============ HELPER ============
  Widget _whiteCard({required Widget child}) => Container(
        margin: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
        padding: const EdgeInsets.all(AppSizes.lg),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
          boxShadow: AppColors.softShadow,
        ),
        child: child,
      );

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSizes.lg, AppSizes.sm, AppSizes.lg, AppSizes.sm),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 16,
              decoration: BoxDecoration(
                gradient: AppColors.accentGradient,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      );
}
