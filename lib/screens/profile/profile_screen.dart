import 'package:flutter/material.dart';
import '../../core/constants/app_sizes.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../widgets/yellow_header.dart';
import '../../core/constants/app_colors.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/app_button.dart';
import '../../core/utils/avatar_image.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  User? _user;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final u = await AuthService.me();
      if (mounted) setState(() => _user = u);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openEdit() async {
    final user = _user;
    if (user == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditProfileScreen(user: user)),
    );
    // Muat ulang agar nama & foto terbaru tampil
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const YellowHeader(title: 'Profil'),
          Expanded(
            child: _loading
                ? const LoadingState()
                : ListView(
                    padding: const EdgeInsets.all(AppSizes.lg),
                    children: [
                      const SizedBox(height: AppSizes.sm),
                      Center(child: _avatar()),
                      const SizedBox(height: AppSizes.md),
                      Text(
                        _user?.name ?? '-',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _user?.email ?? '-',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSizes.xl),
                      _card([
                        _row(Icons.person_rounded, 'Nama', _user?.name ?? '-'),
                        const Divider(height: 1),
                        _row(Icons.alternate_email_rounded, 'Email',
                            _user?.email ?? '-'),
                        const Divider(height: 1),
                        _row(Icons.badge_rounded, 'Role', 'Kurir'),
                      ]),
                      const SizedBox(height: AppSizes.lg),
                      AppButton(
                        label: 'Edit Profil',
                        icon: Icons.edit_rounded,
                        onPressed: _user == null ? null : _openEdit,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _avatar() {
    final photo = avatarBytes(_user?.image);
    if (photo != null) {
      return Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: AppColors.liftShadow,
        ),
        child: CircleAvatar(radius: 48, backgroundImage: MemoryImage(photo)),
      );
    }
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: AppColors.liftShadow,
      ),
      child: Container(
        width: 96,
        height: 96,
        decoration: const BoxDecoration(
          gradient: AppColors.brandGradient,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(
          (_user?.firstName.isNotEmpty ?? false)
              ? _user!.firstName[0].toUpperCase()
              : '?',
          style: const TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.lg,
        vertical: AppSizes.xs,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
        boxShadow: AppColors.softShadow,
      ),
      child: Column(children: children),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.md),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: AppColors.accent),
          ),
          const SizedBox(width: AppSizes.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textHint,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
