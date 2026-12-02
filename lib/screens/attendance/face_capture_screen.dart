import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../core/constants/app_colors.dart';

/// Status wajah pada frame kamera saat ini.
enum _FaceStatus {
  searching,
  none,
  outside,
  multiple,
  tooFar,
  notFacing,
  ready
}

/// Layar kamera absensi:
/// - selalu memakai kamera DEPAN
/// - notifikasi HIJAU "Wajah terdeteksi" bila tepat 1 wajah berada di dalam
///   oval, cukup dekat & menghadap kamera; selain itu notifikasi MERAH
/// - tombol foto hanya aktif saat wajah terdeteksi
/// - foto hasil jepretan diverifikasi ulang; bila tidak ada wajah, ditolak
class FaceCaptureScreen extends StatefulWidget {
  const FaceCaptureScreen({super.key});

  /// Buka kamera wajah. Mengembalikan foto bila berhasil, atau `null`
  /// bila kurir membatalkan.
  static Future<XFile?> open(BuildContext context) {
    return Navigator.of(context).push<XFile>(
      MaterialPageRoute(builder: (_) => const FaceCaptureScreen()),
    );
  }

  /// Posisi oval panduan wajah pada layar berukuran [size].
  static Rect ovalRect(Size size) {
    final w = size.width * 0.72;
    return Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.42),
      width: w,
      height: w * 1.3,
    );
  }

  @override
  State<FaceCaptureScreen> createState() => _FaceCaptureScreenState();
}

