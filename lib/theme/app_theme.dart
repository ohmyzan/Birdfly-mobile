import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Menetapkan tema Material bersama agar tampilan dasar konsisten di semua fitur.
abstract final class AppTheme {
  static ThemeData get light => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
    scaffoldBackgroundColor: AppColors.surface,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    useMaterial3: true,
  );
}
