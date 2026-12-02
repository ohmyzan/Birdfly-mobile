import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Widget foto bersama untuk gambar katalog, hasil identifikasi, dan jurnal.
/// Memilih sumber jaringan/berkas sesuai platform dan menampilkan pengganti jika gagal.
class CrossPlatformImage extends StatelessWidget {
  final String path;
  final BoxFit fit;
  final Alignment alignment;
  final double? width;
  final double? height;
  final Widget? errorWidget;

  const CrossPlatformImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.width,
    this.height,
    this.errorWidget,
  });

  Widget _buildFallback() {
    return errorWidget ??
        Container(
          width: width,
          height: height,
          color: AppColors.grey200,
          child: const Icon(Icons.pets, color: AppColors.grey500),
        );
  }

  @override
  Widget build(BuildContext context) {
    if (path.trim().isEmpty) {
      return _buildFallback();
    }

    // Di Flutter Web (Chrome), path dari XFile/Blob URL wajib dirender memakai Image.network
    if (kIsWeb || path.startsWith('http') || path.startsWith('blob:')) {
      return Image.network(
        path,
        fit: fit,
        alignment: alignment,
        width: width,
        height: height,
        errorBuilder: (_, _, _) => _buildFallback(),
      );
    }

    // Di Android / iOS, gunakan Image.file
    final file = File(path);
    if (!file.existsSync()) {
      return _buildFallback();
    }

    return Image.file(
      file,
      fit: fit,
      alignment: alignment,
      width: width,
      height: height,
      errorBuilder: (_, _, _) => _buildFallback(),
    );
  }
}
