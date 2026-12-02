/// Performa kurir pada satu periode (sama dengan perhitungan dashboard admin).
class Performa {
  final int assignedDays;
  final int presentDays;
  final int pendingAttendance;
  final int orders;
  final int stores;
  final int shipped;
  final int retur;
  final int sisa;
  final double sales;

  /// Tagihan yang wajib ditagih kurir ini (sebagai penagih).
  final double billed;
  final double collected;
  final double deposited;
  final int withProof;
  final int extraCount;
  final double extraSales;
  final double? attendanceRate;
  final double? collectionRate;
  final double? proofRate;
  final double? score;

  Performa({
    required this.assignedDays,
    required this.presentDays,
    required this.pendingAttendance,
    required this.orders,
    required this.stores,
    required this.shipped,
    required this.retur,
    required this.sisa,
    required this.sales,
    required this.billed,
    required this.collected,
    required this.deposited,
    required this.withProof,
    required this.extraCount,
    required this.extraSales,
    this.attendanceRate,
    this.collectionRate,
    this.proofRate,
    this.score,
  });

  factory Performa.fromJson(Map<String, dynamic> j) {
    int i(String k) => (j[k] as num?)?.toInt() ?? 0;
    double d(String k) => (j[k] as num?)?.toDouble() ?? 0;
    double? p(String k) => (j[k] as num?)?.toDouble();
    return Performa(
      assignedDays: i('assignedDays'),
      presentDays: i('presentDays'),
      pendingAttendance: i('pendingAttendance'),
      orders: i('orders'),
      stores: i('stores'),
      shipped: i('shipped'),
      retur: i('retur'),
      sisa: i('sisa'),
      sales: d('sales'),
      // Server lama belum mengirim `billed` → pakai penjualan
      billed: j.containsKey('billed') ? d('billed') : d('sales'),
      collected: d('collected'),
      deposited: d('deposited'),
      withProof: i('withProof'),
      extraCount: i('extraCount'),
      extraSales: d('extraSales'),
      attendanceRate: p('attendanceRate'),
      collectionRate: p('collectionRate'),
      proofRate: p('proofRate'),
      score: p('score'),
    );
  }
}

class PerformaResult {
  final Performa? performa;
  final int? rank;
  final int totalCouriers;

  PerformaResult({this.performa, this.rank, required this.totalCouriers});

  factory PerformaResult.fromJson(Map<String, dynamic> j) => PerformaResult(
        performa: j['performa'] is Map
            ? Performa.fromJson(Map<String, dynamic>.from(j['performa']))
            : null,
        rank: (j['rank'] as num?)?.toInt(),
        totalCouriers: (j['totalCouriers'] as num?)?.toInt() ?? 0,
      );
}
