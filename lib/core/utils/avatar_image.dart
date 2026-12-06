import 'dart:convert';
import 'dart:typed_data';

/// Ubah nilai foto profil dari server (base64 mentah atau data URL)
/// menjadi bytes untuk Image.memory. Null bila kosong / tidak valid.
Uint8List? avatarBytes(String? value) {
  final v = value?.trim() ?? '';
  if (v.isEmpty) return null;
  final comma = v.startsWith('data:') ? v.indexOf(',') : -1;
  final b64 = comma >= 0 ? v.substring(comma + 1) : v;
  try {
    return base64Decode(b64.replaceAll(RegExp(r'\s'), ''));
  } catch (_) {
    return null;
  }
}
