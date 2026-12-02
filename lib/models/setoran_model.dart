DateTime? _dt(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

double _num(dynamic v) => (v as num?)?.toDouble() ?? 0;

/// Pembayaran CASH yang diterima kurir pada tanggal setoran.
class CashPayment {
  final String id;
  final String type; // ORDER | EXTRA
  final String name;
  final String? route;
  final DateTime? orderDate;
  final double amount;
  final DateTime? paidAt;

  /// Sudah diterima admin (disetor).
  final bool deposited;

  CashPayment({
    required this.id,
    required this.type,
    required this.name,
    this.route,
    this.orderDate,
    required this.amount,
    this.paidAt,
    required this.deposited,
  });

  bool get isExtra => type == 'EXTRA';

  factory CashPayment.fromJson(Map<String, dynamic> j) => CashPayment(
        id: j['id']?.toString() ?? '',
        type: j['type']?.toString() ?? 'ORDER',
        name: j['name']?.toString() ?? '-',
        route: j['route']?.toString(),
        // Tanggal order disimpan 00:00 UTC → jangan dikonversi ke lokal
        orderDate: DateTime.tryParse(j['orderDate']?.toString() ?? ''),
        amount: _num(j['amount']),
        paidAt: _dt(j['paidAt']),
        deposited: j['deposited'] == true,
      );
}

/// Pengeluaran kurir (parkir, bensin, dll).
class Expense {
  final String id;
  final double amount;
  final String description;
  final DateTime? createdAt;

  /// Foto bukti — hanya ada saat mengambil detail.
  final String? proof;

  /// Sudah diterima admin bersama setoran → tidak bisa dihapus.
  final bool verified;

  Expense({
    required this.id,
    required this.amount,
    required this.description,
    this.createdAt,
    this.proof,
    this.verified = false,
  });

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        id: j['id']?.toString() ?? '',
        amount: _num(j['amount']),
        description: j['description']?.toString() ?? '-',
        createdAt: _dt(j['createdAt']),
        proof: j['proof']?.toString(),
        verified: j['verifiedAt'] != null,
      );
}

/// Setoran kurir untuk satu tanggal (tanggal bayar).
class SetoranHarian {
  final String date;
  final bool isToday;

  /// Total cash yang belum disetor (semua tanggal).
  final double pendingCash;
  final int pendingCashCount;

  final double cashTotal;
  final double expenseTotal;

  /// Cash − pengeluaran = uang yang harus disetor untuk tanggal ini.
  final double netTotal;

  final List<CashPayment> cashPayments;
  final List<Expense> expenses;

  SetoranHarian({
    required this.date,
    required this.isToday,
    required this.pendingCash,
    required this.pendingCashCount,
    required this.cashTotal,
    required this.expenseTotal,
    required this.netTotal,
    required this.cashPayments,
    required this.expenses,
  });

  factory SetoranHarian.fromJson(Map<String, dynamic> j) {
    final t = Map<String, dynamic>.from(j['totals'] as Map? ?? {});
    List<T> list<T>(dynamic v, T Function(Map<String, dynamic>) f) =>
        (v is List ? v : const [])
            .whereType<Map>()
            .map((e) => f(Map<String, dynamic>.from(e)))
            .toList();
    return SetoranHarian(
      date: j['date']?.toString() ?? '',
      isToday: j['isToday'] == true,
      pendingCash: _num(j['pendingCash']),
      pendingCashCount: (j['pendingCashCount'] as num?)?.toInt() ?? 0,
      cashTotal: _num(t['cash']),
      expenseTotal: _num(t['expense']),
      netTotal: _num(t['net']),
      cashPayments: list(j['cashPayments'], CashPayment.fromJson),
      expenses: list(j['expenses'], Expense.fromJson),
    );
  }
}
