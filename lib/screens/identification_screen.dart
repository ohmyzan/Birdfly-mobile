import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_colors.dart';
import '../services/identification_service.dart';
import '../widgets/cross_platform_image.dart';
import '../widgets/top_notification.dart';
import 'main_navigation_screen.dart';
import 'species_detail_screen.dart';

/// Fitur Identifikasi: mengambil foto lewat kamera atau galeri lalu meminta analisis AI.
class IdentificationScreen extends StatefulWidget {
  const IdentificationScreen({super.key});

  @override
  State<IdentificationScreen> createState() => IdentificationScreenState();
}

class IdentificationScreenState extends State<IdentificationScreen>
    with WidgetsBindingObserver {
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _isCameraInitialized = false;
  bool _isCameraBusy = false;
  bool _isFlashOn = false;
  String? _cameraError;

  XFile? _selectedXFile;
  bool _isLoading = false;

  final ImagePicker _picker = ImagePicker();
  final IdentificationService _identificationService = IdentificationService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeCamera(updateState: false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      _disposeCamera();
    } else if (state == AppLifecycleState.resumed && _selectedXFile == null) {
      activateCamera();
    }
  }

  /// Mengaktifkan kamera belakang ketika tab Identifikasi dibuka.
  Future<void> activateCamera() async {
    if (_selectedXFile != null) return;
    if (_cameraController != null && _cameraController!.value.isInitialized) {
      return;
    }

    setState(() {
      _cameraError = null;
      _isCameraInitialized = false;
    });

    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _cameraError = 'Perangkat kamera tidak ditemukan.';
        });
        return;
      }

      final backCamera = _cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );

      final controller = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      _cameraController = controller;
      await controller.initialize();

      if (!kIsWeb) {
        await controller.setFlashMode(FlashMode.off);
      }

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _isCameraInitialized = true;
        _isFlashOn = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cameraError =
            'Izin kamera belum diberikan atau kamera tidak tersedia di browser.';
      });
    }
  }

  Future<void> pauseCamera() async {
    await _disposeCamera();
  }

  Future<void> _disposeCamera({bool updateState = true}) async {
    final controller = _cameraController;
    _cameraController = null;
    if (updateState && mounted) {
      setState(() {
        _isCameraInitialized = false;
        _isFlashOn = false;
      });
    } else {
      _isCameraInitialized = false;
      _isFlashOn = false;
    }
    if (controller != null) {
      try {
        await controller.dispose();
      } catch (_) {}
    }
  }

  Future<void> handlePrimaryShutterAction() async {
    if (_isLoading) return;

    if (_selectedXFile != null) {
      await analyzeBird();
    } else {
      await capturePhoto();
    }
  }

  /// Tombol rana: mengambil foto agar pengguna dapat meninjau atau menganalisisnya.
  Future<void> capturePhoto() async {
    final controller = _cameraController;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isCameraBusy) {
      return;
    }

    setState(() => _isCameraBusy = true);

    try {
      final XFile photo = await controller.takePicture();
      if (_isFlashOn && !kIsWeb) {
        await controller.setFlashMode(FlashMode.off);
      }
      await _disposeCamera();

      if (!mounted) return;
      setState(() {
        _selectedXFile = photo;
        _isCameraBusy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCameraBusy = false);
      TopNotification.show(
        context,
        'Gagal mengambil gambar. Silakan coba lagi.',
        isError: true,
      );
    }
  }

  /// Tombol Galeri: memilih foto yang sudah ada sebagai masukan identifikasi.
  Future<void> pickFromGallery() async {
    if (_isLoading) return;

    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );

      if (!mounted || pickedFile == null) return;

      await _disposeCamera();
      setState(() {
        _selectedXFile = pickedFile;
      });
    } catch (e) {
      if (!mounted) return;
      TopNotification.show(context, 'Gagal membuka galeri: $e', isError: true);
    }
  }

  Future<void> _toggleFlash() async {
    if (kIsWeb) {
      TopNotification.show(context, 'Flash tidak didukung pada mode browser.');
      return;
    }
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    try {
      final nextState = !_isFlashOn;
      await controller.setFlashMode(
        nextState ? FlashMode.torch : FlashMode.off,
      );
      if (!mounted) return;
      setState(() => _isFlashOn = nextState);
    } catch (_) {}
  }

  Future<void> _retakePhoto() async {
    setState(() {
      _selectedXFile = null;
    });
    await activateCamera();
  }

  /// Tombol Analisis: mengirim foto ke layanan identifikasi lalu membuka halaman hasil.
  Future<void> analyzeBird() async {
    if (_selectedXFile == null || _isLoading) return;

    final XFile xFile = _selectedXFile!;

    setState(() {
      _isLoading = true;
    });

    try {
      final imageBytes = await xFile.readAsBytes();
      final resultData = await _identificationService.processIdentification(
        imageBytes,
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SpeciesDetailScreen.forIdentification(
            identificationData: resultData,
            imageBytes: imageBytes,
            imagePath: xFile.path,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      TopNotification.show(context, 'Identifikasi gagal: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = AppColors.primary;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.surface,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(color: primaryGreen),
                const SizedBox(height: 18),
                const Text(
                  'Menganalisis gambar dengan BirdFly AI...',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Mencocokkan taksonomi & status konservasi iNaturalist...',
                  style: TextStyle(color: AppColors.grey600, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    // MODE 2: PRATINJAU FOTO (Aman untuk Android/iOS maupun Chrome Web)
    if (_selectedXFile != null) {
      return Scaffold(
        backgroundColor: AppColors.black,
        appBar: AppBar(
          title: const Text(
            'Pratinjau Foto',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          backgroundColor: AppColors.black,
          foregroundColor: AppColors.surface,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Foto Ulang',
            onPressed: _retakePhoto,
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.white24),
                ),
                clipBehavior: Clip.antiAlias,
                child: CrossPlatformImage(
                  path: _selectedXFile!.path,
                  fit: BoxFit.contain,
                  width: double.infinity,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 48),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _retakePhoto,
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                      label: const Text('Foto Ulang'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.white54),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: analyzeBird,
                      icon: const Icon(Icons.auto_awesome, size: 20),
                      label: const Text(
                        'Identifikasi Sekarang',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryGreen,
                        foregroundColor: AppColors.surface,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // MODE 1: LIVE CAMERA VIEWFINDER
    return Scaffold(
      backgroundColor: AppColors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_isCameraInitialized && _cameraController != null)
            SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _cameraController!.value.previewSize?.height ?? 720,
                  height: _cameraController!.value.previewSize?.width ?? 1280,
                  child: CameraPreview(_cameraController!),
                ),
              ),
            )
          else if (_cameraError != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_outlined,
                      color: AppColors.white70,
                      size: 54,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _cameraError!,
                      style: const TextStyle(
                        color: AppColors.surface,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: pickFromGallery,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Pilih Foto dari Galeri'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryGreen,
                        foregroundColor: AppColors.surface,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            const Center(
              child: CircularProgressIndicator(color: AppColors.surface),
            ),

          if (_isCameraInitialized)
            IgnorePointer(
              child: Center(
                child: SizedBox(
                  width: 260,
                  height: 260,
                  child: CustomPaint(
                    painter: _ViewfinderCornerPainter(
                      color: AppColors.surface.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ),
            ),

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.black.withValues(alpha: 0.65),
                    Colors.transparent,
                  ],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Row(
                    children: [
                      _buildCircleActionButton(
                        icon: Icons.close_rounded,
                        onTap: () => MainNavigationScreen.switchToTab(0),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.black.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.white12),
                            ),
                            child: const Text(
                              'Arahkan Kamera ke Burung',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.surface,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _buildCircleActionButton(
                        icon: _isFlashOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        iconColor: _isFlashOn
                            ? AppColors.amber
                            : AppColors.surface,
                        onTap: _toggleFlash,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          Positioned(
            left: 20,
            right: 20,
            bottom: 44,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.white12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.touch_app_outlined,
                        color: AppColors.white70,
                        size: 14,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Ketuk tombol hijau untuk memotret',
                        style: TextStyle(
                          color: AppColors.surface,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    InkWell(
                      onTap: pickFromGallery,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.white24),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.photo_library_outlined,
                              color: AppColors.surface,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Galeri',
                              style: TextStyle(
                                color: AppColors.surface,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleActionButton({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = AppColors.surface,
  }) {
    return Material(
      color: AppColors.black.withValues(alpha: 0.5),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: iconColor, size: 22),
        ),
      ),
    );
  }
}

class _ViewfinderCornerPainter extends CustomPainter {
  final Color color;

  const _ViewfinderCornerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const cornerLen = 32.0;
    const radius = 20.0;

    final topLeft = Path()
      ..moveTo(0, cornerLen)
      ..lineTo(0, radius)
      ..quadraticBezierTo(0, 0, radius, 0)
      ..lineTo(cornerLen, 0);

    final topRight = Path()
      ..moveTo(size.width - cornerLen, 0)
      ..lineTo(size.width - radius, 0)
      ..quadraticBezierTo(size.width, 0, size.width, radius)
      ..lineTo(size.width, cornerLen);

    final bottomLeft = Path()
      ..moveTo(0, size.height - cornerLen)
      ..lineTo(0, size.height - radius)
      ..quadraticBezierTo(0, size.height, radius, size.height)
      ..lineTo(cornerLen, size.height);

    final bottomRight = Path()
      ..moveTo(size.width - cornerLen, size.height)
      ..lineTo(size.width - radius, size.height)
      ..quadraticBezierTo(
        size.width,
        size.height,
        size.width,
        size.height - radius,
      )
      ..lineTo(size.width, size.height - cornerLen);

    canvas.drawPath(topLeft, paint);
    canvas.drawPath(topRight, paint);
    canvas.drawPath(bottomLeft, paint);
    canvas.drawPath(bottomRight, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
