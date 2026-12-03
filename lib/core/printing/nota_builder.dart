import '../../models/order_model.dart';
import '../utils/formatters.dart';
import '../utils/product_style.dart';
import 'escpos.dart';

/// Susunan nota thermal — mengikuti tampilan invoice aplikasi
/// (SIKEPAL APP, info tanggal/kurir/toko, rincian produk, TOTAL).
class NotaBuilder {
  NotaBuilder._();

  /// Nota satu toko (satu order) sebagai perintah ESC/POS.
  static List<int> build(
    Order order, {
    required int width,
    String? courierName,
    DateTime? printedAt,
  }) {
    final p = EscPos(width: width);
    final items = [...order.items]..sort((a, b) =>
        ProductStyle.compare(a.productName ?? '', b.productName ?? ''));
    final total = items.fold<double>(0, (s, i) => s + i.quantity * order.price);
    final qty = items.fold<int>(0, (s, i) => s + i.quantity);

    p.text('SIKEPAL APP', center: true, bold: true, big: true);
    p.text('NOTA PENGIRIMAN', center: true);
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

    for (final item in items) {
      p.text((item.productName ?? '-').toUpperCase(), bold: true);
      p.row(
        '  ${item.quantity} x ${Formatters.currency(order.price)}',
        Formatters.currency(item.quantity * order.price),
      );
    }

    p.divider();
    p.row('Total qty', '$qty pcs');
    p.row('TOTAL', Formatters.currency(total), bold: true);
    p.divider();
    p.feed();
    p.row('Penerima', 'Kurir');
    p.feed(3);
    p.row('(..........)', '(..........)');
    p.feed();
    p.text('Terima Kasih', center: true, bold: true);
    p.text(
      'Dicetak ${Formatters.dateTime(printedAt ?? DateTime.now())}',
      center: true,
    );
    p.cut();
    return p.bytes;
  }
}
