import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../core/constants/app_colors.dart';

/// Status wajah pada frame kamera saat ini.
enum _FaceStatus { searching, none, multiple, tooFar, notFacing, ready }

/// Layar kamera absensi:
/// - selalu memakai kamera DEPAN (tidak bisa diganti ke kamera belakang)
/// - tombol foto hanya aktif bila tepat 1 wajah terdeteksi, cukup dekat,
///   dan menghadap kamera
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

  @override
  State<FaceCaptureScreen> createState() => _FaceCaptureScreenState();
}

class _FaceCaptureScreenState extends State<FaceCaptureScreen>
    with WidgetsBindingObserver {
  // Lebar wajah minimal (relatif terhadap lebar gambar) agar dianggap cukup dekat
  static const double _minFaceWidthRatio = 0.25;
  // Toleransi sudut kepala (derajat) agar dianggap menghadap kamera
  static const double _maxHeadAngle = 20;
  // Jumlah frame berturut-turut dengan wajah valid sebelum tombol aktif
  static const int _stableFramesRequired = 3;
  // Ganti kandidat rotasi setelah sekian frame berturut-turut tanpa wajah
  static const int _emptyFramesPerRotation = 4;
  // Error deteksi berturut-turut sebelum deteksi live dianggap gagal
  static const int _maxDetectionErrors = 5;
  // Bila belum ada frame yang diproses setelah waktu ini → deteksi live gagal
  static const Duration _watchdogDelay = Duration(seconds: 5);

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
    final degrees = <int>[
      Platform.isIOS ? cam.sensorOrientation : cam.sensorOrientation % 360,
      270,
      90,
      0,
      180,
    ];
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
      if (_framesDone == 1) {
        debugPrint('[FaceCapture] frame ${image.width}x${image.height} '
            'format=${image.format.raw} planes=${image.planes.length} '
            'rotation=$rotation');
      }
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
      final uprightWidth = (rotation == InputImageRotation.rotation90deg ||
              rotation == InputImageRotation.rotation270deg)
          ? image.height.toDouble()
          : image.width.toDouble();

      final status = _evaluate(faces, uprightWidth);
      _stableFrames = status == _FaceStatus.ready ? _stableFrames + 1 : 0;
      final shown =
          status == _FaceStatus.ready && _stableFrames < _stableFramesRequired
              ? _FaceStatus.searching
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

  _FaceStatus _evaluate(List<Face> faces, double imageWidth) {
    if (faces.isEmpty) return _FaceStatus.none;
    if (faces.length > 1) return _FaceStatus.multiple;
    final face = faces.first;
    if (face.boundingBox.width / imageWidth < _minFaceWidthRatio) {
      return _FaceStatus.tooFar;
    }
    final y = face.headEulerAngleY ?? 0;
    final z = face.headEulerAngleZ ?? 0;
    if (y.abs() > _maxHeadAngle || z.abs() > _maxHeadAngle) {
      return _FaceStatus.notFacing;
    }
    return _FaceStatus.ready;
  }

  InputImage? _toInputImage(CameraImage image) {
    final camera = _camera;
    final controller = _controller;
    if (camera == null || controller == null) return null;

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
    setState(() => _capturing = true);

    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      final photo = await controller.takePicture();

      // Verifikasi ulang pada foto asli (mode akurat)
      final faces = await _photoDetector
          .processImage(InputImage.fromFilePath(photo.path));
      if (!mounted) return;

      if (faces.length == 1) {
        Navigator.pop(context, photo);
        return;
      }

      _snack(faces.isEmpty
          ? 'Wajah tidak terdeteksi pada foto. Silakan ulangi.'
          : 'Terdeteksi lebih dari 1 wajah. Pastikan hanya Anda di foto.');
      await _resumeStream();
    } catch (e) {
      if (!mounted) return;
      _snack('Gagal mengambil foto: $e');
      await _resumeStream();
    }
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
  ({String text, Color color, IconData icon}) get _statusInfo {
    if (_liveFailed && _status != _FaceStatus.ready) {
      return (
        text: 'Posisikan wajah di dalam oval, lalu ambil foto. '
            'Wajah akan dicek setelah foto diambil.',
        color: Colors.white,
        icon: Icons.face_rounded,
      );
    }
    switch (_status) {
      case _FaceStatus.searching:
        return (
          text: 'Mendeteksi wajah...',
          color: Colors.white,
          icon: Icons.center_focus_weak_rounded,
        );
      case _FaceStatus.none:
        return (
          text: 'Wajah tidak terdeteksi',
          color: const Color(0xFFFF8A80),
          icon: Icons.face_retouching_off_rounded,
        );
      case _FaceStatus.multiple:
        return (
          text: 'Hanya boleh 1 wajah',
          color: const Color(0xFFFF8A80),
          icon: Icons.groups_rounded,
        );
      case _FaceStatus.tooFar:
        return (
          text: 'Dekatkan wajah ke kamera',
          color: AppColors.brandYellow,
          icon: Icons.zoom_in_rounded,
        );
      case _FaceStatus.notFacing:
        return (
          text: 'Hadapkan wajah lurus ke kamera',
          color: AppColors.brandYellow,
          icon: Icons.face_rounded,
        );
      case _FaceStatus.ready:
        return (
          text: 'Wajah terdeteksi, silakan ambil foto',
          color: const Color(0xFF69F0AE),
          icon: Icons.verified_rounded,
        );
    }
  }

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
    final info = _statusInfo;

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
              painter: _OvalOverlayPainter(color: info.color),
            ),
          ),

        // Top bar
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                Material(
                  color: Colors.black38,
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Foto Absensi',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black38,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.camera_front_rounded,
                          size: 14, color: Colors.white),
                      SizedBox(width: 4),
                      Text('Kamera depan',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Status + tombol
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: info.color, width: 1.4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(info.icon, color: info.color, size: 18),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            info.text,
                            style: TextStyle(
                              color: info.color,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  GestureDetector(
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
                          color:
                              _canCapture ? AppColors.accent : Colors.white24,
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
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Menggelapkan area di luar oval dan menggambar garis oval berwarna status.
class _OvalOverlayPainter extends CustomPainter {
  final Color color;
  _OvalOverlayPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final ovalWidth = size.width * 0.72;
    final ovalHeight = ovalWidth * 1.3;
    final oval = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.42),
      width: ovalWidth,
      height: ovalHeight,
    );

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
        ..strokeWidth = 3
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_OvalOverlayPainter old) => old.color != color;
}
