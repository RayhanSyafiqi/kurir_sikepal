import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/network/api_client.dart';
import '../../widgets/yellow_header.dart';
import 'attendance_screen.dart';

/// Menu Absensi: pilih Absen (selfie) atau Foto Box. Keduanya perlu
/// disetujui admin; status hari ini tampil di masing-masing kartu.
class AttendanceMenuScreen extends StatefulWidget {
  const AttendanceMenuScreen({super.key});

  @override
  State<AttendanceMenuScreen> createState() => _AttendanceMenuScreenState();
}

class _AttendanceMenuScreenState extends State<AttendanceMenuScreen> {
  bool _loading = true;
  final _status = <AttendanceKind, String?>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String?> _statusOf(AttendanceKind kind) async {
    try {
      final res = await ApiClient.get(kind.todayPath);
      final data = res['data'];
      return data is Map ? data['status']?.toString() : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait(AttendanceKind.values.map(_statusOf));
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < AttendanceKind.values.length; i++) {
        _status[AttendanceKind.values[i]] = results[i];
      }
      _loading = false;
    });
  }

  Future<void> _open(AttendanceKind kind) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AttendanceScreen(kind: kind)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const YellowHeader(
            title: 'Absensi',
            subtitle: 'Pilih absen atau foto box',
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(AppSizes.lg),
                children: [
                  _MenuCard(
                    kind: AttendanceKind.attendance,
                    color: const Color(0xFF2E7D32),
                    description: 'Selfie kamera depan untuk mencatat kehadiran',
                    status: _status[AttendanceKind.attendance],
                    loading: _loading,
                    onTap: () => _open(AttendanceKind.attendance),
                  ),
                  const SizedBox(height: AppSizes.md),
                  _MenuCard(
                    kind: AttendanceKind.photoBox,
                    color: const Color(0xFFF57C00),
                    description: 'Foto box produk yang dibawa dengan kamera '
                        'belakang',
                    status: _status[AttendanceKind.photoBox],
                    loading: _loading,
                    onTap: () => _open(AttendanceKind.photoBox),
                  ),
                  const SizedBox(height: AppSizes.lg),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 14, color: AppColors.textHint),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Waktu (WIB) & titik lokasi tercetak otomatis di foto.\n'
                          'Semua foto diperiksa dan disetujui admin.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final AttendanceKind kind;
  final Color color;
  final String description;
  final String? status;
  final bool loading;
  final VoidCallback onTap;

  const _MenuCard({
    required this.kind,
    required this.color,
    required this.description,
    required this.status,
    required this.loading,
    required this.onTap,
  });

  ({String text, Color color, IconData icon}) get _badge {
    switch (status) {
      case 'APPROVED':
        return (
          text: 'Disetujui',
          color: AppColors.success,
          icon: Icons.check_circle_rounded
        );
      case 'REJECTED':
        return (
          text: 'Ditolak — ulangi',
          color: AppColors.danger,
          icon: Icons.cancel_rounded
        );
      case 'PENDING':
        return (
          text: 'Menunggu persetujuan',
          color: const Color(0xFFF57C00),
          icon: Icons.hourglass_top_rounded
        );
      default:
        return (
          text: 'Belum hari ini',
          color: AppColors.textHint,
          icon: Icons.radio_button_unchecked_rounded
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _badge;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
        child: Container(
          padding: const EdgeInsets.all(AppSizes.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
            boxShadow: AppColors.softShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(kind.icon, color: color, size: 32),
              ),
              const SizedBox(width: AppSizes.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kind.noun.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    if (loading)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: b.color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(b.icon, size: 13, color: b.color),
                            const SizedBox(width: 4),
                            Text(
                              b.text,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: b.color,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.textHint),
            ],
          ),
        ),
      ),
    );
  }
}
