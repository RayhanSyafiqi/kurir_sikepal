import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../core/constants/app_colors.dart';
import '../core/constants/app_sizes.dart';
import '../core/printing/escpos.dart';
import '../core/printing/nota_builder.dart';
import '../core/printing/thermal_printer.dart';
import '../core/storage/token_storage.dart';
import '../core/utils/formatters.dart';
import '../models/order_model.dart';

void _snack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? const Color(0xFFDC2626) : null,
  ));
}

/// Order yang layak dicetak notanya (punya produk), urut nama toko.
List<Order> printableOrders(Iterable<Order> orders) {
  final list = orders.where((o) => o.items.any((i) => i.quantity > 0)).toList()
    ..sort((a, b) {
      final byName = (a.store?.name ?? a.name)
          .toLowerCase()
          .compareTo((b.store?.name ?? b.name).toLowerCase());
      return byName != 0 ? byName : a.date.compareTo(b.date);
    });
  return list;
}

/// Nama kurir yang sedang login (penagih bisa berbeda dari pengirim).
Future<String?> _loggedInName() async {
  try {
    final json = await TokenStorage.getUserJson();
    return json == null ? null : (jsonDecode(json) as Map)['name']?.toString();
  } catch (_) {
    return null;
  }
}

/// Cetak nota thermal untuk [orders], satu nota per order sebanyak
/// [NotaType.copies] rangkap (rangkap dari nota yang sama keluar berurutan).
/// Bila printer belum dipilih, kurir diminta memilih dulu.
Future<void> printNotas(
  BuildContext context,
  List<Order> orders, {
  NotaType type = NotaType.delivery,
  String? courierName,
}) async {
  final docsOrders = printableOrders(orders);
  if (docsOrders.isEmpty) {
    _snack(context, 'Tidak ada order untuk dicetak');
    return;
  }

  var config = await ThermalPrinter.saved();
  if (!context.mounted) return;
  config ??= await showPrinterPickerSheet(context);
  if (config == null || !context.mounted) return;

  if (type == NotaType.billing) courierName ??= await _loggedInName();
  if (!context.mounted) return;

  final now = DateTime.now();
  final docs = [
    for (final o in docsOrders)
      for (var copy = 0; copy < type.copies; copy++)
        NotaBuilder.build(o,
            type: type,
            width: config.width,
            courierName: courierName,
            printedAt: now),
  ];

  final progress = ValueNotifier<int>(0);
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: ValueListenableBuilder<int>(
          valueListenable: progress,
          builder: (_, done, __) => Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(width: AppSizes.lg),
              Expanded(
                child: Text(
                  'Mencetak lembar $done/${docs.length}…',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  String? error;
  try {
    await ThermalPrinter.printAll(config, docs,
        onProgress: (d) => progress.value = d);
  } catch (e) {
    error = e.toString();
  } finally {
    navigator.pop();
    progress.dispose();
  }

  if (!context.mounted) return;
  if (error == null) {
    _snack(
        context,
        '${docsOrders.length} nota berhasil dicetak'
        '${type.copies > 1 ? ' (${type.copies} rangkap)' : ''}');
  } else {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error),
      backgroundColor: const Color(0xFFDC2626),
      action: SnackBarAction(
        label: 'Ganti printer',
        textColor: Colors.white,
        onPressed: () => showPrinterPickerSheet(context),
      ),
    ));
  }
}

/// Tombol bulat 🖨 untuk cetak nota semua toko.
class PrintAllButton extends StatelessWidget {
  final VoidCallback onTap;
  const PrintAllButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: const Color(0x331F2937),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 38,
          height: 38,
          child: Tooltip(
            message: 'Cetak nota semua toko',
            child:
                Icon(Icons.print_rounded, size: 20, color: Color(0xFF374151)),
          ),
        ),
      ),
    );
  }
}

/// Ringkasan sebelum mencetak nota semua toko.
Future<void> showPrintAllSheet(
  BuildContext context, {
  required List<Order> orders,
  NotaType type = NotaType.delivery,
  String? courierName,
}) async {
  final list = printableOrders(orders);
  final go = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PrintAllSheet(orders: list, type: type),
  );
  if (go == true && context.mounted) {
    await printNotas(context, list, type: type, courierName: courierName);
  }
}

