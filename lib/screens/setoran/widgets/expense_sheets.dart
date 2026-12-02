import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/image_picker_helper.dart';
import '../../../core/utils/image_stamp.dart';
import '../../../models/setoran_model.dart';
import '../../../services/report_service.dart';

const _ink = Color(0xFF111827);
const _muted = Color(0xFF6B7280);
const expenseColor = Color(0xFFDC2626);

/// Kategori cepat pengeluaran.
const _categories = [
  ('Parkir', Icons.local_parking_rounded),
  ('Bensin', Icons.local_gas_station_rounded),
  ('Tol', Icons.toll_rounded),
  ('Makan', Icons.restaurant_rounded),
  ('Lainnya', Icons.receipt_long_rounded),
];

/// Ikon pengeluaran berdasarkan keterangannya.
IconData expenseIcon(String description) {
  final d = description.toLowerCase();
  for (final (label, icon) in _categories.take(4)) {
    if (d.contains(label.toLowerCase())) return icon;
  }
  if (d.contains('bbm') || d.contains('pertalite')) {
    return Icons.local_gas_station_rounded;
  }
  return Icons.receipt_long_rounded;
}

/// Format input "15000" → "15.000" saat mengetik.
class RupiahInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final trimmed = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final buf = StringBuffer();
    for (var i = 0; i < trimmed.length; i++) {
      if (i > 0 && (trimmed.length - i) % 3 == 0) buf.write('.');
      buf.write(trimmed[i]);
    }
    final text = buf.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  static int parse(String text) =>
      int.tryParse(text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
}

/// Sheet tambah pengeluaran hari ini. Mengembalikan `true` bila tersimpan.
Future<bool> showAddExpenseSheet(BuildContext context) async {
  final amountCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  String? category;
  Uint8List? photo;
  var saving = false;

  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final amount = RupiahInputFormatter.parse(amountCtrl.text);
        final desc = descCtrl.text.trim();
        final canSave =
            !saving && amount > 0 && desc.isNotEmpty && photo != null;

        Future<void> pickPhoto() async {
          final picked = await ImagePickerHelper.pickImage(
            ctx,
            title: 'Foto Bukti Pengeluaran',
          );
          if (picked == null) return;
          final stamped = await ImageStamp.addTimestamp(
            await picked.readAsBytes(),
            label: 'PENGELUARAN',
          );
          if (!ctx.mounted) return;
          if (stamped.length > 2 * 1024 * 1024) {
            _snack(ctx, 'Gambar terlalu besar, coba lagi');
            return;
          }
          setSheet(() => photo = stamped);
        }

        Future<void> save() async {
          FocusScope.of(ctx).unfocus();
          setSheet(() => saving = true);
          try {
            await ReportService.addExpense(
              amount: amount,
              description: desc,
              proof: base64Encode(photo!),
            );
            if (ctx.mounted) Navigator.pop(ctx, true);
          } catch (e) {
            if (!ctx.mounted) return;
            setSheet(() => saving = false);
            _snack(ctx, e.toString().replaceFirst('Exception: ', ''));
          }
        }

        return _SheetFrame(
          bottomInset: MediaQuery.of(ctx).viewInsets.bottom,
          children: [
            const Text(
              'Tambah Pengeluaran',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w900, color: _ink),
            ),
            const SizedBox(height: 4),
            const Text(
              'Mengurangi uang yang harus disetor hari ini',
              style: TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: AppSizes.lg),

            // Kategori cepat
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, icon) in _categories)
                  ChoiceChip(
                    selected: category == label,
                    showCheckmark: false,
                    avatar: Icon(icon,
                        size: 16,
                        color: category == label ? Colors.white : _muted),
                    label: Text(label),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: category == label ? Colors.white : _ink,
                    ),
                    selectedColor: AppColors.accent,
                    backgroundColor: const Color(0xFFF3F4F6),
                    side: BorderSide.none,
                    onSelected: saving
                        ? null
                        : (_) => setSheet(() {
                              category = label;
                              descCtrl.text = label == 'Lainnya' ? '' : label;
                            }),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.lg),

            TextField(
              controller: amountCtrl,
              enabled: !saving,
              keyboardType: TextInputType.number,
              inputFormatters: [RupiahInputFormatter()],
              onChanged: (_) => setSheet(() {}),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              decoration: const InputDecoration(
                labelText: 'Nominal',
                prefixText: 'Rp ',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSizes.md),
            TextField(
              controller: descCtrl,
              enabled: !saving,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setSheet(() {}),
              decoration: const InputDecoration(
                labelText: 'Keterangan',
                hintText: 'Contoh: Parkir di Pasar Baru',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSizes.sm),

            // Foto bukti
            _PhotoBox(photo: photo, onTap: saving ? null : pickPhoto),
            const SizedBox(height: AppSizes.lg),

            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: canSave ? save : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  ),
                ),
                child: saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2.5),
                      )
                    : Text(
                        photo == null
                            ? 'Lengkapi foto bukti dulu'
                            : 'Simpan Pengeluaran',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
              ),
            ),
          ],
        );
      },
    ),
  );
  amountCtrl.dispose();
  descCtrl.dispose();
  return saved == true;
}

