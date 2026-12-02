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
