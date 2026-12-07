import 'package:flutter/material.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/extra_order_model.dart';
import '../../models/order_model.dart';
import '../../models/product_model.dart';
import '../../models/store_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/extra_order_service.dart';
import '../../services/order_service.dart';
import '../../services/product_service.dart';
import '../../services/store_service.dart';
import '../store_detail/store_detail_screen.dart';
import '../home/widgets/pengiriman_summary_card.dart';
import '../home/widgets/store_summary_card.dart';
import 'widgets/pengiriman_preview_sheets.dart';
import '../../widgets/yellow_header.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/date_nav_bar.dart';
import '../../widgets/store_search.dart';
import '../../widgets/nota_print.dart';
import '../../widgets/extra_order_summary_card.dart';
import '../extra_order/extra_order_detail_screen.dart';
import '../order/create_order_sheet.dart';
import '../order/extra_order_sheet.dart';

class PengirimanScreen extends StatefulWidget {
  const PengirimanScreen({super.key});

  @override
  State<PengirimanScreen> createState() => _PengirimanScreenState();
}

class _PengirimanScreenState extends State<PengirimanScreen> {
  bool _loading = true;
  User? _user;
  List<Order> _todayOrders = [];
  List<Product> _products = [];
  List<Store> _stores = [];

  /// Extra order (di luar rute) pada tanggal terpilih.
  List<ExtraOrder> _extraOrders = [];

  // ✅ BARU: tanggal yang sedang dilihat (default: hari ini)
  DateTime _selectedDate = DateTime.now();

