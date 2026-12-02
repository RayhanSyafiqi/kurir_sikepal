import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/image_picker_helper.dart';
import '../../../core/utils/image_stamp.dart';
import '../../../models/order_model.dart';
import '../../../services/order_service.dart';

const _ink = Color(0xFF111827);
const _muted = Color(0xFF6B7280);
const _sisaColor = Color(0xFFF57C00);

/// Sheet lapor SISA (produk tidak terjual) pada nota.
/// Sisa > 0 → wajib foto bukti (kamera / galeri). Setelah disimpan nota
/// terkunci. Mengembalikan `true` bila laporan tersimpan.
Future<bool> showSisaReportSheet(BuildContext context, Order order) async {
  final maxSisa =
      (order.shippedQuantity - order.returQuantity).clamp(0, 1 << 30);
  final ctrl = TextEditingController(text: '0');
  var saving = false;

  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final sisa = int.tryParse(ctrl.text) ?? 0;
        final valid = sisa >= 0 && sisa <= maxSisa;
        final sold = (maxSisa - sisa).clamp(0, maxSisa);

        Future<void> save() async {
          if (!valid) return;
          FocusScope.of(ctx).unfocus();
          String? proof;
          if (sisa > 0) {
            final picked = await ImagePickerHelper.pickImage(
              ctx,
              title: 'Foto Bukti Sisa',
            );
            if (picked == null) return; // batal → tetap di sheet
            final stamped = await ImageStamp.addTimestamp(
              await picked.readAsBytes(),
              label: 'BUKTI SISA ($sisa PCS)',
            );
            if (!ctx.mounted) return;
            if (stamped.length > 2 * 1024 * 1024) {
              _snack(ctx, 'Gambar terlalu besar, coba lagi');
              return;
            }
            proof = base64Encode(stamped);
          }

          setSheet(() => saving = true);
          try {
            await OrderService.reportSisa(
              order.id,
              sisaQuantity: sisa,
              sisaProof: proof,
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
              'Laporan Sisa',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w900, color: _ink),
            ),
            const SizedBox(height: 4),
            Text(
              'Nota ${Formatters.date(order.date)} • Terkirim ${order.shippedQuantity} pcs',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: AppSizes.lg),
            TextField(
              controller: ctrl,
              autofocus: true,
              enabled: !saving,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setSheet(() {}),
              decoration: InputDecoration(
                labelText: 'Sisa (tidak terjual)',
                suffixText: 'pcs',
                helperText: 'Maks $maxSisa pcs',
                errorText: valid ? null : 'Melebihi jumlah terkirim',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSizes.md),
            _InfoBox(rows: [
              ('Terjual', '$sold pcs'),
              ('Tagihan', Formatters.currency(sold * order.price)),
            ]),
            const SizedBox(height: AppSizes.md),
            Text(
              sisa > 0
                  ? 'Setelah menekan Simpan, ambil foto atau pilih dari galeri '
                      'sebagai bukti sisa. Nota tidak bisa diubah lagi setelah disimpan.'
                  : 'Tidak ada sisa, tidak perlu foto bukti. '
                      'Nota tidak bisa diubah lagi setelah disimpan.',
              style: const TextStyle(fontSize: 11, color: _muted, height: 1.4),
            ),
            const SizedBox(height: AppSizes.lg),
            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: saving || !valid ? null : save,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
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
                    : const Text(
                        'Simpan',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
              ),
            ),
          ],
        );
      },
    ),
  );
  ctrl.dispose();
  return saved == true;
}

/// Preview laporan sisa yang sudah disimpan (tidak bisa diedit).
Future<void> showSisaPreviewSheet(BuildContext context, Order order) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => FutureBuilder<Order>(
      // Foto bukti hanya ada di detail order
      future: OrderService.getDetail(order.id),
      builder: (ctx, snap) {
        final o = snap.data ?? order;
        final loading = snap.connectionState != ConnectionState.done;
        final sold = (o.shippedQuantity - o.returQuantity - o.sisaQuantity)
            .clamp(0, 1 << 30);

        return _SheetFrame(
          maxHeightFactor: 0.9,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Laporan Sisa',
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w900, color: _ink),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'TERKUNCI',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: _muted,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Nota ${Formatters.date(o.date)}'
              '${o.sisaReportedAt != null ? ' • Dilaporkan ${Formatters.dateTime(o.sisaReportedAt!.toLocal())}' : ''}',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: AppSizes.lg),
            Row(
              children: [
                _bigStat('TERKIRIM', '${o.shippedQuantity}', _ink),
                _bigStat('SISA', '${o.sisaQuantity}', _sisaColor),
                _bigStat('TERJUAL', '$sold', const Color(0xFF16A34A)),
              ],
            ),
            const SizedBox(height: AppSizes.md),
            _InfoBox(rows: [('Tagihan', Formatters.currency(o.totalAmount))]),
            const SizedBox(height: AppSizes.lg),
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSizes.xl),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (o.sisaQuantity == 0)
              const _Note('Tidak ada sisa, tanpa foto bukti.')
            else if (o.hasSisaProof)
              _proofImage(o.sisaProof!)
            else
              const _Note('Foto bukti sisa tidak tersedia.'),
          ],
        );
      },
    ),
  );
}

// ============ HELPER ============
void _snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Widget _bigStat(String label, String value, Color color) {
  return Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: TextStyle(
              fontSize: 24, fontWeight: FontWeight.w900, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          '$label (pcs)',
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: AppColors.textHint,
            letterSpacing: 0.4,
          ),
        ),
      ],
    ),
  );
}

Widget _proofImage(String data) {
  Uint8List? bytes;
  try {
    bytes = base64Decode(
        data.startsWith('data:image') ? data.split(',').last : data);
  } catch (_) {}
  if (bytes == null) return const _Note('Foto bukti sisa tidak bisa dimuat.');
  return ClipRRect(
    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
    child: Image.memory(bytes, fit: BoxFit.cover, width: double.infinity),
  );
}

class _SheetFrame extends StatelessWidget {
  final List<Widget> children;
  final double bottomInset;
  final double maxHeightFactor;

  const _SheetFrame({
    required this.children,
    this.bottomInset = 0,
    this.maxHeightFactor = 0.85,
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

class _InfoBox extends StatelessWidget {
  final List<(String, String)> rows;
  const _InfoBox({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.md, vertical: AppSizes.sm + 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
      ),
      child: Column(
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(label,
                        style: const TextStyle(fontSize: 12, color: _muted)),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800, color: _ink),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSizes.md),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: _muted),
        ),
      );
}
