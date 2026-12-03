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

  /// Status pengajuan setoran yang memuat pembayaran ini (PENDING/...).
  final String? depositStatus;

  CashPayment({
    required this.id,
    required this.type,
    required this.name,
    this.route,
    this.orderDate,
    required this.amount,
    this.paidAt,
    this.deposited = false,
    this.depositStatus,
  });

  /// Sedang diajukan & menunggu persetujuan admin.
  bool get awaitingApproval => !deposited && depositStatus == 'PENDING';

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
        depositStatus: j['depositStatus']?.toString(),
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

  /// Status pengajuan setoran yang memuat pengeluaran ini.
  final String? depositStatus;

  Expense({
    required this.id,
    required this.amount,
    required this.description,
    this.createdAt,
    this.proof,
    this.verified = false,
    this.depositStatus,
  });

  bool get awaitingApproval => !verified && depositStatus == 'PENDING';

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        id: j['id']?.toString() ?? '',
        amount: _num(j['amount']),
        description: j['description']?.toString() ?? '-',
        createdAt: _dt(j['createdAt']),
        proof: j['proof']?.toString(),
        verified: j['verifiedAt'] != null,
        depositStatus: j['depositStatus']?.toString(),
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

List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) f) =>
    (v is List ? v : const [])
        .whereType<Map>()
        .map((e) => f(Map<String, dynamic>.from(e)))
        .toList();

/// Pembayaran cash & pengeluaran yang bisa diajukan sebagai setoran.
class DepositCandidates {
  final List<CashPayment> cashPayments;
  final List<Expense> expenses;

  DepositCandidates({required this.cashPayments, required this.expenses});

  factory DepositCandidates.fromJson(Map<String, dynamic> j) =>
      DepositCandidates(
        cashPayments: _list(j['cashPayments'], CashPayment.fromJson),
        expenses: _list(j['expenses'], Expense.fromJson),
      );
}

/// Pengajuan setoran kurir ke admin.
class Deposit {
  final String id;
  final String status; // PENDING | APPROVED | REJECTED
  final double cashAmount;
  final double expenseAmount;
  final double amount;
  final String? note;
  final String? rejectReason;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;

  /// Waktu foto bukti setoran diambil (foto diambil terpisah lewat detail).
  final DateTime? proofAt;
  final List<CashPayment> cashPayments;
  final List<Expense> expenses;

  Deposit({
    required this.id,
    required this.status,
    required this.cashAmount,
    required this.expenseAmount,
    required this.amount,
    this.note,
    this.rejectReason,
    this.createdAt,
    this.reviewedAt,
    this.reviewedBy,
    this.proofAt,
    this.cashPayments = const [],
    this.expenses = const [],
  });

  bool get isPending => status == 'PENDING';
  bool get isApproved => status == 'APPROVED';
  bool get isRejected => status == 'REJECTED';
  bool get hasProof => proofAt != null;

  factory Deposit.fromJson(Map<String, dynamic> j) {
    CashPayment order(Map<String, dynamic> o) => CashPayment(
          id: o['id']?.toString() ?? '',
          type: 'ORDER',
          name: (o['store'] as Map?)?['name']?.toString() ?? '-',
          route: (o['route'] as Map?)?['name']?.toString(),
          orderDate: DateTime.tryParse(o['date']?.toString() ?? ''),
          amount: _num(o['totalAmount']),
          paidAt: _dt(o['paymentProofAt']),
          deposited: o['paymentStatus'] == 'VERIFIED',
        );
    CashPayment extra(Map<String, dynamic> e) => CashPayment(
          id: e['id']?.toString() ?? '',
          type: 'EXTRA',
          name: e['customerName']?.toString() ?? 'Orderan tambahan',
          orderDate: DateTime.tryParse(e['date']?.toString() ?? ''),
          amount: _num(e['totalAmount']),
          paidAt: _dt(e['paymentProofAt']),
          deposited: e['paymentStatus'] == 'VERIFIED',
        );
    return Deposit(
      id: j['id']?.toString() ?? '',
      status: j['status']?.toString() ?? 'PENDING',
      cashAmount: _num(j['cashAmount']),
      expenseAmount: _num(j['expenseAmount']),
      amount: _num(j['amount']),
      note: j['note']?.toString(),
      rejectReason: j['rejectReason']?.toString(),
      createdAt: _dt(j['createdAt']),
      reviewedAt: _dt(j['reviewedAt']),
      reviewedBy: (j['reviewedBy'] as Map?)?['name']?.toString(),
      proofAt: _dt(j['proofAt']),
      cashPayments: [
        ..._list(j['orders'], order),
        ..._list(j['extraOrders'], extra),
      ],
      expenses: _list(j['expenses'], Expense.fromJson),
    );
  }
}