  // Pencarian nama toko
  bool _searching = false;
  String _query = '';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _query = '';
        _searchCtrl.clear();
      }
    });
  }

  // ============ HELPERS TANGGAL ============
  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _formatDate(DateTime d) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu'
    ];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]} ${d.year}';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // ✅ pakai _selectedDate, bukan DateTime.now()
      final d = _selectedDate;
      final start = DateTime.utc(d.year, d.month, d.day);
      final end = DateTime.utc(d.year, d.month, d.day, 23, 59, 59);

      final results = await Future.wait([
        AuthService.me(),
        OrderService.getAll(startDate: start, endDate: end, limit: 200),
        ProductService.getAll(limit: 200),
        StoreService.getAll(limit: 500, date: d),
        // Gagal memuat extra order tidak boleh menggagalkan daftar toko
        ExtraOrderService.getAll(startDate: d, endDate: d)
            .catchError((_) => <ExtraOrder>[]),
      ]);

      if (mounted) {
        setState(() {
          _user = results[0] as User;
          _products = results[2] as List<Product>;
          _stores = results[3] as List<Store>;
          _extraOrders = results[4] as List<ExtraOrder>;
          // Hanya order toko yang dipilih admin di Penugasan Harian, agar
          // ringkasan produk & cetak nota sama dengan daftar toko
          final storeIds = _stores.map((s) => s.id).toSet();
          _todayOrders = (results[1] as List<Order>)
              .where((o) => storeIds.contains(o.store?.id))
              .toList();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Order? _findTodayOrderForStore(String storeId) {
    for (final order in _todayOrders) {
      if (order.store?.id == storeId) return order;
    }
    return null;
  }

  // ============ GETTER DATA PENGIRIMAN ============
  bool _isDone(Order o) => o.isDelivered;

  /// Qty awal pengiriman semua toko (sebelum real kirim diedit).
  int get _targetQty => _todayOrders.fold(0, (s, o) => s + o.totalQuantity);

  /// Real kirim semua order.
  int get _realShippedQty =>
      _todayOrders.fold(0, (s, o) => s + o.shippedQuantity);

  /// Qty yang sudah benar-benar terkirim (order selesai).
  int get _deliveredQty =>
      _todayOrders.where(_isDone).fold(0, (s, o) => s + o.shippedQuantity);

  /// Total sisa (tidak terjual) semua toko.
  int get _returQty => _todayOrders.fold(0, (s, o) => s + o.sisaQuantity);

  Map<String, int> get _productSummary {
    final map = <String, int>{};
    for (final p in _products) {
      map[p.name] = 0;
    }
    for (final o in _todayOrders) {
      for (final item in o.items) {
        final name = item.productName ?? 'Unknown';
        map[name] = (map[name] ?? 0) + item.quantity;
      }
    }
    return map;
  }

  int get _deliveredStores {
    final doneStoreIds = _todayOrders
        .where(_isDone)
        .map((o) => o.store?.id)
        .whereType<String>()
        .toSet();
    return _stores.where((s) => doneStoreIds.contains(s.id)).length;
  }

  double get _dailyPerformance =>
      _stores.isEmpty ? 0.0 : (_deliveredStores / _stores.length) * 100;

  bool _isStoreDone(Store s) {
    final order = _findTodayOrderForStore(s.id);
    return order != null && _isDone(order);
  }

  /// Toko sesuai pencarian, urut nama.
  List<Store> get _visibleStores {
    final q = _query.trim().toLowerCase();
    return _stores
        .where((s) => (s.name ?? '').toLowerCase().contains(q))
        .toList()
      ..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
  }

  List<ExtraOrder> get _visibleExtraOrders {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _extraOrders;
    return _extraOrders
        .where((o) => (o.customerName ?? '').toLowerCase().contains(q))
        .toList();
  }

  Future<void> _onFabPressed() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(
            AppSizes.lg, AppSizes.md, AppSizes.lg, AppSizes.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 5,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const Text(
              'Pilih Jenis Order',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Pilih jenis order yang mau dibuat',
              style: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
            ),
            const SizedBox(height: AppSizes.lg),
            Row(
              children: [
                Expanded(
                  child: _typeCard(
                    icon: Icons.shopping_bag_rounded,
                    label: 'Order Biasa',
                    subtitle: 'Pilih toko dari rute',
                    color: const Color(0xFFF57C00),
                    onTap: () => Navigator.pop(ctx, 'REGULAR'),
                  ),
                ),
                const SizedBox(width: AppSizes.md),
                Expanded(
                  child: _typeCard(
                    icon: Icons.flash_on_rounded,
                    label: 'Extra Order',
                    subtitle: 'Order di luar rute',
                    color: const Color(0xFF7B1FA2),
                    onTap: () => Navigator.pop(ctx, 'EXTRA'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.md),
          ],
        ),
      ),
    );

    if (choice == null || !mounted) return;

    if (choice == 'REGULAR') {
      final before = _todayOrders.map((o) => o.id).toSet();
      final result = await CreateOrderSheet.show(context);
      if (result == true && mounted) {
        await _load();
        if (!mounted) return;
        final created =
            _todayOrders.where((o) => !before.contains(o.id)).toList();
        if (created.isNotEmpty) await _offerPrint(created);
      }
    } else {
      final todayStoreNames = _todayOrders
          .map((o) => o.store?.name ?? '')
          .where((n) => n.isNotEmpty)
          .toSet()
          .toList();

      final result = await ExtraOrderSheet.show(
        context,
        todayStoreNames: todayStoreNames,
      );
      if (result == true && mounted) _load();
    }
  }

  /// Setelah order dibuat: tawarkan cetak nota thermal.
  Future<void> _offerPrint(List<Order> created) async {
    final names = created.map((o) => o.store?.name ?? o.name).join(', ');
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        ),
        icon:
            const Icon(Icons.print_rounded, color: Color(0xFFFF7043), size: 32),
        title: const Text('Order dibuat'),
        content: Text('Cetak nota untuk $names sekarang?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Nanti'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF7043),
            ),
            icon: const Icon(Icons.print_rounded, size: 18),
            label: const Text('Cetak Nota'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await printNotas(context, created, courierName: _user?.name);
    }
  }

  Widget _typeCard({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(AppSizes.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSizes.radiusLg),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withValues(alpha: 0.85), color],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 30),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10,
                  color: Color(0xFF9CA3AF),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isToday = _isSameDay(_selectedDate, DateTime.now());
    final visible = _visibleStores;
    final pending = visible.where((s) => !_isStoreDone(s)).toList();
    final done = visible.where(_isStoreDone).toList();
    final extras = _visibleExtraOrders;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(80),
        child: YellowHeader(
          title: 'Pengiriman',
          subtitle: isToday
              ? 'Daftar Toko & Order'
              : 'Data ${_formatDate(_selectedDate)}',
        ),
      ),
      body: _loading
          ? const LoadingState()
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 100),
                children: [
                  // ✅ BARU: filter tanggal di paling atas
                  DateNavBar(
                    selectedDate: _selectedDate,
                    onChanged: (d) {
                      setState(() => _selectedDate = d);
                      _load();
                    },
                  ),
                  const SizedBox(height: AppSizes.md),
                  PengirimanSummaryCard(
                    user: _user,
                    productSummary: _productSummary,
                    targetQty: _targetQty,
                    deliveredQty: _deliveredQty,
                    realShippedQty: _realShippedQty,
                    returQty: _returQty,
                    totalStoresToday: _stores.length,
                    deliveredStores: _deliveredStores,
                    dailyPerformance: _dailyPerformance,
                    onProdukTap: () => showPendingProductsSheet(
                      context,
                      orders: _todayOrders,
                    ),
                    onTokoTap: () => showStoreStatusSheet(
                      context,
                      stores: _stores,
                      orders: _todayOrders,
                      onStoreTap: (store) async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => StoreDetailScreen(
                                store: store, mode: 'DELIVERY'),
                          ),
                        );
                        if (mounted) _load();
                      },
                    ),
                  ),
                  const SizedBox(height: AppSizes.lg),
                  _sectionHeader(
                    title: 'Daftar Toko',
                    subtitle:
                        '$_deliveredStores dari ${_stores.length} toko selesai',
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ProgressPill(
                          current: _deliveredStores,
                          total: _stores.length,
                        ),
                        if (printableOrders(_todayOrders).isNotEmpty) ...[
                          const SizedBox(width: 8),
                          PrintAllButton(
                            onTap: () => showPrintAllSheet(
                              context,
                              orders: _todayOrders,
                              courierName: _user?.name,
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        SearchToggleButton(
                          active: _searching,
                          onTap: _toggleSearch,
                        ),
                      ],
                    ),
                  ),
                  if (_searching)
                    StoreSearchField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      onClear: () => setState(() {
                        _query = '';
                        _searchCtrl.clear();
                      }),
                    ),
                  const SizedBox(height: AppSizes.md),
                  if (_stores.isEmpty && _extraOrders.isEmpty)
                    const _EmptyState(
                      icon: Icons.store_mall_directory_outlined,
                      title: 'Belum ada toko',
                      message:
                          'Tidak ada toko yang dijadwalkan pada tanggal ini.',
                    )
                  else if (visible.isEmpty && extras.isEmpty)
                    _EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'Toko tidak ditemukan',
                      message: 'Tidak ada toko dengan nama "${_query.trim()}".',
                    )
                  else ...[
                    if (pending.isNotEmpty) ...[
                      _GroupLabel(
                        text: 'BELUM DIKIRIM',
                        count: pending.length,
                        icon: Icons.local_shipping_rounded,
                        color: const Color(0xFFF57C00),
                      ),
                      ...pending.map(_storeTile),
                    ],
                    if (extras.isNotEmpty) ...[
                      _GroupLabel(
                        text: 'EXTRA ORDER',
                        count: extras.length,
                        icon: Icons.flash_on_rounded,
                        color: const Color(0xFF7B1FA2),
                      ),
                      ...extras.map(_extraTile),
                    ],
                    if (done.isNotEmpty) ...[
                      _GroupLabel(
                        text: 'SUDAH DIKIRIM',
                        count: done.length,
                        icon: Icons.check_circle_rounded,
                        color: const Color(0xFF16A34A),
                      ),
                      ...done.map(_storeTile),
                    ],
                  ],
                ],
              ),
            ),
      // ✅ FAB hanya muncul saat melihat tanggal hari ini
      floatingActionButton: isToday
          ? FloatingActionButton.extended(
              onPressed: _onFabPressed,
              backgroundColor: const Color(0xFFFF7043),
              foregroundColor: Colors.white,
              elevation: 6,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Buat Order',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          : null,
    );
  }

  Widget _storeTile(Store store) => Padding(
        padding:
            const EdgeInsets.fromLTRB(AppSizes.lg, 0, AppSizes.lg, AppSizes.md),
        child: StoreSummaryCard(
          store: store,
          todayOrder: _findTodayOrderForStore(store.id),
          onTap: () => _openThenReload(
              StoreDetailScreen(store: store, mode: 'DELIVERY')),
        ),
      );

  Widget _extraTile(ExtraOrder order) => Padding(
        padding:
            const EdgeInsets.fromLTRB(AppSizes.lg, 0, AppSizes.lg, AppSizes.md),
        child: ExtraOrderSummaryCard(
          order: order,
          onTap: () =>
              _openThenReload(ExtraOrderDetailScreen(orderId: order.id)),
        ),
      );

  Future<void> _openThenReload(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  Widget _sectionHeader({
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }
}

/// Penanda kelompok di daftar Pengiriman (belum dikirim / extra / sudah).
class _GroupLabel extends StatelessWidget {
  final String text;
  final int count;
  final IconData icon;
  final Color color;

  const _GroupLabel({
    required this.text,
    required this.count,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSizes.lg, AppSizes.sm, AppSizes.lg, AppSizes.md),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 6),
                Text(
                  '$text ($count)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Divider(color: color.withValues(alpha: 0.3), thickness: 1),
          ),
        ],
      ),
    );
  }
}

class _ProgressPill extends StatelessWidget {
  final int current;
  final int total;

  const _ProgressPill({required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : current / total;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1F2937).withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              value: ratio,
              strokeWidth: 3,
              strokeCap: StrokeCap.round,
              backgroundColor: const Color(0xFFE5E7EB),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFF16A34A)),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${(ratio * 100).toStringAsFixed(0)}%',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1F2937),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.lg, vertical: AppSizes.xxl),
      child: Center(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFFFC107).withValues(alpha: 0.18),
                    const Color(0xFFFF7043).withValues(alpha: 0.10),
                  ],
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 44, color: const Color(0xFFFFA000)),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF374151),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF9CA3AF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
