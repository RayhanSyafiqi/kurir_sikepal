import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/image_stamp.dart';
import '../../models/setoran_model.dart';
import '../../services/report_service.dart';
import '../../widgets/date_nav_bar.dart';
import '../../widgets/error_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/yellow_header.dart';
import 'widgets/expense_sheets.dart';

/// Kurir memilih pembayaran cash (+ pengeluaran) yang diserahkan ke admin,
/// lalu mengajukan setoran. Admin menyetujui setelah mengecek uangnya.
class CreateDepositScreen extends StatefulWidget {
  const CreateDepositScreen({super.key});

  /// Mengembalikan `true` bila setoran berhasil diajukan.
  static Future<bool> open(BuildContext context) async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreateDepositScreen()),
    );
    return ok == true;
  }

  @override
  State<CreateDepositScreen> createState() => _CreateDepositScreenState();
}

class _CreateDepositScreenState extends State<CreateDepositScreen> {
  static const _green = Color(0xFF16A34A);

  bool _loading = true;
  bool _submitting = false;
  String? _error;
  DepositCandidates? _data;
  final _selectedCash = <String>{};
  final _selectedExpense = <String>{};
  final _noteCtrl = TextEditingController();

  /// Foto bukti serah terima uang (sudah bertimestamp WIB).
  Uint8List? _photo;
  bool _processingPhoto = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  String _key(CashPayment p) => '${p.type}:${p.id}';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ReportService.getDepositCandidates();
      if (!mounted) return;
      setState(() {
        _data = data;
        // Default: semua dipilih
        _selectedCash
          ..clear()
          ..addAll(data.cashPayments.map(_key));
        _selectedExpense
          ..clear()
          ..addAll(data.expenses.map((e) => e.id));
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

  List<CashPayment> get _cashChosen => (_data?.cashPayments ?? const [])
      .where((p) => _selectedCash.contains(_key(p)))
      .toList();
  List<Expense> get _expenseChosen => (_data?.expenses ?? const [])
      .where((e) => _selectedExpense.contains(e.id))
      .toList();
  double get _cashTotal => _cashChosen.fold(0.0, (s, p) => s + p.amount);
  double get _expenseTotal => _expenseChosen.fold(0.0, (s, e) => s + e.amount);
  double get _net => _cashTotal - _expenseTotal;

  /// Foto langsung dari kamera (bukan galeri) agar waktunya asli.
  Future<void> _takePhoto() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
      maxWidth: 1280,
      maxHeight: 1280,
    );
    if (picked == null || !mounted) return;
    setState(() => _processingPhoto = true);
    try {
      final stamped = await ImageStamp.addTimestamp(
        await picked.readAsBytes(),
        label: 'BUKTI SETORAN KE ADMIN',
      );
      if (!mounted) return;
      if (stamped.length > 3 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto terlalu besar, coba lagi')),
        );
        return;
      }
      setState(() => _photo = stamped);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memproses foto: $e')),
      );
    } finally {
      if (mounted) setState(() => _processingPhoto = false);
    }
  }

  Future<void> _submit() async {
    if (_photo == null) {
      await _takePhoto();
      if (_photo == null || !mounted) return;
    }
    final cash = _cashChosen;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        ),
        title: const Text('Ajukan setoran?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Serahkan uang tunai ke admin sebesar:',
                style: TextStyle(color: Colors.grey.shade700)),
            const SizedBox(height: 6),
            Text(
              Formatters.currency(_net),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              '${cash.length} toko'
              '${_expenseChosen.isEmpty ? '' : ' • ${_expenseChosen.length} pengeluaran'}. '
              'Admin akan menghitung uangnya lalu menyetujui.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
            child: const Text('Ajukan'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _submitting = true);
    try {
      await ReportService.createDeposit(
        payments: cash,
        expenses: _expenseChosen,
        proof: base64Encode(_photo!),
        note: _noteCtrl.text,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const YellowHeader(
            title: 'Setor ke Admin',
            subtitle: 'Pilih toko yang uangnya diserahkan',
          ),
          Expanded(child: _body()),
        ],
      ),
      bottomNavigationBar:
          _data == null || _data!.cashPayments.isEmpty ? null : _bottomBar(),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingState();
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    final d = _data!;
    if (d.cashPayments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSizes.xl),
          child: Text(
            'Tidak ada uang cash yang perlu disetor.\n'
            'Pembayaran yang sedang menunggu persetujuan admin tidak ditampilkan.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
        ),
      );
    }

    // Kelompokkan per tanggal bayar
    final groups = <DateTime, List<CashPayment>>{};
    for (final p in d.cashPayments) {
      final t = p.paidAt ?? DateTime(2000);
      groups.putIfAbsent(DateTime(t.year, t.month, t.day), () => []).add(p);
    }
    final allCash = _selectedCash.length == d.cashPayments.length;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSizes.xl),
      children: [
        _section(
          'Pembayaran Cash',
          action: TextButton(
            onPressed: () => setState(() {
              if (allCash) {
                _selectedCash.clear();
              } else {
                _selectedCash.addAll(d.cashPayments.map(_key));
              }
            }),
            child: Text(allCash ? 'Batal pilih semua' : 'Pilih semua'),
          ),
        ),
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSizes.lg, AppSizes.sm, AppSizes.lg, 6),
            child: Text(
              'Dibayar ${DateNavBar.format(entry.key)}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.textHint,
                letterSpacing: 0.3,
              ),
            ),
          ),
          ...entry.value.map(_cashTile),
        ],
        if (d.expenses.isNotEmpty) ...[
          _section('Pengeluaran'),
          ...d.expenses.map(_expenseTile),
        ],
        _section('Foto Bukti Setoran'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
          child: _DepositPhotoBox(
            photo: _photo,
            busy: _processingPhoto,
            onTap: _submitting || _processingPhoto ? null : _takePhoto,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSizes.lg, AppSizes.lg, AppSizes.lg, 0),
          child: TextField(
            controller: _noteCtrl,
            maxLength: 300,
            enabled: !_submitting,
            decoration: InputDecoration(
              labelText: 'Catatan untuk admin (opsional)',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSizes.radiusMd),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _section(String title, {Widget? action}) => Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSizes.lg, AppSizes.lg, AppSizes.sm, AppSizes.xs),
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
            if (action != null) action,
          ],
        ),
      );

  Widget _cashTile(CashPayment p) {
    final checked = _selectedCash.contains(_key(p));
    final sub = [
      if (p.isExtra) 'Orderan tambahan' else if (p.route != null) p.route!,
      if (p.orderDate != null) 'Nota ${Formatters.date(p.orderDate!)}',
    ].join(' • ');
    return _checkTile(
      checked: checked,
      onTap: () => setState(() =>
          checked ? _selectedCash.remove(_key(p)) : _selectedCash.add(_key(p))),
      title: p.name,
      subtitle: sub,
      amount: Formatters.currency(p.amount),
      amountColor: AppColors.textPrimary,
    );
  }

  Widget _expenseTile(Expense e) {
    final checked = _selectedExpense.contains(e.id);
    return _checkTile(
      checked: checked,
      onTap: () => setState(() =>
          checked ? _selectedExpense.remove(e.id) : _selectedExpense.add(e.id)),
      title: e.description,
      subtitle: e.createdAt == null ? '' : Formatters.dateTime(e.createdAt!),
      amount: '−${Formatters.currency(e.amount)}',
      amountColor: expenseColor,
      trailing: IconButton(
        tooltip: 'Lihat bukti',
        icon: const Icon(Icons.image_outlined, size: 20),
        color: AppColors.textSecondary,
        onPressed: () => showExpenseDetailSheet(context, e, canDelete: false),
      ),
    );
  }

  Widget _checkTile({
    required bool checked,
    required VoidCallback onTap,
    required String title,
    required String subtitle,
    required String amount,
    required Color amountColor,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.lg, 0, AppSizes.lg, 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        child: InkWell(
          onTap: _submitting ? null : onTap,
          borderRadius: BorderRadius.circular(AppSizes.radiusLg),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.fromLTRB(4, 6, AppSizes.md, 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSizes.radiusLg),
              border: Border.all(
                color: checked ? AppColors.accent : const Color(0xFFE5E7EB),
                width: checked ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: checked,
                  activeColor: AppColors.accent,
                  onChanged: _submitting ? null : (_) => onTap(),
                ),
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
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) trailing,
                Text(
                  amount,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: amountColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar() {
    final canSubmit = !_submitting && _cashChosen.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(
          AppSizes.lg, AppSizes.md, AppSizes.lg, AppSizes.md),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _sumRow('Cash (${_cashChosen.length} toko)',
                '+${Formatters.currency(_cashTotal)}', _green),
            if (_expenseChosen.isNotEmpty)
              _sumRow('Pengeluaran (${_expenseChosen.length})',
                  '−${Formatters.currency(_expenseTotal)}', expenseColor),
            const Divider(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Uang diserahkan',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary),
                  ),
                ),
                Text(
                  Formatters.currency(_net),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: _net < 0 ? expenseColor : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.md),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: canSubmit ? _submit : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2.5),
                      )
                    : Text(
                        _cashChosen.isEmpty
                            ? 'Pilih minimal 1 toko'
                            : _photo == null
                                ? 'Foto Bukti & Ajukan'
                                : 'Ajukan Setoran',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sumRow(String label, String value, Color color) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
            ),
            Text(value,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, color: color)),
          ],
        ),
      );
}

/// Kotak foto bukti setoran: ajakan memotret, atau pratinjau + "Foto ulang".
class _DepositPhotoBox extends StatelessWidget {
  final Uint8List? photo;
  final bool busy;
  final VoidCallback? onTap;

  const _DepositPhotoBox({
    required this.photo,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSizes.radiusLg);
    Widget child;
    if (busy) {
      child = const SizedBox(
        height: 140,
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (photo == null) {
      child = Container(
        height: 140,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
              color: AppColors.accent.withValues(alpha: 0.45), width: 1.5),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.photo_camera_rounded, size: 34, color: AppColors.accent),
            SizedBox(height: 6),
            Text(
              'Foto uang yang diserahkan (wajib)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Tanggal, jam & zona waktu (WIB) tercetak otomatis',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    } else {
      child = Stack(
        children: [
          Image.memory(photo!,
              height: 200, width: double.infinity, fit: BoxFit.cover),
          Positioned(
            left: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF16A34A),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_rounded, size: 14, color: Colors.white),
                  SizedBox(width: 4),
                  Text('Foto siap',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                ],
              ),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Foto ulang',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white),
              ),
            ),
          ),
        ],
      );
    }
    return Material(
      color: Colors.white,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: child),
    );
  }
}