class _FaceCaptureScreenState extends State<FaceCaptureScreen>
    with WidgetsBindingObserver {
  // Lebar wajah minimal (relatif terhadap lebar gambar) agar dianggap cukup dekat
  static const double _minFaceWidthRatio = 0.25;
  // Toleransi sudut kepala (derajat) agar dianggap menghadap kamera
  static const double _maxHeadAngle = 20;
  // Jumlah frame berturut-turut dengan wajah valid sebelum dianggap terdeteksi
  static const int _stableFramesRequired = 3;
  // Ganti kandidat rotasi setelah sekian frame berturut-turut tanpa wajah
  static const int _emptyFramesPerRotation = 4;
  // Error deteksi berturut-turut sebelum deteksi live dianggap gagal
  static const int _maxDetectionErrors = 5;
  // Bila belum ada frame yang diproses setelah waktu ini → deteksi live gagal
  static const Duration _watchdogDelay = Duration(seconds: 5);

  static const _green = Color(0xFF16A34A);
  static const _red = Color(0xFFDC2626);

  CameraController? _controller;
  CameraDescription? _camera;
  String? _error;

  final FaceDetector _streamDetector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.15,
    ),
  );
  final FaceDetector _photoDetector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate,
      minFaceSize: 0.15,
    ),
  );

  bool _processing = false;
  bool _capturing = false;
  int _stableFrames = 0;
  _FaceStatus _status = _FaceStatus.searching;

  /// Ukuran layar kamera (untuk memetakan posisi wajah ke oval).
  Size? _viewSize;

  // Rotasi frame berbeda-beda antar HP (orientasi sensor kamera depan).
  // Dicoba bergiliran sampai wajah ditemukan, lalu dikunci.
  List<InputImageRotation> _rotationCandidates = const [];
  int _rotationIdx = 0;
  InputImageRotation? _lockedRotation;
  int _emptyFrames = 0;

  // Bila deteksi live tidak berjalan di HP ini, tombol foto tetap aktif dan
  // wajah dicek pada foto hasil jepretan (verifikasi foto tetap wajib).
  bool _liveFailed = false;
  int _framesDone = 0;
  int _detectionErrors = 0;
  Timer? _watchdog;

  bool get _canCapture =>
      !_capturing && (_status == _FaceStatus.ready || _liveFailed);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watchdog?.cancel();
    _disposeCamera();
    _streamDetector.close();
    _photoDetector.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (state == AppLifecycleState.inactive) {
      // Lepas kamera saat app ke background (bukan saat dialog izin muncul)
      if (c != null && c.value.isInitialized && !_capturing) _disposeCamera();
    } else if (state == AppLifecycleState.resumed) {
      if (_controller == null && _error == null) _initCamera();
    }
  }

  // ============ KAMERA ============
  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      final front = cameras
          .where((c) => c.lensDirection == CameraLensDirection.front)
          .toList();
      if (front.isEmpty) {
        setState(
            () => _error = 'Kamera depan tidak ditemukan di perangkat ini.');
        return;
      }
      _camera = front.first;
      _rotationCandidates = _buildRotationCandidates(_camera!);
      _rotationIdx = 0;
      _lockedRotation = null;

      final controller = CameraController(
        _camera!,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      _controller = controller;
      await controller.initialize();
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      if (!mounted) return;
      await controller.startImageStream(_onFrame);
      _startWatchdog();
      setState(() {
        _error = null;
        _status = _FaceStatus.searching;
        _stableFrames = 0;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.code == 'CameraAccessDenied'
          ? 'Izin kamera ditolak. Aktifkan izin kamera di pengaturan HP.'
          : 'Gagal membuka kamera: ${e.description ?? e.code}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Gagal membuka kamera: $e');
    }
  }

  /// Urutan rotasi yang dicoba: hasil hitungan standar dulu, lalu sisanya.
  List<InputImageRotation> _buildRotationCandidates(CameraDescription cam) {
    final degrees = <int>[cam.sensorOrientation % 360, 270, 90, 0, 180];
    final result = <InputImageRotation>[];
    for (final d in degrees) {
      final r = InputImageRotationValue.fromRawValue(d);
      if (r != null && !result.contains(r)) result.add(r);
    }
    return result;
  }

  void _startWatchdog() {
    _watchdog?.cancel();
    _framesDone = 0;
    _detectionErrors = 0;
    _watchdog = Timer(_watchdogDelay, () {
      if (!mounted || _framesDone > 0 || _liveFailed) return;
      debugPrint('[FaceCapture] tidak ada frame yang berhasil diproses');
      setState(() => _liveFailed = true);
    });
  }

  Future<void> _disposeCamera() async {
    _watchdog?.cancel();
    final c = _controller;
    _controller = null;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    await c.dispose();
  }

  // ============ DETEKSI WAJAH (LIVE) ============
  Future<void> _onFrame(CameraImage image) async {
    if (_processing || _capturing) return;
    _processing = true;
    try {
      final input = _toInputImage(image);
      if (input == null) return;
      final faces = await _streamDetector.processImage(input);
      if (!mounted || _capturing) return;
      _framesDone++;
      _detectionErrors = 0;

      final rotation = input.metadata!.rotation;
      if (faces.isNotEmpty) {
        if (_lockedRotation == null) {
          debugPrint('[FaceCapture] rotasi dikunci: $rotation');
        }
        _lockedRotation = rotation;
        _emptyFrames = 0;
      } else if (_lockedRotation == null) {
        _emptyFrames++;
        if (_emptyFrames % _emptyFramesPerRotation == 0 &&
            _rotationCandidates.isNotEmpty) {
          _rotationIdx = (_rotationIdx + 1) % _rotationCandidates.length;
        }
      }

      // Ukuran gambar dalam posisi tegak (sesuai koordinat hasil ML Kit)
      final sideways = rotation == InputImageRotation.rotation90deg ||
          rotation == InputImageRotation.rotation270deg;
      final upright = sideways
          ? Size(image.height.toDouble(), image.width.toDouble())
          : Size(image.width.toDouble(), image.height.toDouble());

      final status = _evaluate(faces, upright);
      _stableFrames = status == _FaceStatus.ready ? _stableFrames + 1 : 0;
      final shown =
          status == _FaceStatus.ready && _stableFrames < _stableFramesRequired
              ? _status // tunggu stabil, jangan berkedip
              : status;
      if (shown != _status) setState(() => _status = shown);
    } catch (e) {
      debugPrint('[FaceCapture] error deteksi: $e');
      _detectionErrors++;
      if (_detectionErrors >= _maxDetectionErrors && !_liveFailed && mounted) {
        setState(() => _liveFailed = true);
      }
    } finally {
      _processing = false;
    }
  }

  _FaceStatus _evaluate(List<Face> faces, Size upright) {
    if (faces.isEmpty) return _FaceStatus.none;
    if (faces.length > 1) return _FaceStatus.multiple;
    final face = faces.first;
    if (!_isInsideOval(face.boundingBox, upright)) return _FaceStatus.outside;
    if (face.boundingBox.width / upright.width < _minFaceWidthRatio) {
      return _FaceStatus.tooFar;
    }
    final y = face.headEulerAngleY ?? 0;
    final z = face.headEulerAngleZ ?? 0;
    if (y.abs() > _maxHeadAngle || z.abs() > _maxHeadAngle) {
      return _FaceStatus.notFacing;
    }
    return _FaceStatus.ready;
  }

  /// Apakah titik tengah wajah berada di dalam oval pada layar.
  /// Preview ditampilkan "cover" (memenuhi layar, sisi berlebih terpotong).
  bool _isInsideOval(Rect box, Size upright) {
    final view = _viewSize;
    if (view == null || upright.isEmpty) return true;
    final scale = (view.width / upright.width) > (view.height / upright.height)
        ? view.width / upright.width
        : view.height / upright.height;
    final dx = (view.width - upright.width * scale) / 2;
    final dy = (view.height - upright.height * scale) / 2;
    // Preview kamera depan dicerminkan
    final x = view.width - (box.center.dx * scale + dx);
    final y = box.center.dy * scale + dy;

    final oval = FaceCaptureScreen.ovalRect(view);
    final nx = (x - oval.center.dx) / (oval.width / 2);
    final ny = (y - oval.center.dy) / (oval.height / 2);
    return nx * nx + ny * ny <= 1;
  }

  InputImage? _toInputImage(CameraImage image) {
    if (_camera == null || _controller == null) return null;

    final InputImageRotation? rotation = _lockedRotation ??
        (_rotationCandidates.isEmpty
            ? null
            : _rotationCandidates[_rotationIdx % _rotationCandidates.length]);
    if (rotation == null) return null;

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null ||
        (Platform.isAndroid && format != InputImageFormat.nv21) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888)) {
      return null;
    }
    if (image.planes.length != 1) return null;
    final plane = image.planes.first;

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  // ============ AMBIL FOTO ============
  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !_canCapture) return;
    final liveConfirmed = _status == _FaceStatus.ready;
    setState(() => _capturing = true);

    XFile photo;
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      photo = await controller.takePicture();
    } catch (e) {
      debugPrint('[FaceCapture] gagal takePicture: $e');
      if (!mounted) return;
      _snack('Gagal mengambil foto. Silakan coba lagi.');
      await _resumeStream();
      return;
    }

    // Verifikasi ulang wajah pada foto asli
    int faceCount;
    try {
      faceCount = await _countFacesInPhoto(photo.path);
    } catch (e) {
      debugPrint('[FaceCapture] gagal verifikasi foto: $e');
      // Wajah sudah terdeteksi live saat difoto → foto tetap diterima
      faceCount = liveConfirmed ? 1 : -1;
    }
    if (!mounted) return;

    if (faceCount == 1) {
      Navigator.pop(context, photo);
      return;
    }
    _snack(faceCount == 0
        ? 'Wajah tidak terdeteksi pada foto. Silakan ulangi.'
        : faceCount > 1
            ? 'Terdeteksi lebih dari 1 wajah. Pastikan hanya Anda di foto.'
            : 'Gagal memeriksa wajah pada foto. Silakan ulangi.');
    await _resumeStream();
  }

  /// Hitung wajah pada file foto. Foto didekode di Dart lalu dikirim ke
  /// ML Kit sebagai NV21 (format yang sama dengan frame live), karena
  /// `InputImage.fromFilePath` gagal (NullPointerException) di build release.
  Future<int> _countFacesInPhoto(String path) async {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 480);
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final srcW = img.width;
    final rgba = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final w = img.width & ~1;
    final h = img.height & ~1;
    img.dispose();
    codec.dispose();
    if (rgba == null || w == 0 || h == 0) throw Exception('Foto kosong');

    final nv21 = await compute(
      rgbaToNv21,
      (rgba.buffer.asUint8List(), srcW, w, h),
    );

    // Orientasi file foto bisa berbeda antar HP → coba beberapa rotasi
    var best = 0;
    for (final rotation in const [
      InputImageRotation.rotation0deg,
      InputImageRotation.rotation270deg,
      InputImageRotation.rotation90deg,
      InputImageRotation.rotation180deg,
    ]) {
      final faces = await _photoDetector.processImage(InputImage.fromBytes(
        bytes: nv21,
        metadata: InputImageMetadata(
          size: Size(w.toDouble(), h.toDouble()),
          rotation: rotation,
          format: InputImageFormat.nv21,
          bytesPerRow: w,
        ),
      ));
      if (faces.isNotEmpty) {
        best = faces.length;
        break;
      }
    }
    return best;
  }

  Future<void> _resumeStream() async {
    final controller = _controller;
    if (controller == null || !mounted) return;
    _stableFrames = 0;
    setState(() {
      _capturing = false;
      _status = _FaceStatus.searching;
    });
    if (!controller.value.isStreamingImages) {
      await controller.startImageStream(_onFrame);
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ============ UI ============
  /// Notifikasi status: hijau = wajah terdeteksi, merah = tidak terdeteksi.
  ({String title, String? hint, Color color, IconData icon}) get _notif {
    if (_status == _FaceStatus.ready) {
      return (
        title: 'Wajah terdeteksi',
        hint: 'Silakan ambil foto',
        color: _green,
        icon: Icons.check_circle_rounded,
      );
    }
    if (_liveFailed) {
      return (
        title: 'Posisikan wajah di dalam oval',
        hint: 'Wajah akan dicek setelah foto diambil',
        color: const Color(0xCC111827),
        icon: Icons.face_rounded,
      );
    }
    if (_status == _FaceStatus.searching) {
      return (
        title: 'Mendeteksi wajah...',
        hint: null,
        color: const Color(0xCC111827),
        icon: Icons.center_focus_weak_rounded,
      );
    }
    final hint = switch (_status) {
      _FaceStatus.multiple => 'Hanya boleh 1 wajah',
      _FaceStatus.tooFar => 'Dekatkan wajah ke kamera',
      _FaceStatus.notFacing => 'Hadapkan wajah lurus ke kamera',
      _ => 'Posisikan wajah di dalam oval',
    };
    return (
      title: 'Wajah tidak terdeteksi',
      hint: hint,
      color: _red,
      icon: Icons.error_rounded,
    );
  }

  Color get _ovalColor => switch (_status) {
        _FaceStatus.ready => _green,
        _FaceStatus.searching => Colors.white,
        _ => _liveFailed ? Colors.white : _red,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: _error != null ? _buildError() : _buildCamera(),
    );
  }

  Widget _buildError() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.no_photography_rounded,
                size: 64, color: Colors.white70),
            const SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Kembali'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCamera() {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    final notif = _notif;

    return LayoutBuilder(builder: (context, constraints) {
      _viewSize = constraints.biggest;
      return Stack(
        fit: StackFit.expand,
        children: [
          if (ready)
            ClipRect(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  // previewSize dalam orientasi sensor (landscape)
                  width: controller.value.previewSize!.height,
                  height: controller.value.previewSize!.width,
                  child: CameraPreview(controller),
                ),
              ),
            )
          else
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),

          // Bingkai oval wajah
          if (ready)
            IgnorePointer(
              child: CustomPaint(
                painter: _OvalOverlayPainter(color: _ovalColor),
              ),
            ),

          // Tombol tutup + notifikasi status
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Material(
                    color: Colors.black38,
                    shape: const CircleBorder(),
                    child: IconButton(
                      icon:
                          const Icon(Icons.close_rounded, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (ready)
                    Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: notif.color,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: notif.color.withValues(alpha: 0.4),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(notif.icon, color: Colors.white, size: 22),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    notif.title,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (notif.hint != null)
                                    Text(
                                      notif.hint!,
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.9),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Tombol foto
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: GestureDetector(
                  onTap: _canCapture ? _capture : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 78,
                    height: 78,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _canCapture ? Colors.white : Colors.white38,
                        width: 4,
                      ),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _canCapture ? AppColors.accent : Colors.white24,
                      ),
                      child: _capturing
                          ? const Padding(
                              padding: EdgeInsets.all(20),
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 3,
                              ),
                            )
                          : Icon(
                              Icons.camera_alt_rounded,
                              color:
                                  _canCapture ? Colors.white : Colors.white54,
                              size: 30,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

/// RGBA → NV21 (Y penuh, lalu V/U berselang-seling setengah resolusi).
/// [srcW] = lebar baris sumber; [w]×[h] = ukuran keluaran (genap).
@visibleForTesting
Uint8List rgbaToNv21((Uint8List, int, int, int) args) {
  final (rgba, srcW, w, h) = args;
  final out = Uint8List(w * h + (w * h) ~/ 2);
  var yi = 0;
  var uvi = w * h;
  for (var y = 0; y < h; y++) {
    final row = y * srcW * 4;
    for (var x = 0; x < w; x++) {
      final p = row + x * 4;
      final r = rgba[p], g = rgba[p + 1], b = rgba[p + 2];
      out[yi++] = ((66 * r + 129 * g + 25 * b + 128) >> 8) + 16;
      if (y.isEven && x.isEven) {
        final v = ((112 * r - 94 * g - 18 * b + 128) >> 8) + 128;
        final u = ((-38 * r - 74 * g + 112 * b + 128) >> 8) + 128;
        out[uvi++] = v.clamp(0, 255);
        out[uvi++] = u.clamp(0, 255);
      }
    }
  }
  return out;
}

/// Menggelapkan area di luar oval dan menggambar garis oval berwarna status.
class _OvalOverlayPainter extends CustomPainter {
  final Color color;
  _OvalOverlayPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final oval = FaceCaptureScreen.ovalRect(size);
    final background = Path()..addRect(Offset.zero & size);
    final hole = Path()..addOval(oval);
    canvas.drawPath(
      Path.combine(PathOperation.difference, background, hole),
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );
    canvas.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_OvalOverlayPainter old) => old.color != color;
}
