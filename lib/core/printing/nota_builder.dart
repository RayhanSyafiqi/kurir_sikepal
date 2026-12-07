import '../../models/order_model.dart';
import '../utils/formatters.dart';
import '../utils/product_style.dart';
import 'escpos.dart';

/// Jenis nota thermal.
enum NotaType {
  /// Dibawa saat mengirim: harga satuan & total kirim, tanpa total harga.
  delivery(title: 'NOTA PENGIRIMAN', copies: 2),

  /// Dipakai saat menagih: lengkap dengan subtotal & total tagihan.
  billing(title: 'NOTA PENAGIHAN', copies: 1);

  const NotaType({required this.title, required this.copies});

  final String title;

  /// Jumlah rangkap yang dicetak per nota.
  final int copies;
}

/// Susunan nota thermal — mengikuti tampilan invoice aplikasi
/// (SIKEPAL APP, info tanggal/kurir/toko, rincian produk).
class NotaBuilder {
  NotaBuilder._();

  /// Satu lembar nota untuk satu order sebagai perintah ESC/POS.
  static List<int> build(
    Order order, {
    required int width,
    NotaType type = NotaType.delivery,
    String? courierName,
    DateTime? printedAt,
  }) {
    final p = EscPos(width: width);
    final items = order.items.where((i) => i.quantity > 0).toList()
      ..sort((a, b) =>
          ProductStyle.compare(a.productName ?? '', b.productName ?? ''));

    p.text('SIKEPAL APP', center: true, bold: true, big: true);
    p.text(type.title, center: true);
    p.divider('=');
    p.field('Tgl', Formatters.date(order.date));
    p.field('Kurir', courierName ?? order.courierName ?? '-');
    p.field('Toko', (order.store?.name ?? order.name).toUpperCase());
    if ((order.store?.address ?? '').trim().isNotEmpty) {
      p.field('Alamat', order.store!.address!.trim());
    }
    p.field(
        'No',
        order.id.length > 8
            ? order.id.substring(order.id.length - 8).toUpperCase()
            : order.id.toUpperCase());
    p.divider();

    switch (type) {
      case NotaType.delivery:
        _deliveryBody(p, order, items);
      case NotaType.billing:
        _billingBody(p, order, items);
    }

    p.divider();
    p.text('Terima Kasih', center: true, bold: true);
    p.text(
      'Dicetak ${Formatters.dateTime(printedAt ?? DateTime.now())}',
      center: true,
    );
    p.cut();
    return p.bytes;
  }

  static int _qty(List<OrderItem> items) =>
      items.fold(0, (s, i) => s + i.quantity);

  static void _deliveryBody(EscPos p, Order order, List<OrderItem> items) {
    for (final item in items) {
      p.text((item.productName ?? '-').toUpperCase(), bold: true);
      p.row('  @ ${Formatters.currency(order.price)}', '${item.quantity} pcs');
    }
    p.divider();
    p.row('TOTAL KIRIM', '${_qty(items)} pcs', bold: true);
  }

  static void _billingBody(EscPos p, Order order, List<OrderItem> items) {
    for (final item in items) {
      p.text((item.productName ?? '-').toUpperCase(), bold: true);
      p.row(
        '  ${item.quantity} x ${Formatters.currency(order.price)}',
        Formatters.currency(item.quantity * order.price),
      );
    }
    p.divider();

    // Sisa & retur dicatat per nota (bukan per produk) dan memotong tagihan.
    // TOTAL selalu sama dengan tagihan di server.
    final gross = _qty(items) * order.price;
    var rest = gross - order.totalAmount;
    p.row('Total qty', '${_qty(items)} pcs');
    for (final (label, qty) in [
      ('Sisa', order.sisaQuantity),
      ('Retur', order.returQuantity),
    ]) {
      final cut = qty * order.price;
      // Lewati bila potongannya sudah tercermin di jumlah produk
      if (qty <= 0 || cut > rest + 0.5) continue;
      p.row('$label $qty pcs', '-${Formatters.currency(cut)}');
      rest -= cut;
    }
    if (rest.abs() >= 1) {
      p.row('Penyesuaian',
          '${rest > 0 ? '-' : '+'}${Formatters.currency(rest.abs())}');
    }
    p.row('TOTAL', Formatters.currency(order.totalAmount), bold: true);
  }
}
