import 'package:flutter/material.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/printing/nota_builder.dart';
import '../../models/order_model.dart';
import '../../models/store_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/order_service.dart';
import '../../services/store_service.dart';
import '../store_detail/store_detail_screen.dart';
import '../home/widgets/transaksi_summary_card.dart';
import '../home/widgets/store_summary_card.dart';
import '../home/widgets/payment_method_card.dart';
import '../../widgets/yellow_header.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/date_nav_bar.dart';
import '../../widgets/store_search.dart';
import '../../widgets/nota_print.dart';

class TransaksiScreen extends StatefulWidget {
  const TransaksiScreen({super.key});

  @override
  State<TransaksiScreen> createState() => _TransaksiScreenState();
}

class _TransaksiScreenState extends State<TransaksiScreen> {
  bool _loading = true;
  User? _user;

  /// Semua order pada tanggal terpilih (jalur yang di-assign hari ini).
  List<Order> _dayOrders = [];
  List<Order> _allUnpaidOrders = [];
  // Order lunas pada tanggal terpilih
  List<Order> _paidOrders = [];
  List<Store> _stores = [];

  // Tanggal order yang ditagih (default: kemarin)
  DateTime _selectedDate = DateTime.now().subtract(const Duration(days: 1));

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
      if (!_searching) _clearSearch();
    });
  }

  void _clearSearch() {
    _query = '';
    _searchCtrl.clear();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final d = _selectedDate;
      final results = await Future.wait([
        AuthService.me(),
        // Semua status bayar pada tanggal ini → dipisah lunas / belum lunas
        OrderService.getAll(
          startDate: DateTime.utc(d.year, d.month, d.day),
          endDate: DateTime.utc(d.year, d.month, d.day, 23, 59, 59),
          limit: 500,
          assignedRoutes: true,
        ),
        StoreService.getAll(limit: 500),
      ]);

      if (mounted) {
        setState(() {
          _user = results[0] as User;
          _dayOrders = (results[1] as List<Order>)
              .where((o) => o.status != 'CANCELLED')
              .toList();
          _allUnpaidOrders =
              _dayOrders.where((o) => o.paymentStatus == 'UNPAID').toList();
          _paidOrders = _dayOrders.where((o) => o.isPaid).toList();
          _stores = results[2] as List<Store>;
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

  // ============ PER TOKO ============
  bool _isDelivered(Order o) => o.isDelivered;

  List<Order> _storeUnpaid(String storeId) => _allUnpaidOrders
      .where((o) => o.store?.id == storeId && _isDelivered(o))
      .toList();

  List<Order> _storePaid(String storeId) =>
      _paidOrders.where((o) => o.store?.id == storeId).toList();

  int _getStoreUnpaidCount(String storeId) => _storeUnpaid(storeId).length;

  double _getStorePiutang(String storeId) =>
      _storeUnpaid(storeId).fold(0.0, (sum, o) => sum + o.totalAmount);

  bool _isStoreWarning(String storeId, String? paymentMethod) {
    final storeUnpaid = _storeUnpaid(storeId);
    if (storeUnpaid.isEmpty) return false;
    final oldest =
        storeUnpaid.reduce((a, b) => a.date.isBefore(b.date) ? a : b);
    final daysLate = DateTime.now()
        .difference(
            DateTime(oldest.date.year, oldest.date.month, oldest.date.day))
        .inDays;
    final pm = paymentMethod ?? 'DAILY';
    if (pm == 'DAILY' && daysLate > 3) return true;
    if (pm == 'WEEKLY' && daysLate > 17) return true;
    if (pm == 'MONTHLY' && daysLate > 33) return true;
    return false;
  }

  StoreBillingStatus _billingStatus(String storeId) {
    if (_getStoreUnpaidCount(storeId) > 0) return StoreBillingStatus.toCollect;
    if (_storePaid(storeId).isNotEmpty) return StoreBillingStatus.collected;
    return StoreBillingStatus.none;
  }

  // ============ RINGKASAN ============
  List<Order> get _deliveredUnpaidOrders =>
      _allUnpaidOrders.where(_isDelivered).toList();

  /// Nota yang bisa dicetak untuk penagihan: sudah dikirim atau lunas.
  List<Order> get _billableOrders =>
      _dayOrders.where((o) => _isDelivered(o) || o.isPaid).toList();

  /// Real kirim = qty yang benar-benar terkirim pada tanggal ini.
  int get _realShippedQty =>
      _billableOrders.fold(0, (s, o) => s + o.shippedQuantity);

  int get _warningStoresCount =>
      _stores.where((s) => _isStoreWarning(s.id, s.paymentMethod)).length;

  /// Sisa produk = total sisa (tidak terjual) semua toko pada tanggal ini.
  int get _totalReturQty => _dayOrders.fold(0, (s, o) => s + o.sisaQuantity);

  double get _collectedAmount =>
      _paidOrders.fold(0.0, (s, o) => s + o.totalAmount);

  double get _totalPiutang =>
      _deliveredUnpaidOrders.fold(0.0, (s, o) => s + o.totalAmount);

  List<Order> get _cashOrders =>
      _paidOrders.where((o) => o.paymentMethod == 'CASH').toList();
  List<Order> get _transferOrders =>
      _paidOrders.where((o) => o.paymentMethod == 'TRANSFER').toList();

  // ============ DAFTAR TOKO ============
  bool _matchesQuery(Store s) {
    final q = _query.trim().toLowerCase();
    return q.isEmpty || (s.name ?? '').toLowerCase().contains(q);
  }

  int _byName(Store a, Store b) => (a.name ?? '').compareTo(b.name ?? '');

  /// Perlu ditagih: lewat tenggat dulu, lalu piutang terbesar.
  List<Store> get _toCollectStores {
    final list = _stores
        .where((s) =>
            _billingStatus(s.id) == StoreBillingStatus.toCollect &&
            _matchesQuery(s))
        .toList();
    list.sort((a, b) {
      final aw = _isStoreWarning(a.id, a.paymentMethod);
      final bw = _isStoreWarning(b.id, b.paymentMethod);
      if (aw != bw) return aw ? -1 : 1;
      return _getStorePiutang(b.id).compareTo(_getStorePiutang(a.id));
    });
    return list;
  }

  List<Store> _storesWith(StoreBillingStatus status) => _stores
      .where((s) => _billingStatus(s.id) == status && _matchesQuery(s))
      .toList()
    ..sort(_byName);

  @override
  Widget build(BuildContext context) {
    final toCollect = _toCollectStores;
    final collected = _storesWith(StoreBillingStatus.collected);
    final none = _storesWith(StoreBillingStatus.none);
    final noResult = toCollect.isEmpty && collected.isEmpty && none.isEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(80),
        child: YellowHeader(
          title: 'Transaksi',
          subtitle: 'Tagihan ${DateNavBar.format(_selectedDate)}',
        ),
      ),
      body: _loading
          ? const LoadingState()
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: AppSizes.xl),
                children: [
                  DateNavBar(
                    selectedDate: _selectedDate,
                    onChanged: (d) {
                      setState(() => _selectedDate = d);
                      _load();
                    },
                  ),
                  const SizedBox(height: AppSizes.md),
                  TransaksiSummaryCard(
                    user: _user,
                    collectedNota: _paidOrders.length,
                    totalNota: _dayOrders.length,
                    realShippedQty: _realShippedQty,
                    warningStores: _warningStoresCount,
                    returQty: _totalReturQty,
                    collectedAmount: _collectedAmount,
                    piutangAmount: _totalPiutang,
                  ),
                  const SizedBox(height: AppSizes.md),
                  PaymentMethodCard(
                    cashAmount:
                        _cashOrders.fold(0.0, (s, o) => s + o.totalAmount),
                    cashCount: _cashOrders.length,
                    transferAmount:
                        _transferOrders.fold(0.0, (s, o) => s + o.totalAmount),
                    transferCount: _transferOrders.length,
                  ),
                  const SizedBox(height: AppSizes.lg),
                  _sectionHeader(),
                  if (_searching)
                    StoreSearchField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      onClear: () => setState(_clearSearch),
                    ),
                  const SizedBox(height: AppSizes.md),
                  if (_stores.isEmpty)
                    const _EmptyState(
                      icon: Icons.store_mall_directory_outlined,
                      title: 'Belum ada toko',
                      message: 'Tidak ada jalur yang di-assign hari ini.',
                    )
                  else if (noResult)
                    _EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'Toko tidak ditemukan',
                      message: 'Tidak ada toko dengan nama "${_query.trim()}".',
                    )
                  else ...[
                    ...toCollect.map(_storeTile),
                    if (collected.isNotEmpty) ...[
                      _groupLabel('SUDAH DITAGIH'),
                      ...collected.map(_storeTile),
                    ],
                    if (none.isNotEmpty) ...[
                      _groupLabel('BELUM ADA TAGIHAN'),
                      ...none.map((s) => Opacity(
                            opacity: 0.7,
                            child: _storeTile(s),
                          )),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  Widget _storeTile(Store store) {
    final warning = _isStoreWarning(store.id, store.paymentMethod);
    final paid = _storePaid(store.id);
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(AppSizes.lg, 0, AppSizes.lg, AppSizes.md),
      child: StoreSummaryCard(
        store: store,
        billingStatus: _billingStatus(store.id),
        totalNota: _getStoreUnpaidCount(store.id),
        totalPiutang: _getStorePiutang(store.id),
        paidNota: paid.length,
        paidAmount: paid.fold(0.0, (s, o) => s + o.totalAmount),
        isWarning: warning,
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  StoreDetailScreen(store: store, mode: 'TRANSACTION'),
            ),
          );
          if (mounted) _load();
        },
      ),
    );
  }

  Widget _groupLabel(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSizes.lg, AppSizes.sm, AppSizes.lg, AppSizes.md),
        child: Row(
          children: [
            const Expanded(child: Divider(color: Color(0xFFE5E7EB))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF9CA3AF),
                  letterSpacing: 0.6,
                ),
              ),
            ),
            const Expanded(child: Divider(color: Color(0xFFE5E7EB))),
          ],
        ),
      );

  Widget _sectionHeader() {
    final warning = _warningStoresCount;
    final toCollect = _stores
        .where((s) => _billingStatus(s.id) == StoreBillingStatus.toCollect)
        .length;
    final subtitle = warning > 0
        ? '$warning toko lewat tenggat pembayaran'
        : toCollect > 0
            ? '$toCollect toko perlu ditagih'
            : 'Tidak ada toko yang perlu ditagih';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.lg),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Daftar Toko',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: warning > 0
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF6B7280),
                    fontWeight:
                        warning > 0 ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
          _BillingPill(
            count: _deliveredUnpaidOrders.length,
            isWarning: warning > 0,
          ),
          if (printableOrders(_billableOrders).isNotEmpty) ...[
            const SizedBox(width: 8),
            PrintAllButton(
              onTap: () => showPrintAllSheet(
                context,
                orders: _billableOrders,
                type: NotaType.billing,
                courierName: _user?.name,
              ),
            ),
          ],
          const SizedBox(width: 8),
          SearchToggleButton(active: _searching, onTap: _toggleSearch),
        ],
      ),
    );
  }
}

class _BillingPill extends StatelessWidget {
  final int count;
  final bool isWarning;

  const _BillingPill({required this.count, required this.isWarning});

  @override
  Widget build(BuildContext context) {
    final color = isWarning ? const Color(0xFFDC2626) : const Color(0xFF16A34A);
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
      child: Text(
        '$count nota',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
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
