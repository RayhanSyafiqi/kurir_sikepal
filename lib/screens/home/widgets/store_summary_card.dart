import 'package:flutter/material.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/product_style.dart';
import '../../../models/order_model.dart';
import '../../../models/store_model.dart';

/// Status tagihan toko di halaman Transaksi.
enum StoreBillingStatus {
  /// Sudah terkirim, belum ditagih.
  toCollect,

  /// Semua nota sudah ditagih (lunas).
  collected,

  /// Belum ada nota yang bisa ditagih.
  none,
}

class StoreSummaryCard extends StatelessWidget {
  final Store store;
  final Order? todayOrder;
  final int totalNota; // Jumlah nota tagihan
  final double totalPiutang; // Total uang tagihan
  final bool isWarning;
  final VoidCallback? onTap;

  /// Diisi di halaman Transaksi → kartu tampil dalam mode tagihan
  /// (status tagihan, tanpa daftar produk).
  final StoreBillingStatus? billingStatus;
  final int paidNota; // Nota yang sudah lunas
  final double paidAmount; // Uang yang sudah ditagih

  const StoreSummaryCard({
    super.key,
    required this.store,
    this.todayOrder,
    this.totalNota = 0,
    this.totalPiutang = 0,
    this.isWarning = false,
    this.onTap,
    this.billingStatus,
    this.paidNota = 0,
    this.paidAmount = 0,
  });

  bool get _isBilling => billingStatus != null;

  static const _ink = Color(0xFF111827);
  static const _body = Color(0xFF374151);
  static const _muted = Color(0xFF9CA3AF);
  static const _accent = Color(0xFFF57C00);

  bool get _hasOrder => todayOrder != null;

  /// Sudah terkirim = selesai atau sudah ada bukti kirim.
  bool get _isDelivered =>
      todayOrder != null &&
      (todayOrder!.status == 'COMPLETED' || todayOrder!.hasDeliveryProof);

  Color get _tone => isWarning ? const Color(0xFFDC2626) : _accent;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 3,
      shadowColor: const Color(0x331F2937),
      color: isWarning ? const Color(0xFFFEF2F2) : Colors.white,
      borderRadius: BorderRadius.circular(AppSizes.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSizes.radiusLg),
            border: Border.all(
              color: isWarning ? Colors.red.shade300 : Colors.transparent,
              width: isWarning ? 1.5 : 1,
            ),
          ),
          padding: const EdgeInsets.all(AppSizes.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ============ NAMA + GRADE | STATUS ============
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (store.name ?? 'Tanpa Nama').toUpperCase(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: isWarning ? Colors.red.shade900 : _ink,
                            height: 1.25,
                          ),
                        ),
                        if (store.grade != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Grade ${store.grade}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1976D2),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _statusPill(),
                ],
              ),

              // ============ NOTA TAGIHAN (halaman transaksi) ============
              if (totalNota > 0) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color:
                        isWarning ? Colors.red.shade50 : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: isWarning
                              ? 'Lewat tenggat • $totalNota nota  '
                              : 'Belum ditagih: $totalNota nota  ',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: isWarning
                                ? Colors.red.shade700
                                : Colors.orange.shade900,
                          ),
                        ),
                        TextSpan(
                          text: Formatters.currency(totalPiutang),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: isWarning
                                ? Colors.red.shade500
                                : Colors.orange.shade700,
                          ),
                        ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],

              // ============ SUDAH DITAGIH (halaman transaksi) ============
              if (_isBilling && paidNota > 0) ...[
                SizedBox(height: totalNota > 0 ? 6 : 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Sudah ditagih: $paidNota nota  ',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF15803D),
                          ),
                        ),
                        TextSpan(
                          text: Formatters.currency(paidAmount),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF16A34A),
                          ),
                        ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],

              // ============ KATEGORI ============
              if (store.category != null) ...[
                const SizedBox(height: 10),
                _tag(Formatters.category(store.category)),
              ],

              // ============ INFO ============
              const SizedBox(height: 12),
              if (store.picName != null && store.picName!.isNotEmpty)
                _infoRow(Icons.person_outline_rounded, store.picName!,
                    store.picPhone),
              if (store.address != null && store.address!.isNotEmpty)
                _infoRow(
                    Icons.location_on_outlined, store.address!, store.city),
              _infoRow(
                Icons.sell_outlined,
                '${Formatters.price(store.price)}/pcs',
                Formatters.paymentMethod(store.paymentMethod),
              ),

              // ============ PRODUK (mode pengiriman) ============
              if (!_isBilling) ...[
                const SizedBox(height: 6),
                const Divider(color: Color(0xFFF1F2F4), height: 1),
                const SizedBox(height: 12),
                if (_hasOrder) _produkSection() else _emptyProduk(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ============ PRODUK ============
  Widget _produkSection() {
    final order = todayOrder!;
    final products = <String, int>{};
    for (final i in order.items.where((i) => i.quantity > 0)) {
      final name = i.productName ?? '-';
      products[name] = (products[name] ?? 0) + i.quantity;
    }
    final qty = _isDelivered ? order.shippedQuantity : order.totalQuantity;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _isDelivered ? 'PRODUK TERKIRIM' : 'PRODUK YANG HARUS DIKIRIM',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: _isDelivered ? const Color(0xFF2E7D32) : _tone,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            Text(
              '$qty pcs',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (products.isEmpty)
          const Text(
            'Belum ada produk',
            style: TextStyle(fontSize: 11, color: _muted),
          )
        else
          ProductChipGrid(products: products),
        const SizedBox(height: 12),
        Row(
          children: [
            const Text(
              'Total',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6B7280),
              ),
            ),
            const Spacer(),
            Text(
              Formatters.currency(order.totalAmount),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: isWarning ? Colors.red : const Color(0xFF2E7D32),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _emptyProduk() {
    return Text(
      'Tidak ada orderan di tanggal ini',
      style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
    );
  }

  // ============ STATUS ============
  Widget _statusPill() {
    switch (billingStatus) {
      case StoreBillingStatus.toCollect:
        return _pill('PERLU DITAGIH', isWarning ? Colors.red : _accent);
      case StoreBillingStatus.collected:
        return _pill('SUDAH DITAGIH', const Color(0xFF2E7D32));
      case StoreBillingStatus.none:
        return _pill('BELUM ADA TAGIHAN', _muted);
      case null:
        break;
    }
    if (isWarning) return _pill('TENGGAT LEWAT', Colors.red);
    if (!_hasOrder) return _pill('TIDAK ADA ORDER', _muted);

    switch (todayOrder!.status) {
      case 'COMPLETED':
        return _pill('SUDAH KIRIM', const Color(0xFF2E7D32));
      case 'CANCELLED':
        return _pill('DIBATALKAN', const Color(0xFF616161));
      case 'DRAFT':
        return _pill('DRAFT', const Color(0xFF1976D2));
      default:
        return _pill('PERLU DIKIRIM', _accent);
    }
  }

  Widget _pill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: color,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  // ============ HELPER ============
  Widget _tag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: _accent,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String primary, String? secondary) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 14, color: _muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  primary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: _body,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (secondary != null && secondary.isNotEmpty)
                  Text(
                    secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
