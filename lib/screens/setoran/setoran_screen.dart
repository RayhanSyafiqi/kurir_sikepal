import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/formatters.dart';
import '../../models/setoran_model.dart';
import '../../services/report_service.dart';
import '../../widgets/date_nav_bar.dart';
import '../../widgets/error_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/yellow_header.dart';
import 'create_deposit_screen.dart';
import 'widgets/deposit_widgets.dart';
import 'widgets/expense_sheets.dart';

/// Setoran kurir per tanggal bayar:
/// cash yang diterima − pengeluaran = uang yang harus disetor ke admin.
class SetoranScreen extends StatefulWidget {
  const SetoranScreen({super.key});

  @override
  State<SetoranScreen> createState() => _SetoranScreenState();
}

class _SetoranScreenState extends State<SetoranScreen> {
  static const _green = Color(0xFF16A34A);

  bool _loading = true;
  String? _error;
  SetoranHarian? _data;
  List<Deposit> _deposits = [];
  DateTime _date = DateTime.now();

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
      final results = await Future.wait([
        ReportService.getSetoranHarian(_date),
        // Riwayat pengajuan tidak boleh menggagalkan halaman
        ReportService.getDeposits().catchError((_) => <Deposit>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _data = results[0] as SetoranHarian;
        _deposits = results[1] as List<Deposit>;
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

  Future<void> _addExpense() async {
    final saved = await showAddExpenseSheet(context);
    if (!saved || !mounted) return;
    _snack('Pengeluaran disimpan');
    _load();
  }

  Future<void> _openExpense(Expense e) async {
    final deleted = await showExpenseDetailSheet(
      context,
      e,
      canDelete:
          (_data?.isToday ?? false) && !e.verified && !e.awaitingApproval,
    );
    if (!deleted || !mounted) return;
    _snack('Pengeluaran dihapus');
    _load();
  }

  Future<void> _createDeposit() async {
    final ok = await CreateDepositScreen.open(context);
    if (!ok || !mounted) return;
    _snack('Setoran diajukan, menunggu persetujuan admin');
    _load();
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final isToday = DateNavBar.isSameDay(_date, DateTime.now());
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const YellowHeader(
            title: 'Setoran',
            subtitle: 'Uang cash & pengeluaran',
          ),
          Expanded(child: _body()),
        ],
      ),
      floatingActionButton: isToday && _data != null
          ? FloatingActionButton.extended(
              onPressed: _addExpense,
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Pengeluaran',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          : null,
    );
  }

  Widget _body() {
    if (_loading && _data == null) return const LoadingState();
    if (_error != null && _data == null) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    final d = _data!;

    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.accent,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          const SizedBox(height: AppSizes.md),
          _pendingCard(d),
          if (_deposits.isNotEmpty)
            DepositHistory(
              deposits: _deposits,
              onTap: (dep) => showDepositDetailSheet(context, dep),
            ),
          DateNavBar(
            selectedDate: _date,
            onChanged: (v) {
              setState(() => _date = v);
              _load();
            },
          ),
          if (_loading)
            const Padding(
              padding:
                  EdgeInsets.fromLTRB(AppSizes.lg, AppSizes.sm, AppSizes.lg, 0),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          const SizedBox(height: AppSizes.md),
          _summaryCard(d),
          _section(
            title: 'Pembayaran Cash',
            trailing: '${d.cashPayments.length} toko',
          ),
          if (d.cashPayments.isEmpty)
            const _EmptyLine('Belum ada toko yang membayar cash di tanggal ini')
          else
            ...d.cashPayments.map(_cashTile),
          _section(
            title: 'Pengeluaran',
            trailing: d.expenses.isEmpty
                ? null
                : '−${Formatters.currency(d.expenseTotal)}',
            trailingColor: expenseColor,
          ),
          if (d.expenses.isEmpty)
            _EmptyLine(d.isToday
                ? 'Belum ada pengeluaran. Ketuk "+ Pengeluaran" untuk menambah.'
                : 'Tidak ada pengeluaran di tanggal ini')
          else
            ...d.expenses.map(_expenseTile),
        ],
      ),
    );
  }

  // ============ CASH BELUM DISETOR ============
  Widget _pendingCard(SetoranHarian d) {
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
              Expanded(
                child: Text(
                  'CASH BELUM DISETOR',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white.withValues(alpha: 0.9),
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
                  '${d.pendingCashCount} nota',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              Formatters.currency(d.pendingCash),
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            d.pendingCash == 0
                ? 'Semua uang cash sudah disetor'
                : 'Uang cash yang masih Anda pegang (semua tanggal)',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          if (d.pendingCash > 0) ...[
            const SizedBox(height: AppSizes.md),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton.icon(
                onPressed: _createDeposit,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.accentDark,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  ),
                ),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text(
                  'Setor ke Admin',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ============ RINGKASAN TANGGAL ============
  Widget _summaryCard(SetoranHarian d) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
        boxShadow: AppColors.softShadow,
      ),
      child: Column(
        children: [
          _sumRow(
              'Cash diterima', '+${Formatters.currency(d.cashTotal)}', _green),
          const SizedBox(height: 10),
          _sumRow('Pengeluaran', '−${Formatters.currency(d.expenseTotal)}',
              d.expenseTotal > 0 ? expenseColor : AppColors.textHint),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSizes.md),
            child: Divider(height: 1, color: Color(0xFFE5E7EB)),
          ),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Harus disetor',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                Formatters.currency(d.netTotal),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: d.netTotal < 0 ? expenseColor : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          if (d.netTotal < 0) ...[
            const SizedBox(height: 6),
            const Text(
              'Pengeluaran lebih besar dari cash yang diterima',
              style: TextStyle(fontSize: 11, color: expenseColor),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sumRow(String label, String value, Color color) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }

  // ============ DAFTAR ============
  Widget _section({
    required String title,
    String? trailing,
    Color trailingColor = AppColors.textSecondary,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSizes.lg, AppSizes.xl, AppSizes.lg, AppSizes.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: trailingColor,
              ),
            ),
        ],
      ),
    );
  }

  Widget _cashTile(CashPayment p) {
    final sub = [
      if (p.isExtra) 'Orderan tambahan' else if (p.route != null) p.route!,
      if (p.orderDate != null) 'Nota ${Formatters.date(p.orderDate!)}',
    ].join(' • ');
    final time = p.paidAt == null
        ? ''
        : '${p.paidAt!.hour.toString().padLeft(2, '0')}:${p.paidAt!.minute.toString().padLeft(2, '0')}';

    return _tile(
      leading: Text(
        time,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.textSecondary,
        ),
      ),
      title: p.name,
      subtitle: sub,
      amount: Formatters.currency(p.amount),
      amountColor: AppColors.textPrimary,
      badge: p.deposited
          ? 'Sudah disetor'
          : p.awaitingApproval
              ? 'Menunggu admin'
              : 'Belum disetor',
      badgeColor: p.deposited
          ? _green
          : p.awaitingApproval
              ? AppColors.info
              : AppColors.accent,
    );
  }

  Widget _expenseTile(Expense e) {
    final time = e.createdAt == null
        ? null
        : '${e.createdAt!.hour.toString().padLeft(2, '0')}:${e.createdAt!.minute.toString().padLeft(2, '0')}';
    return _tile(
      leading: Icon(expenseIcon(e.description), size: 20, color: expenseColor),
      leadingBg: expenseColor.withValues(alpha: 0.1),
      title: e.description,
      subtitle:
          time == null ? 'Ketuk untuk lihat bukti' : '$time • Lihat bukti',
      amount: '−${Formatters.currency(e.amount)}',
      amountColor: expenseColor,
      badge: e.verified
          ? 'Diterima admin'
          : e.awaitingApproval
              ? 'Menunggu admin'
              : null,
      badgeColor: e.verified ? _green : AppColors.info,
      onTap: () => _openExpense(e),
    );
  }

  Widget _tile({
    required Widget leading,
    Color leadingBg = const Color(0xFFF3F4F6),
    required String title,
    required String subtitle,
    required String amount,
    required Color amountColor,
    String? badge,
    Color badgeColor = AppColors.accent,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.lg, 0, AppSizes.lg, 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        elevation: 2,
        shadowColor: const Color(0x221F2937),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSizes.radiusLg),
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.md),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: leadingBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: leading,
                ),
                const SizedBox(width: AppSizes.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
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
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSizes.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      amount,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: amountColor,
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: badgeColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyLine extends StatelessWidget {
  final String text;
  const _EmptyLine(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
    );
  }
}
