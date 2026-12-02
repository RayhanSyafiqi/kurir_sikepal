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

  /// Setoran milik kurir. `pending` selalu semua yang belum disetor,
  /// `done` dibatasi rentang tanggal order.
  static Future<SetoranData> getSetoran({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final res = await ApiClient.get(
      ApiConfig.setoran,
      query: {
        'startDate': _dateStr(startDate),
        'endDate': _dateStr(endDate),
      },
    );
    return SetoranData.fromJson(_asMap(res['data'], 'setoran'));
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
