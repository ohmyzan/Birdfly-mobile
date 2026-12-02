import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'screens/main_navigation_screen.dart';
import 'theme/app_theme.dart';

void main() async {
  // Titik awal aplikasi: siapkan plugin Flutter sebelum memuat konfigurasi.
  WidgetsFlutterBinding.ensureInitialized();
  // Memuat kunci API Gemini yang digunakan fitur identifikasi dan detail spesies.
  await dotenv.load(fileName: ".env");
  runApp(const BirdFlyApp());
}

class BirdFlyApp extends StatelessWidget {
  const BirdFlyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Menetapkan tema bersama dan membuka navigasi untuk seluruh fitur aplikasi.
    return MaterialApp(
      title: 'BirdFly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const MainNavigationScreen(),
    );
  }
}
