import '../core/config/api_config.dart';
import '../core/network/api_client.dart';
import '../models/performa_model.dart';
import '../models/setoran_model.dart';

/// Laporan kurir: setoran uang & performa.
class ReportService {
  ReportService._();

  static String _dateStr(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Map<String, dynamic> _asMap(dynamic data, String context) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw Exception('Format data tidak valid ($context)');
  }

  /// Setoran kurir untuk satu tanggal bayar (cash, pengeluaran, total).
  static Future<SetoranHarian> getSetoranHarian(DateTime date) async {
    final res = await ApiClient.get(
      ApiConfig.setoranHarian,
      query: {'date': _dateStr(date)},
    );
    return SetoranHarian.fromJson(_asMap(res['data'], 'setoran harian'));
  }

  // ==================== PENGELUARAN ====================
  /// Tambah pengeluaran hari ini. [proof] = foto bukti (base64, wajib).
  static Future<Expense> addExpense({
    required int amount,
    required String description,
    required String proof,
  }) async {
    final res = await ApiClient.post(
      ApiConfig.expenses,
      body: {'amount': amount, 'description': description, 'proof': proof},
    );
    return Expense.fromJson(_asMap(res['data'], 'tambah pengeluaran'));
  }

  /// Detail pengeluaran beserta foto bukti.
  static Future<Expense> getExpense(String id) async {
    final res = await ApiClient.get(ApiConfig.expenseDetail(id));
    return Expense.fromJson(_asMap(res['data'], 'detail pengeluaran'));
  }

  /// Hapus pengeluaran (hanya di hari yang sama).
  static Future<void> deleteExpense(String id) async {
    await ApiClient.delete(ApiConfig.expenseDetail(id));
  }

  // ==================== PENGAJUAN SETORAN ====================
  /// Pembayaran cash & pengeluaran yang bisa diajukan sebagai setoran.
  static Future<DepositCandidates> getDepositCandidates() async {
    final res = await ApiClient.get(ApiConfig.depositCandidates);
    return DepositCandidates.fromJson(_asMap(res['data'], 'kandidat setoran'));
  }

  /// Ajukan setoran ke admin. Total uang dihitung ulang di server.
  static Future<void> createDeposit({
    required List<CashPayment> payments,
    required List<Expense> expenses,
    required String proof,
    String? note,
  }) async {
    await ApiClient.post(
      ApiConfig.deposits,
      body: {
        'orderIds': [
          for (final p in payments)
            if (!p.isExtra) p.id
        ],
        'extraOrderIds': [
          for (final p in payments)
            if (p.isExtra) p.id
        ],
        'expenseIds': [for (final e in expenses) e.id],
        'proof': proof,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }

  /// Foto bukti setoran (base64), null bila tidak ada.
  static Future<String?> getDepositProof(String id) async {
    final res = await ApiClient.get(ApiConfig.depositDetail(id));
    final proof = _asMap(res['data'], 'bukti setoran')['proof'];
    return proof is String && proof.isNotEmpty ? proof : null;
  }

  /// Riwayat pengajuan setoran (terbaru dulu).
  static Future<List<Deposit>> getDeposits() async {
    final res = await ApiClient.get(ApiConfig.deposits);
    final data = res['data'];
    return (data is List ? data : const [])
        .whereType<Map>()
        .map((e) => Deposit.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Performa kurir pada rentang tanggal (maks 92 hari).
  static Future<PerformaResult> getPerforma({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final res = await ApiClient.get(
      ApiConfig.performa,
      query: {
        'startDate': _dateStr(startDate),
        'endDate': _dateStr(endDate),
      },
    );
    return PerformaResult.fromJson(_asMap(res['data'], 'performa'));
  }
}
