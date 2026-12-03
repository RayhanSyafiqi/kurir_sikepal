import 'package:geolocator/geolocator.dart';

class LocationException implements Exception {
  final String message;
  const LocationException(this.message);
  @override
  String toString() => message;
}

/// Ambil titik koordinat kurir untuk dicetak di foto bukti.
class LocationHelper {
  LocationHelper._();

  /// Pastikan GPS menyala & izin lokasi diberikan (memunculkan dialog izin
  /// bila perlu). Lempar [LocationException] dengan pesan yang jelas.
  static Future<void> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(
          'GPS mati. Nyalakan lokasi (GPS) untuk mencatat titik koordinat bukti kirim.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationException(
          'Izin lokasi ditolak. Titik koordinat wajib untuk bukti kirim.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
          'Izin lokasi diblokir. Buka Pengaturan > Aplikasi > Sikepal Kurir > Izin, lalu izinkan Lokasi.');
    }
  }

  /// Posisi saat ini (maks. 15 detik), jatuh ke posisi terakhir yang
  /// diketahui bila sinyal GPS lemah.
  static Future<Position> current() async {
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      throw const LocationException(
          'Lokasi belum terdeteksi. Pindah ke tempat terbuka lalu coba lagi.');
    }
  }

  /// "-6.595038, 106.816635"
  static String coords(Position p) =>
      '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';

  /// Teks lokasi untuk dicetak di foto.
  static String stampText(Position p) => 'Koordinat: ${coords(p)}'
      '${p.accuracy > 0 ? ' (±${p.accuracy.round()} m)' : ''}';
}
