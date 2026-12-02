/// Satu transaksi dalam setoran (order toko atau orderan tambahan).
class SetoranItem {
  final String id;
  final String type; // ORDER | EXTRA
  final DateTime date;
  final String name;
  final String? route;
  final double amount;
  final String? paymentMethod; // CASH | TRANSFER
  final DateTime? paidAt;
  final String paymentStatus; // PAID | VERIFIED

  SetoranItem({
    required this.id,
    required this.type,
    required this.date,
    required this.name,
    this.route,
    required this.amount,
    this.paymentMethod,
    this.paidAt,
    required this.paymentStatus,
  });

  bool get isExtra => type == 'EXTRA';

  factory SetoranItem.fromJson(Map<String, dynamic> j) => SetoranItem(
        id: j['id']?.toString() ?? '',
        type: j['type']?.toString() ?? 'ORDER',
        date: DateTime.tryParse(j['date']?.toString() ?? '') ?? DateTime.now(),
        name: j['name']?.toString() ?? '-',
        route: j['route']?.toString(),
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        paymentMethod: j['paymentMethod']?.toString(),
        paidAt: DateTime.tryParse(j['paidAt']?.toString() ?? '')?.toLocal(),
        paymentStatus: j['paymentStatus']?.toString() ?? 'PAID',
      );
}

class SetoranData {
  final double pendingAmount;
  final double pendingCash;
  final double pendingTransfer;
  final int pendingCount;
  final double doneAmount;
  final double doneCash;
  final double doneTransfer;
  final int doneCount;
  final List<SetoranItem> pending;
  final List<SetoranItem> done;

  SetoranData({
    required this.pendingAmount,
    required this.pendingCash,
    required this.pendingTransfer,
    required this.pendingCount,
    required this.doneAmount,
    required this.doneCash,
    required this.doneTransfer,
    required this.doneCount,
    required this.pending,
    required this.done,
  });

  factory SetoranData.fromJson(Map<String, dynamic> j) {
    final t = Map<String, dynamic>.from(j['totals'] as Map? ?? {});
    double n(String k) => (t[k] as num?)?.toDouble() ?? 0;
    List<SetoranItem> list(dynamic v) => (v is List ? v : const [])
        .whereType<Map>()
        .map((e) => SetoranItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return SetoranData(
      pendingAmount: n('pendingAmount'),
      pendingCash: n('pendingCash'),
      pendingTransfer: n('pendingTransfer'),
      pendingCount: (t['pendingCount'] as num?)?.toInt() ?? 0,
      doneAmount: n('doneAmount'),
      doneCash: n('doneCash'),
      doneTransfer: n('doneTransfer'),
      doneCount: (t['doneCount'] as num?)?.toInt() ?? 0,
      pending: list(j['pending']),
      done: list(j['done']),
    );
  }
}