class _PrintAllSheet extends StatefulWidget {
  final List<Order> orders;
  final NotaType type;
  const _PrintAllSheet({required this.orders, required this.type});

  @override
  State<_PrintAllSheet> createState() => _PrintAllSheetState();
}

class _PrintAllSheetState extends State<_PrintAllSheet> {
  PrinterConfig? _printer;

  @override
  void initState() {
    super.initState();
    ThermalPrinter.saved().then((c) {
      if (mounted) setState(() => _printer = c);
    });
  }

  Future<void> _changePrinter() async {
    final c = await showPrinterPickerSheet(context);
    if (c != null && mounted) setState(() => _printer = c);
  }

  @override
  Widget build(BuildContext context) {
    final orders = widget.orders;
    final pcs = orders.fold<int>(
        0, (s, o) => s + o.items.fold<int>(0, (a, i) => a + i.quantity));
    final billing = widget.type == NotaType.billing;
    final copies = widget.type.copies;

    return _SheetFrame(
      title: 'Cetak Nota',
      subtitle: billing
          ? 'Nota penagihan, $copies lembar per nota'
          : 'Nota pengiriman, $copies rangkap per toko',
      children: [
        Row(
          children: [
            _Stat(label: billing ? 'NOTA' : 'TOKO', value: '${orders.length}'),
            const SizedBox(width: AppSizes.sm),
            if (billing)
              _Stat(
                label: 'TOTAL TAGIHAN',
                value: Formatters.currency(
                    orders.fold<double>(0, (s, o) => s + o.totalAmount)),
              )
            else
              _Stat(label: 'TOTAL PRODUK', value: '$pcs pcs'),
          ],
        ),
        const SizedBox(height: AppSizes.md),
        ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.35),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: orders.length,
            separatorBuilder: (_, __) =>
                const Divider(height: 1, color: AppColors.border),
            itemBuilder: (_, i) {
              final o = orders[i];
              final q = o.items.fold<int>(0, (a, it) => a + it.quantity);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Text('${i + 1}.',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textHint)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (o.store?.name ?? o.name).toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          // Total tagihan masih bisa berkurang
                          if (billing && !o.isPaid && !o.isSisaReported)
                            const Text(
                              'Sisa belum dilaporkan',
                              style: TextStyle(
                                  fontSize: 10, color: Color(0xFFF57C00)),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                        billing ? Formatters.currency(o.totalAmount) : '$q pcs',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSizes.md),
        _PrinterRow(printer: _printer, onChange: _changePrinter),
        const SizedBox(height: AppSizes.lg),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            onPressed:
                orders.isEmpty ? null : () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSizes.radiusMd),
              ),
            ),
            icon: const Icon(Icons.print_rounded),
            label: Text(
              'Cetak ${orders.length} Nota'
              '${copies > 1 ? ' ($copies Rangkap)' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    );
  }
}

class _PrinterRow extends StatelessWidget {
  final PrinterConfig? printer;
  final VoidCallback onChange;
  const _PrinterRow({required this.printer, required this.onChange});

  @override
  Widget build(BuildContext context) {
    final p = printer;
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSizes.md, 8, 4, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7FB),
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
      ),
      child: Row(
        children: [
          Icon(Icons.print_outlined,
              size: 20,
              color: p == null ? AppColors.textHint : AppColors.accent),
          const SizedBox(width: AppSizes.sm),
          Expanded(
            child: Text(
              p == null
                  ? 'Printer belum dipilih'
                  : '${p.name} • ${p.paperLabel}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p == null ? AppColors.textHint : AppColors.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: onChange,
            child: Text(p == null ? 'Pilih' : 'Ganti'),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(AppSizes.md),
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textHint,
                    letterSpacing: 0.5)),
            const SizedBox(height: 2),
            Text(value,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.accentDark)),
          ],
        ),
      ),
    );
  }
}

/// Pilih printer thermal (dari perangkat yang sudah di-pair) & ukuran kertas.
Future<PrinterConfig?> showPrinterPickerSheet(BuildContext context) {
  return showModalBottomSheet<PrinterConfig>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _PrinterPickerSheet(),
  );
}

class _PrinterPickerSheet extends StatefulWidget {
  const _PrinterPickerSheet();

  @override
  State<_PrinterPickerSheet> createState() => _PrinterPickerSheetState();
}

