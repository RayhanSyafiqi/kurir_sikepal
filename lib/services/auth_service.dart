import 'dart:convert';
import '../core/config/api_config.dart';
import '../core/network/api_client.dart';
import '../core/storage/token_storage.dart';
import '../models/user_model.dart';

class AuthService {
  AuthService._();

  static Future<(User, String)> login(String email, String password) async {
    final res = await ApiClient.post(
      ApiConfig.login,
      body: {'email': email, 'password': password},
    );

    final data = res['data'] as Map<String, dynamic>;
    final token = data['token'] as String;
    final user = User.fromJson(data['user'] as Map<String, dynamic>);

    await TokenStorage.save(token);
    await TokenStorage.saveUserJson(jsonEncode(user.toJson()));

    return (user, token);
  }

  static Future<User> me() async {
    final res = await ApiClient.get(ApiConfig.me);
    return User.fromJson(res['data'] as Map<String, dynamic>);
  }

  /// Ubah nama dan/atau foto profil.
  /// [image]: base64 foto baru. [removeImage] = true untuk menghapus foto.
  static Future<User> updateProfile({
    String? name,
    String? image,
    bool removeImage = false,
  }) async {
    final body = <String, dynamic>{
      if (name != null) 'name': name,
      if (image != null) 'image': image,
      if (removeImage) 'image': null,
    };
    final res = await ApiClient.patch(ApiConfig.users, body: body);
    final user = User.fromJson(res['data'] as Map<String, dynamic>);

    // Simpan data user (tanpa foto agar penyimpanan lokal tetap kecil)
    final cached = user.toJson()..['image'] = null;
    await TokenStorage.saveUserJson(jsonEncode(cached));
    return user;
  }

  /// Ubah password. Server memverifikasi [currentPassword] terlebih dahulu;
  /// bila salah, melempar ApiException berisi pesan dari server
  /// (mis. "Password lama salah. Sisa 4 percobaan.").
  static Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await ApiClient.patch(
      ApiConfig.users,
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
  }

  static Future<void> logout() => TokenStorage.clear();
}