/// Detail pengeluaran + foto bukti. Mengembalikan `true` bila dihapus.
Future<bool> showExpenseDetailSheet(
  BuildContext context,
  Expense expense, {
  required bool canDelete,
}) async {
  var deleting = false;
  // Foto bukti hanya ada di detail → ambil sekali
  final detail = ReportService.getExpense(expense.id);
  final deleted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => FutureBuilder<Expense>(
        future: detail,
        builder: (ctx, snap) {
          final e = snap.data ?? expense;
          final loading = snap.connectionState != ConnectionState.done;

          Future<void> delete() async {
            final ok = await showDialog<bool>(
              context: ctx,
              builder: (d) => AlertDialog(
                title: const Text('Hapus pengeluaran?'),
                content:
                    Text('${e.description} • ${Formatters.currency(e.amount)}'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(d, false),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(d, true),
                    style: FilledButton.styleFrom(backgroundColor: Colors.red),
                    child: const Text('Hapus'),
                  ),
                ],
              ),
            );
            if (ok != true || !ctx.mounted) return;
            setSheet(() => deleting = true);
            try {
              await ReportService.deleteExpense(e.id);
              if (ctx.mounted) Navigator.pop(ctx, true);
            } catch (err) {
              if (!ctx.mounted) return;
              setSheet(() => deleting = false);
              _snack(ctx, err.toString().replaceFirst('Exception: ', ''));
            }
          }

          return _SheetFrame(
            maxHeightFactor: 0.9,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: expenseColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child:
                        Icon(expenseIcon(e.description), color: expenseColor),
                  ),
                  const SizedBox(width: AppSizes.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.description,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _ink),
                        ),
                        if (e.createdAt != null)
                          Text(
                            Formatters.dateTime(e.createdAt!),
                            style: const TextStyle(fontSize: 12, color: _muted),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    '−${Formatters.currency(e.amount)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: expenseColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.lg),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSizes.xl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                _proofImage(e.proof),
              if (canDelete) ...[
                const SizedBox(height: AppSizes.lg),
                OutlinedButton.icon(
                  onPressed: deleting ? null : delete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(deleting ? 'Menghapus...' : 'Hapus pengeluaran'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: BorderSide(color: Colors.red.shade200),
                    minimumSize: const Size.fromHeight(46),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
  return deleted == true;
}

// ============ HELPER ============
void _snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Widget _proofImage(String? data) {
  Uint8List? bytes;
  if (data != null && data.isNotEmpty) {
    try {
      bytes = base64Decode(
          data.startsWith('data:image') ? data.split(',').last : data);
    } catch (_) {}
  }
  if (bytes == null) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSizes.md),
      child: Text('Foto bukti tidak tersedia',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: _muted)),
    );
  }
  return ClipRRect(
    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
    child: Image.memory(bytes, fit: BoxFit.cover, width: double.infinity),
  );
}

class _PhotoBox extends StatelessWidget {
  final Uint8List? photo;
  final VoidCallback? onTap;
  const _PhotoBox({required this.photo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSizes.radiusMd);
    return Material(
      color: const Color(0xFFF9FAFB),
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: photo == null
            ? Container(
                height: 120,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border:
                      Border.all(color: const Color(0xFFE5E7EB), width: 1.5),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo_rounded,
                        size: 30, color: AppColors.accent),
                    SizedBox(height: 6),
                    Text(
                      'Foto bukti (wajib)',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _ink),
                    ),
                    Text(
                      'Ketuk untuk kamera / galeri',
                      style: TextStyle(fontSize: 11, color: _muted),
                    ),
                  ],
                ),
              )
            : Stack(
                children: [
                  Image.memory(photo!,
                      height: 160, width: double.infinity, fit: BoxFit.cover),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Ganti foto',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _SheetFrame extends StatelessWidget {
  final List<Widget> children;
  final double bottomInset;
  final double maxHeightFactor;

  const _SheetFrame({
    required this.children,
    this.bottomInset = 0,
    this.maxHeightFactor = 0.9,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight:
            MediaQuery.of(context).size.height * maxHeightFactor + bottomInset,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(
            AppSizes.xl, AppSizes.md, AppSizes.xl, AppSizes.xl + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