class _PrinterPickerSheetState extends State<_PrinterPickerSheet> {
  bool _loading = true;
  String? _error;
  List<BluetoothInfo> _devices = [];
  String? _mac;
  int _width = 32;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final saved = await ThermalPrinter.saved();
    if (saved != null) {
      _mac = saved.mac;
      _width = saved.width;
    }
    await _scan();
  }

  Future<void> _scan() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ThermalPrinter.paired();
      if (!mounted) return;
      setState(() {
        _devices = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  PrinterConfig? get _config {
    if (_mac == null) return null;
    final d = _devices.where((d) => d.macAdress == _mac).firstOrNull;
    return PrinterConfig(mac: _mac!, name: d?.name ?? _mac!, width: _width);
  }

  Future<void> _test() async {
    final c = _config;
    if (c == null) return;
    setState(() => _testing = true);
    try {
      await ThermalPrinter.save(c);
      final p = EscPos(width: c.width)
        ..text('SIKEPAL APP', center: true, bold: true, big: true)
        ..text('Tes printer berhasil', center: true)
        ..divider()
        ..row('Kertas', c.paperLabel)
        ..row('Printer', c.name)
        ..cut();
      await ThermalPrinter.printAll(c, [p.bytes]);
    } catch (e) {
      if (mounted) _snack(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    final c = _config;
    if (c == null) return;
    await ThermalPrinter.save(c);
    if (mounted) Navigator.pop(context, c);
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Pilih Printer',
      subtitle: 'Pair printer thermal di pengaturan Bluetooth HP terlebih dulu',
      trailing: IconButton(
        onPressed: _loading ? null : _scan,
        icon: const Icon(Icons.refresh_rounded),
        tooltip: 'Muat ulang',
      ),
      children: [
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSizes.xl),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          _Message(icon: Icons.bluetooth_disabled_rounded, text: _error!)
        else if (_devices.isEmpty)
          const _Message(
            icon: Icons.bluetooth_searching_rounded,
            text: 'Belum ada perangkat Bluetooth yang di-pair.\n'
                'Buka Pengaturan > Bluetooth, pair printer, lalu muat ulang.',
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.4),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final d in _devices)
                  _DeviceTile(
                    device: d,
                    selected: d.macAdress == _mac,
                    onTap: () => setState(() => _mac = d.macAdress),
                  ),
              ],
            ),
          ),
        const SizedBox(height: AppSizes.md),
        const Text(
          'UKURAN KERTAS',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppColors.textHint,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 32, label: Text('58 mm')),
              ButtonSegment(value: 48, label: Text('80 mm')),
            ],
            selected: {_width},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _width = s.first),
          ),
        ),
        const SizedBox(height: AppSizes.lg),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _mac == null || _testing ? null : _test,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  ),
                ),
                icon: _testing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.receipt_long_rounded, size: 18),
                label: const Text('Tes Cetak'),
              ),
            ),
            const SizedBox(width: AppSizes.sm),
            Expanded(
              child: FilledButton(
                onPressed: _mac == null ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  ),
                ),
                child: const Text('Simpan',
                    style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DeviceTile extends StatelessWidget {
  final BluetoothInfo device;
  final bool selected;
  final VoidCallback onTap;
  const _DeviceTile(
      {required this.device, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected
            ? AppColors.accent.withValues(alpha: 0.08)
            : const Color(0xFFF6F7FB),
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
          child: Container(
            padding: const EdgeInsets.all(AppSizes.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSizes.radiusMd),
              border: Border.all(
                color: selected ? AppColors.accent : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.print_rounded,
                    color: selected ? AppColors.accent : AppColors.textHint),
                const SizedBox(width: AppSizes.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.name.isEmpty ? 'Tanpa nama' : device.name,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      Text(device.macAdress,
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_circle_rounded,
                      color: AppColors.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Message({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.lg),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppColors.textHint),
          const SizedBox(height: AppSizes.sm),
          Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary, height: 1.4)),
        ],
      ),
    );
  }
}

class _SheetFrame extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;
  final List<Widget> children;

  const _SheetFrame({
    required this.title,
    required this.subtitle,
    required this.children,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(
          AppSizes.xl, AppSizes.md, AppSizes.xl, AppSizes.xl),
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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: AppSizes.lg),
          ...children,
        ],
      ),
    );
  }
}
