import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' show Position;
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/image_stamp.dart';
import '../../core/utils/location_helper.dart';
import '../../core/constants/app_colors.dart';
import '../../widgets/yellow_header.dart';
import '../../widgets/loading_state.dart';
import 'face_capture_screen.dart';

/// Jenis foto di menu Absensi.
enum AttendanceKind {
  /// Absen harian: selfie kamera depan + deteksi wajah.
  attendance(
    apiType: 'ATTENDANCE',
    title: 'Absensi Kurir',
    subtitle: 'Foto selfie + lokasi GPS',
    stampLabel: 'ABSENSI KURIR',
    noun: 'Absensi',
    emptyTitle: 'Anda Belum Absen Hari Ini',
    emptyText: 'Pastikan Anda berada di lokasi yang benar.\nSistem akan '
        'membuka kamera depan untuk mengambil foto beserta waktu & titik '
        'koordinat GPS Anda.',
    cameraHint: 'Kamera depan',
    cameraIcon: Icons.camera_front_rounded,
    actionText: 'Buka Kamera & Absen',
    retryText: 'Absen Ulang',
    icon: Icons.how_to_reg_rounded,
  ),

  /// Foto box: foto produk/box yang dibawa, kamera belakang biasa.
  photoBox(
    apiType: 'PHOTO_BOX',
    title: 'Foto Box',
    subtitle: 'Foto box produk + lokasi GPS',
    stampLabel: 'FOTO BOX',
    noun: 'Foto Box',
    emptyTitle: 'Belum Foto Box Hari Ini',
    emptyText: 'Siapkan box produk yang akan dibawa.\nSistem akan membuka '
        'kamera untuk memotret box beserta waktu & titik koordinat GPS Anda.',
    cameraHint: 'Kamera belakang',
    cameraIcon: Icons.photo_camera_back_rounded,
    actionText: 'Buka Kamera & Foto Box',
    retryText: 'Foto Ulang',
    icon: Icons.inventory_2_rounded,
  );

  const AttendanceKind({
    required this.apiType,
    required this.title,
    required this.subtitle,
    required this.stampLabel,
    required this.noun,
    required this.emptyTitle,
    required this.emptyText,
    required this.cameraHint,
    required this.cameraIcon,
    required this.actionText,
    required this.retryText,
    required this.icon,
  });

  final String apiType;
  final String title;
  final String subtitle;
  final String stampLabel;
  final String noun;
  final String emptyTitle;
  final String emptyText;
  final String cameraHint;
  final IconData cameraIcon;
  final String actionText;
  final String retryText;
  final IconData icon;

  String get todayPath => '/api/mobile/attendance/today?type=$apiType';
}

class AttendanceScreen extends StatefulWidget {
  final AttendanceKind kind;

  const AttendanceScreen({super.key, this.kind = AttendanceKind.attendance});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  bool _loading = true;
  bool _isSubmitting = false;
  Map<String, dynamic>? _todayAttendance;

  @override
  void initState() {
    super.initState();
    _fetchAttendance();
  }

