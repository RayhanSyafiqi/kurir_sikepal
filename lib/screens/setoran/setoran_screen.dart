import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/formatters.dart';
import '../../models/setoran_model.dart';
import '../../services/report_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/month_nav_bar.dart';
import '../../widgets/yellow_header.dart';

/// Setoran kurir:
/// - Belum disetor: sudah ditagih ke toko (PAID), uang belum diterima admin.
/// - Sudah disetor: sudah diterima admin (VERIFIED), per bulan tanggal order.
class SetoranScreen extends StatefulWidget {
  const SetoranScreen({super.key});

  @override
  State<SetoranScreen> createState() => _SetoranScreenState();
}

class _SetoranScreenState extends State<SetoranScreen> {
  static const _cashColor = Color(0xFF2E7D32);
  static const _transferColor = Color(0xFF1976D2);

  bool _loading = true;
  String? _error;
  SetoranData? _data;
  int _tab = 0; // 0 = belum disetor, 1 = sudah disetor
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
      final data =
          await ReportService.getSetoran(startDate: start, endDate: end);
      if (!mounted) return;
      setState(() {
        _data = data;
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
          const YellowHeader(
            title: 'Setoran',
            subtitle: 'Uang tagihan yang diserahkan ke admin',
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading && _data == null) return const LoadingState();
    if (_error != null && _data == null) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    final d = _data!;
    final items = _tab == 0 ? d.pending : d.done;

    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.accent,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSizes.xl),
        children: [
          const SizedBox(height: AppSizes.md),
          _heroCard(d),
          const SizedBox(height: AppSizes.lg),
          _tabs(d),
          if (_tab == 1) ...[
            MonthNavBar(month: _month, onChanged: _changeMonth),
            const SizedBox(height: AppSizes.sm),
            _doneSummary(d),
          ],
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSizes.lg),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          const SizedBox(height: AppSizes.sm),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSizes.xl),
              child: EmptyState(
                icon: _tab == 0
                    ? Icons.task_alt_rounded
                    : Icons.inventory_2_outlined,
                message: _tab == 0
                    ? 'Semua tagihan sudah disetor ke admin'
                    : 'Belum ada setoran yang diterima admin di bulan ini',
              ),
            )
          else
            ...items.map(_itemTile),
        ],
      ),
    );
  }

  // ============ KARTU UTAMA: BELUM DISETOR ============
  Widget _heroCard(SetoranData d) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        gradient: AppColors.accentGradient,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
        boxShadow: AppColors.glow(AppColors.accent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.savings_rounded,
                    size: 16, color: Colors.white),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'BELUM DISETOR',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${d.pendingCount} nota',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.md),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              Formatters.currency(d.pendingAmount),
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            d.pendingCount == 0
                ? 'Tidak ada uang yang perlu disetor'
                : 'Sudah ditagih ke toko, menunggu diterima admin',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: AppSizes.md),
          Row(
            children: [
              Expanded(
                child: _heroChip(Icons.payments_rounded, 'Cash', d.pendingCash),
              ),
              const SizedBox(width: AppSizes.sm),
              Expanded(
                child: _heroChip(Icons.account_balance_rounded, 'Transfer',
                    d.pendingTransfer),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroChip(IconData icon, String label, double amount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Formatters.currency(amount),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============ TAB ============
  Widget _tabs(SetoranData d) {
    Widget tab(int i, String label, int count) {
      final active = _tab == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tab = i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              gradient: active ? AppColors.accentGradient : null,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              '$label ($count)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: active ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(
        children: [
          tab(0, 'Belum Disetor', d.pendingCount),
          tab(1, 'Sudah Disetor', d.doneCount),
        ],
      ),
    );
  }

  Widget _doneSummary(SetoranData d) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSizes.lg, AppSizes.sm, AppSizes.lg, AppSizes.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Diterima admin: ${Formatters.currency(d.doneAmount)}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: AppSizes.md,
            runSpacing: 2,
            children: [
              _methodAmount(_cashColor, 'Cash', d.doneCash),
              _methodAmount(_transferColor, 'Transfer', d.doneTransfer),
            ],
          ),
        ],
      ),
    );
  }

  Widget _methodAmount(Color c, String label, double amount) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            '$label ${Formatters.currency(amount)}',
            style:
                const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      );

  // ============ ITEM ============
  Widget _itemTile(SetoranItem it) {
    final isCash = it.paymentMethod == 'CASH';
    final methodColor = isCash ? _cashColor : _transferColor;
    final subtitle = [
      if (it.isExtra) 'Orderan tambahan' else if (it.route != null) it.route!,
      'Order ${Formatters.date(it.date)}',
    ].join(' • ');

    return Container(
      margin:
          const EdgeInsets.fromLTRB(AppSizes.lg, AppSizes.sm, AppSizes.lg, 0),
      padding: const EdgeInsets.all(AppSizes.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: (it.isExtra ? AppColors.purple : AppColors.accent)
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              it.isExtra ? Icons.flash_on_rounded : Icons.storefront_rounded,
              size: 20,
              color: it.isExtra ? AppColors.purple : AppColors.accent,
            ),
          ),
          const SizedBox(width: AppSizes.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  it.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (it.paidAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Dibayar ${Formatters.dateTime(it.paidAt!)}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textHint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSizes.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Formatters.currency(it.amount),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              if (it.paymentMethod != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: methodColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    it.paymentMethod!,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: methodColor,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
