import 'package:flutter/material.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/utils/product_style.dart';
import '../../../models/order_model.dart';
import '../../../models/store_model.dart';

const _ink = Color(0xFF111827);
const _muted = Color(0xFF9CA3AF);
const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);

/// Order dianggap terkirim bila selesai atau sudah ada bukti kirim.
bool isOrderDelivered(Order o) => o.status == 'COMPLETED' || o.hasDeliveryProof;

Map<String, int> _productsOf(Iterable<Order> orders) {
  final map = <String, int>{};
  for (final o in orders) {
    for (final i in o.items) {
      if (i.quantity <= 0) continue;
      final name = i.productName ?? '-';
      map[name] = (map[name] ?? 0) + i.quantity;
    }
  }
  return map;
}

/// Preview produk yang belum terkirim (total & per toko).
Future<void> showPendingProductsSheet(
  BuildContext context, {
  required List<Order> orders,
}) {
  final pending = orders
      .where((o) => !isOrderDelivered(o) && o.status != 'CANCELLED')
      .toList()
    ..sort((a, b) => (a.store?.name ?? '').compareTo(b.store?.name ?? ''));
  final totalQty = pending.fold<int>(0, (s, o) => s + o.totalQuantity);

  return _showSheet(
    context,
    title: 'Produk Belum Terkirim',
    subtitle: pending.isEmpty
        ? 'Semua produk sudah terkirim'
        : '$totalQty pcs dari ${pending.length} toko',
    children: pending.isEmpty
        ? [const _Done(message: 'Semua produk sudah terkirim 🎉')]
        : [
            ProductChipGrid(products: _productsOf(pending)),
            const SizedBox(height: AppSizes.xl),
            const _SectionLabel('PER TOKO'),
            const SizedBox(height: AppSizes.sm),
            for (final o in pending)
              Container(
                margin: const EdgeInsets.only(bottom: AppSizes.sm),
                padding: const EdgeInsets.all(AppSizes.md),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (o.store?.name ?? '-').toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _ink,
                            ),
                          ),
                        ),
                        Text(
                          '${o.totalQuantity} pcs',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _red,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSizes.sm),
                    ProductChipGrid(products: _productsOf([o])),
                  ],
                ),
              ),
          ],
  );
}

/// Preview status semua toko: hijau = sudah dikirim, merah = belum.
Future<void> showStoreStatusSheet(
  BuildContext context, {
  required List<Store> stores,
  required List<Order> orders,
  required ValueChanged<Store> onStoreTap,
}) {
  Order? orderOf(Store s) {
    for (final o in orders) {
      if (o.store?.id == s.id) return o;
    }
    return null;
  }

  final rows = stores.map((s) {
    final o = orderOf(s);
    return (store: s, order: o, done: o != null && isOrderDelivered(o));
  }).toList()
    ..sort((a, b) {
      if (a.done != b.done) return a.done ? 1 : -1; // belum dikirim di atas
      return (a.store.name ?? '').compareTo(b.store.name ?? '');
    });
  final doneCount = rows.where((r) => r.done).length;

  return _showSheet(
    context,
    title: 'Status Toko',
    subtitle: '$doneCount dari ${rows.length} toko sudah dikirim',
    header: Row(
      children: [
        _CountPill(color: _green, label: 'Sudah dikirim', count: doneCount),
        const SizedBox(width: AppSizes.sm),
        _CountPill(
            color: _red,
            label: 'Belum dikirim',
            count: rows.length - doneCount),
      ],
    ),
    children: [
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSizes.sm),
          child: Material(
            color: (r.done ? _green : _red).withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(AppSizes.radiusMd),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                Navigator.pop(context);
                onStoreTap(r.store);
              },
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 4, color: r.done ? _green : _red),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSizes.md, vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (r.store.name ?? 'Tanpa Nama').toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              r.order == null
                                  ? 'Belum ada order'
                                  : r.done
                                      ? 'Sudah dikirim • ${r.order!.shippedQuantity} pcs'
                                      : 'Belum dikirim • ${r.order!.totalQuantity} pcs',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: r.done ? _green : _red,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Icon(Icons.chevron_right_rounded,
                          size: 18, color: _muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

// ============ KERANGKA SHEET ============
Future<void> _showSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  Widget? header,
  required List<Widget> children,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      builder: (ctx, scroll) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(
              AppSizes.lg, AppSizes.md, AppSizes.lg, AppSizes.xl),
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: AppSizes.lg),
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: AppSizes.lg),
            if (header != null) ...[
              header,
              const SizedBox(height: AppSizes.lg),
            ],
            ...children,
          ],
        ),
      ),
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: _muted,
          letterSpacing: 0.6,
        ),
      );
}

class _CountPill extends StatelessWidget {
  final Color color;
  final String label;
  final int count;

  const _CountPill({
    required this.color,
    required this.label,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        ),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Done extends StatelessWidget {
  final String message;
  const _Done({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.xl),
      child: Center(
        child: Text(
          message,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _green,
          ),
        ),
      ),
    );
  }
}