  // ✅ Ambil data absensi hari ini
  Future<void> _fetchAttendance() async {
    try {
      final res = await ApiClient.get(widget.kind.todayPath);
      if (!mounted) return;
      if (res['success'] == true && res['data'] != null) {
        setState(() => _todayAttendance = res['data']);
      } else {
        setState(() => _todayAttendance = null);
      }
    } catch (e) {
      debugPrint('Belum absen atau gagal cek status: $e');
      if (mounted) setState(() => _todayAttendance = null);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Ambil foto: absensi = kamera depan + deteksi wajah,
  /// foto box = kamera belakang biasa.
  Future<XFile?> _capture() {
    if (widget.kind == AttendanceKind.attendance) {
      return FaceCaptureScreen.open(context);
    }
    return ImagePicker().pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
      imageQuality: 70,
      maxWidth: 1280,
      maxHeight: 1280,
    );
  }

  // ✅ Logika Absen / Foto Box
  Future<void> _doAttendance() async {
    setState(() => _isSubmitting = true);
    try {
      await LocationHelper.ensurePermission();
      // Cari posisi bersamaan dengan kurir memotret
      final positionFuture = LocationHelper.current()
          .then<Object>((p) => p, onError: (Object e) => e);
      if (!mounted) return;

      final XFile? picked = await _capture();
      if (picked == null) {
        if (mounted) setState(() => _isSubmitting = false);
        return;
      }

      final located = await positionFuture;
      if (located is! Position) throw located;
      final pos = located;

      final raw = await picked.readAsBytes();
      final stamped = await ImageStamp.addTimestamp(
        raw,
        label: widget.kind.stampLabel,
        locationText: LocationHelper.stampText(pos),
      );

      final b64 = base64Encode(stamped);

      // ✅ FIX WARNING: Tangkap response dari API
      final postRes = await ApiClient.post(
        '/api/mobile/attendance',
        body: {
          'photo': b64,
          'latitude': pos.latitude,
          'longitude': pos.longitude,
          'type': widget.kind.apiType,
        },
      );

      if (!mounted) return;

      // ✅ FIX WARNING: Cek apakah response sukses
      if (postRes['success'] == true) {
        // Refresh data setelah absen sukses
        _fetchAttendance();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text('${widget.kind.noun} terkirim, menunggu persetujuan'),
              backgroundColor: Colors.green),
        );
      } else {
        throw Exception(postRes['error'] ?? 'Gagal mengirim absensi ke server');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('Gagal: ${e.toString().replaceFirst('Exception: ', '')}')));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // Helper format tanggal
  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr).toLocal();
      const days = [
        'Senin',
        'Selasa',
        'Rabu',
        'Kamis',
        'Jumat',
        'Sabtu',
        'Minggu'
      ];
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'Mei',
        'Jun',
        'Jul',
        'Agu',
        'Sep',
        'Okt',
        'Nov',
        'Des'
      ];

      final dayName = days[date.weekday - 1];
      final monthName = months[date.month - 1];
      final time =
          "${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";

      return '$dayName, ${date.day} $monthName ${date.year} • $time';
    } catch (e) {
      return dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          YellowHeader(
            title: widget.kind.title,
            subtitle: widget.kind.subtitle,
          ),
          Expanded(
            child: _loading
                ? const LoadingState()
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSizes.lg),
                    child: _todayAttendance != null
                        ? _buildAttendanceDetail()
                        : _buildBelumAbsen(),
                  ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // UI: JIKA SUDAH ABSEN (FOTO & TANGGAL)
  // ==========================================
  Widget _buildAttendanceDetail() {
    final status = _todayAttendance!['status'];
    final photoBase64 = _todayAttendance!['photo'];
    final dateStr = _todayAttendance!['date'];

    Color statusColor;
    String statusText;
    IconData statusIcon;

    if (status == 'APPROVED') {
      statusColor = AppColors.success;
      statusText = 'Disetujui';
      statusIcon = Icons.check_circle_rounded;
    } else if (status == 'REJECTED') {
      statusColor = AppColors.danger;
      statusText = 'Ditolak';
      statusIcon = Icons.cancel_rounded;
    } else {
      statusColor = const Color(0xFFF57C00);
      statusText = 'Menunggu Persetujuan';
      statusIcon = Icons.hourglass_top_rounded;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Kartu Status
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSizes.lg),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
            boxShadow: AppColors.softShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(statusIcon, color: statusColor, size: 30),
              ),
              const SizedBox(width: AppSizes.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status ${widget.kind.noun} Hari Ini',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textHint,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(statusText,
                        style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
                            color: statusColor)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.schedule_rounded,
                            size: 13, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(_formatDate(dateStr),
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSizes.xl),
        Row(
          children: [
            Container(
              width: 4,
              height: 16,
              decoration: BoxDecoration(
                gradient: AppColors.accentGradient,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 8),
            Text('Bukti Foto ${widget.kind.noun}',
                style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.textPrimary)),
          ],
        ),
        const SizedBox(height: AppSizes.md),

        // Foto
        if (photoBase64 != null && photoBase64.toString().isNotEmpty)
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
              boxShadow: AppColors.softShadow,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSizes.radiusXl - 2),
              child: Image.memory(
                base64Decode(photoBase64),
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 40),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppSizes.radiusXl + 2),
              boxShadow: AppColors.softShadow,
            ),
            child: const Column(
              children: [
                Icon(Icons.image_not_supported_rounded,
                    size: 40, color: AppColors.textHint),
                SizedBox(height: 8),
                Text('Foto tidak tersedia',
                    style: TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          ),

        // Tombol Absen Ulang (Jika Ditolak)
        if (status == 'REJECTED') ...[
          const SizedBox(height: AppSizes.xl),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isSubmitting ? null : _doAttendance,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.refresh_rounded),
              label:
                  Text(_isSubmitting ? 'Memproses...' : widget.kind.retryText),
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  padding: const EdgeInsets.symmetric(vertical: 16)),
            ),
          ),
        ],
      ],
    );
  }

  // ==========================================
  // UI: JIKA BELUM ABSEN
  // ==========================================
  Widget _buildBelumAbsen() {
    return Container(
      padding: const EdgeInsets.all(AppSizes.xl),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: AppColors.softShadow,
      ),
      child: Column(
        children: [
          const SizedBox(height: AppSizes.sm),
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  AppColors.brandYellow.withValues(alpha: 0.25),
                  AppColors.accent.withValues(alpha: 0.15),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  gradient: AppColors.brandGradient,
                  shape: BoxShape.circle,
                  boxShadow: AppColors.glow(AppColors.brandAmber),
                ),
                child: Icon(widget.kind.icon, size: 42, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: AppSizes.xl),
          Text(
            widget.kind.emptyTitle,
            style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            widget.kind.emptyText,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 13, color: AppColors.textSecondary, height: 1.5),
          ),
          const SizedBox(height: AppSizes.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _hintChip(widget.kind.cameraIcon, widget.kind.cameraHint),
              const SizedBox(width: 8),
              _hintChip(Icons.my_location_rounded, 'Lokasi GPS'),
            ],
          ),
          const SizedBox(height: AppSizes.xl),
          SizedBox(
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                boxShadow:
                    _isSubmitting ? null : AppColors.glow(AppColors.accent),
              ),
              child: FilledButton.icon(
                onPressed: _isSubmitting ? null : _doAttendance,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.camera_alt_rounded),
                label: Text(
                    _isSubmitting ? 'Memproses...' : widget.kind.actionText),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hintChip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: const Color(0xFFE65100)),
            const SizedBox(width: 4),
            Text(text,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFE65100))),
          ],
        ),
      );
}
