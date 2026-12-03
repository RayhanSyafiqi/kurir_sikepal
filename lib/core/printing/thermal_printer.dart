import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrinterException implements Exception {
  final String message;
  const PrinterException(this.message);
  @override
  String toString() => message;
}

/// Printer thermal yang dipilih kurir (disimpan di HP).
class PrinterConfig {
  final String mac;
  final String name;

  /// Karakter per baris: 32 (kertas 58mm) atau 48 (kertas 80mm).
  final int width;

  const PrinterConfig({
    required this.mac,
    required this.name,
    required this.width,
  });

  String get paperLabel => width >= 48 ? '80mm' : '58mm';
}

/// Koneksi ke printer thermal Bluetooth (sudah di-pair di pengaturan HP).
class ThermalPrinter {
  ThermalPrinter._();

  static const _kMac = 'printer_mac';
  static const _kName = 'printer_name';
  static const _kWidth = 'printer_width';

  static Future<PrinterConfig?> saved() async {
    final prefs = await SharedPreferences.getInstance();
    final mac = prefs.getString(_kMac);
    if (mac == null || mac.isEmpty) return null;
    return PrinterConfig(
      mac: mac,
      name: prefs.getString(_kName) ?? mac,
      width: prefs.getInt(_kWidth) ?? 32,
    );
  }

  static Future<void> save(PrinterConfig c) async {
    final prefs = await SharedPreferences.getInstance();
    final old = prefs.getString(_kMac);
    await prefs.setString(_kMac, c.mac);
    await prefs.setString(_kName, c.name);
    await prefs.setInt(_kWidth, c.width);
    if (old != null && old != c.mac) {
      // Ganti printer: putuskan koneksi lama
      try {
        await PrintBluetoothThermal.disconnect;
      } catch (_) {}
    }
  }

  static Future<void> _ensureReady() async {
    final granted = await PrintBluetoothThermal.isPermissionBluetoothGranted;
    if (!granted) {
      throw const PrinterException(
          'Izin Bluetooth belum diberikan. Izinkan "Perangkat sekitar" untuk aplikasi ini.');
    }
    final on = await PrintBluetoothThermal.bluetoothEnabled;
    if (!on) {
      throw const PrinterException('Bluetooth mati. Nyalakan Bluetooth dulu.');
    }
  }

  /// Daftar perangkat Bluetooth yang sudah di-pair.
  static Future<List<BluetoothInfo>> paired() async {
    await _ensureReady();
    return PrintBluetoothThermal.pairedBluetooths;
  }

  static Future<void> _connect(PrinterConfig c) async {
    if (await PrintBluetoothThermal.connectionStatus) return;
    final ok = await PrintBluetoothThermal.connect(macPrinterAddress: c.mac);
    if (!ok) {
      throw PrinterException(
          'Tidak bisa terhubung ke ${c.name}. Pastikan printer menyala & dekat.');
    }
  }

  /// Kirim beberapa dokumen berurutan (mis. satu nota per toko).
  /// [onProgress] dipanggil setelah tiap dokumen selesai.
  static Future<void> printAll(
    PrinterConfig c,
    List<List<int>> docs, {
    void Function(int done)? onProgress,
  }) async {
    await _ensureReady();
    await _connect(c);
    for (var i = 0; i < docs.length; i++) {
      var ok = await PrintBluetoothThermal.writeBytes(docs[i]);
      if (!ok) {
        // Koneksi bisa putus di tengah jalan: sambung ulang sekali
        await _connect(c);
        ok = await PrintBluetoothThermal.writeBytes(docs[i]);
        if (!ok) {
          throw PrinterException(
              'Gagal mengirim nota ke printer (${i + 1}/${docs.length}).');
        }
      }
      onProgress?.call(i + 1);
      // Jeda singkat agar buffer printer tidak penuh
      if (i < docs.length - 1) {
        await Future<void>.delayed(const Duration(milliseconds: 600));
      }
    }
  }
}
