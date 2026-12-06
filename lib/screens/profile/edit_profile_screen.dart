import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/avatar_image.dart';
import '../../core/utils/image_picker_helper.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/yellow_header.dart';

/// Halaman Edit Profil kurir: ubah nama, foto, dan password.
/// Ganti password wajib memasukkan password lama (diverifikasi server).
class EditProfileScreen extends StatefulWidget {
  final User user;

  const EditProfileScreen({super.key, required this.user});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const _minPassword = 6;

  late User _user;

  // ---- Profil ----
  final _profileForm = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  Uint8List? _newPhoto; // foto baru yang dipilih (belum disimpan)
  bool _removePhoto = false;
  bool _savingProfile = false;

  // ---- Password ----
  final _pwForm = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _savingPw = false;
  String? _currentError; // pesan dari server, mis. "Password lama salah"

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _nameCtrl = TextEditingController(text: _user.name);
    _nameCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  bool get _profileDirty =>
      _nameCtrl.text.trim() != _user.name || _newPhoto != null || _removePhoto;

  Uint8List? get _shownPhoto {
    if (_newPhoto != null) return _newPhoto;
    if (_removePhoto) return null;
    return avatarBytes(_user.image);
  }

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppColors.danger : AppColors.success,
        behavior: SnackBarBehavior.floating,
      ));
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePickerHelper.pickImage(context, title: 'Foto Profil');
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.lengthInBytes > 2 * 1024 * 1024) {
      _toast('Ukuran foto maksimal 2 MB', error: true);
      return;
    }
    setState(() {
      _newPhoto = bytes;
      _removePhoto = false;
    });
  }

  Future<void> _saveProfile() async {
    if (!(_profileForm.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _savingProfile = true);
    try {
      final name = _nameCtrl.text.trim();
      final updated = await AuthService.updateProfile(
        name: name != _user.name ? name : null,
        image: _newPhoto != null ? base64Encode(_newPhoto!) : null,
        removeImage: _removePhoto && _newPhoto == null,
      );
      if (!mounted) return;
      setState(() {
        _user = updated;
        _newPhoto = null;
        _removePhoto = false;
      });
      _nameCtrl.text = updated.name;
      _toast('Profil berhasil disimpan');
    } on ApiException catch (e) {
      if (mounted) _toast(e.message, error: true);
    } catch (_) {
      if (mounted) _toast('Gagal menyimpan profil', error: true);
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _changePassword() async {
    setState(() => _currentError = null);
    if (!(_pwForm.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _savingPw = true);
    try {
      await AuthService.changePassword(
        currentPassword: _currentCtrl.text,
        newPassword: _newCtrl.text,
      );
      if (!mounted) return;
      _currentCtrl.clear();
      _newCtrl.clear();
      _confirmCtrl.clear();
      _toast('Password berhasil diubah');
    } on ApiException catch (e) {
      if (!mounted) return;
      final msg = e.message;
      // Kesalahan password lama ditampilkan langsung di kolomnya
      if (msg.toLowerCase().contains('password lama') ||
          msg.toLowerCase().contains('percobaan')) {
        setState(() => _currentError = msg);
        _pwForm.currentState?.validate();
      } else {
        _toast(msg, error: true);
      }
    } catch (_) {
      if (mounted) _toast('Gagal mengubah password', error: true);
    } finally {
      if (mounted) setState(() => _savingPw = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const YellowHeader(title: 'Edit Profil'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.lg,
                AppSizes.lg,
                AppSizes.lg,
                AppSizes.xxl,
              ),
              children: [
                _profileCard(),
                const SizedBox(height: AppSizes.lg),
                _passwordCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ====================== PROFIL ======================

  Widget _profileCard() {
    final photo = _shownPhoto;
    final initial = (_nameCtrl.text.trim().isNotEmpty
            ? _nameCtrl.text.trim()
            : _user.name)
        .characters
        .first
        .toUpperCase();

    return _card(
      child: Form(
        key: _profileForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionTitle(Icons.person_rounded, 'Profil'),
            const SizedBox(height: AppSizes.lg),
            Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.primaryLight,
                      shape: BoxShape.circle,
                    ),
                    child: CircleAvatar(
                      radius: 52,
                      backgroundColor: AppColors.brandYellow,
                      backgroundImage: photo != null ? MemoryImage(photo) : null,
                      child: photo == null
                          ? Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            )
                          : null,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Material(
                      color: AppColors.textPrimary,
                      shape: const CircleBorder(
                        side: BorderSide(color: Colors.white, width: 3),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _savingProfile ? null : _pickPhoto,
                        child: const Padding(
                          padding: EdgeInsets.all(9),
                          child: Icon(Icons.photo_camera_rounded,
                              size: 18, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: _savingProfile ? null : _pickPhoto,
                  child: Text(photo != null ? 'Ganti foto' : 'Unggah foto'),
                ),
                if (photo != null)
                  TextButton(
                    onPressed: _savingProfile
                        ? null
                        : () => setState(() {
                              _newPhoto = null;
                              _removePhoto = true;
                            }),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger),
                    child: const Text('Hapus'),
                  ),
                if (_newPhoto != null || _removePhoto)
                  TextButton(
                    onPressed: _savingProfile
                        ? null
                        : () => setState(() {
                              _newPhoto = null;
                              _removePhoto = false;
                            }),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.textSecondary),
                    child: const Text('Batal'),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.md),
            TextFormField(
              controller: _nameCtrl,
              maxLength: 100,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama',
                prefixIcon: Icon(Icons.badge_outlined),
                counterText: '',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
            ),
            const SizedBox(height: AppSizes.md),
            TextFormField(
              initialValue: _user.email,
              readOnly: true,
              enabled: false,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.alternate_email_rounded),
              ),
            ),
            const SizedBox(height: AppSizes.lg),
            AppButton(
              label: 'Simpan Profil',
              icon: Icons.check_rounded,
              loading: _savingProfile,
              onPressed: _profileDirty && !_savingProfile ? _saveProfile : null,
            ),
          ],
        ),
      ),
    );
  }

  // ====================== PASSWORD ======================

  Widget _passwordCard() {
    return _card(
      child: Form(
        key: _pwForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionTitle(Icons.lock_rounded, 'Ubah Password'),
            const SizedBox(height: 4),
            const Text(
              'Demi keamanan, masukkan password lama terlebih dahulu.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSizes.lg),
            _passwordField(
              controller: _currentCtrl,
              label: 'Password lama',
              show: _showCurrent,
              onToggle: () => setState(() => _showCurrent = !_showCurrent),
              onChanged: (_) {
                if (_currentError != null) setState(() => _currentError = null);
              },
              validator: (v) {
                if (v == null || v.isEmpty) return 'Masukkan password lama';
                return _currentError;
              },
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSizes.md),
              child: Divider(height: 1),
            ),
            _passwordField(
              controller: _newCtrl,
              label: 'Password baru',
              show: _showNew,
              onToggle: () => setState(() => _showNew = !_showNew),
              validator: (v) {
                if (v == null || v.length < _minPassword) {
                  return 'Password baru minimal $_minPassword karakter';
                }
                if (v == _currentCtrl.text) {
                  return 'Password baru tidak boleh sama dengan password lama';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSizes.md),
            _passwordField(
              controller: _confirmCtrl,
              label: 'Ulangi password baru',
              show: _showConfirm,
              onToggle: () => setState(() => _showConfirm = !_showConfirm),
              validator: (v) =>
                  v != _newCtrl.text ? 'Konfirmasi password tidak sama' : null,
            ),
            const SizedBox(height: AppSizes.lg),
            AppButton(
              label: 'Ubah Password',
              icon: Icons.lock_reset_rounded,
              loading: _savingPw,
              onPressed: _savingPw ? null : _changePassword,
            ),
          ],
        ),
      ),
    );
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool show,
    required VoidCallback onToggle,
    required String? Function(String?) validator,
    void Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: !show,
      enableSuggestions: false,
      autocorrect: false,
      onChanged: onChanged,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.key_rounded),
        errorMaxLines: 2,
        suffixIcon: IconButton(
          onPressed: onToggle,
          icon: Icon(show
              ? Icons.visibility_off_rounded
              : Icons.visibility_rounded),
        ),
      ),
    );
  }

  // ====================== UI helper ======================

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
        boxShadow: AppColors.softShadow,
      ),
      child: child,
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.accent),
        ),
        const SizedBox(width: AppSizes.md),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
