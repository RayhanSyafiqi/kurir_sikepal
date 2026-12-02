import 'package:flutter/material.dart';
import '../../models/store_model.dart';
import '../../widgets/yellow_header.dart';
import 'tabs/today_tab.dart';
import 'tabs/transaksi_tab.dart';
import 'tabs/produk_tab.dart';

class StoreDetailScreen extends StatefulWidget {
  final Store store;
  final String mode; // ✅ 'DELIVERY' atau 'TRANSACTION'

  const StoreDetailScreen({
    super.key,
    required this.store,
    this.mode = 'DELIVERY', // Default
  });

  @override
  State<StoreDetailScreen> createState() => _StoreDetailScreenState();
}

class _StoreDetailScreenState extends State<StoreDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    // 2 tab untuk mode pengiriman
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDelivery = widget.mode == 'DELIVERY';

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      body: Column(
        children: [
          YellowHeader(
            title: widget.store.name ?? 'Detail Toko',
            subtitle: widget.store.city ?? widget.store.address ?? '',
          ),
          if (isDelivery)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1F2937).withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: TabBar(
                controller: _tab,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF8A65), Color(0xFFFF7043)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF7043).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                labelColor: Colors.white,
                unselectedLabelColor: const Color(0xFF6B7280),
                splashBorderRadius: BorderRadius.circular(14),
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                ),
                tabs: const [
                  Tab(text: 'HARI INI'),
                  Tab(text: 'PRODUK'),
                ],
              ),
            ),
          Expanded(
            child: isDelivery
                ? TabBarView(
                    controller: _tab,
                    children: [
                      TodayTab(storeId: widget.store.id),
                      ProdukTab(storeId: widget.store.id),
                    ],
                  )
                // Mode transaksi: hanya daftar nota (tab Retur dihapus)
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: TransaksiTab(storeId: widget.store.id),
                  ),
          ),
        ],
      ),
    );
  }
}
