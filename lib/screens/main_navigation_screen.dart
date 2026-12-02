import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'catalog_screen.dart';
import 'home_screen.dart';
import 'identification_screen.dart';
import 'journal_screen.dart';
import 'profile_screen.dart';

/// Navigasi utama fitur Beranda, Katalog, Identifikasi, Jurnal, dan Profil BirdFly.
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  /// Mengarahkan pengguna ke tab tertentu dari aksi layar lain, misalnya ke Jurnal.
  static void switchToTab(int index) {
    _MainNavigationScreenState._instance?.setTab(index);
  }

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  static _MainNavigationScreenState? _instance;

  int _selectedIndex = 0;

  final GlobalKey<HomeScreenState> _homeKey = GlobalKey<HomeScreenState>();

  final GlobalKey<IdentificationScreenState> _identificationKey =
      GlobalKey<IdentificationScreenState>();

  final GlobalKey<JournalScreenState> _journalKey =
      GlobalKey<JournalScreenState>();

  final GlobalKey<ProfileScreenState> _profileKey =
      GlobalKey<ProfileScreenState>();

  @override
  void initState() {
    super.initState();
    _instance = this;
  }

  @override
  void dispose() {
    if (_instance == this) {
      _instance = null;
    }
    super.dispose();
  }

  /// Berpindah fitur, mengaktifkan atau menjeda kamera, dan menyegarkan data tab terkait.
  void setTab(int index) {
    final previousIndex = _selectedIndex;

    setState(() {
      _selectedIndex = index;
    });

    // Kelola siklus hidup kamera agar hemat baterai & langsung nyala saat tab Kamera dibuka
    if (index == 2) {
      _identificationKey.currentState?.activateCamera();
    } else if (previousIndex == 2) {
      _identificationKey.currentState?.pauseCamera();
    }

    if (index == 0) {
      _homeKey.currentState?.refreshRecentIdentifications();
    } else if (index == 3) {
      _journalKey.currentState?.refreshJournals();
    } else if (index == 4) {
      _profileKey.currentState?.loadProfileData();
    }
  }

  /// Tombol kamera tengah: membuka fitur Identifikasi atau mengambil/menganalisis foto.
  void _onCenterCameraButtonPressed() {
    if (_selectedIndex == 2) {
      // Jika sudah di layar kamera, tombol hijau tengah berfungsi sebagai Shutter / Proses Identifikasi
      _identificationKey.currentState?.handlePrimaryShutterAction();
    } else {
      // Jika dari tab lain, langsung buka tab kamera aktif
      setTab(2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(key: _homeKey),
      const CatalogScreen(),
      IdentificationScreen(key: _identificationKey),
      JournalScreen(key: _journalKey),
      ProfileScreen(key: _profileKey),
    ];

    final isCameraTab = _selectedIndex == 2;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8.0,
        color: AppColors.surface,
        elevation: 10,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(Icons.home_outlined, Icons.home, 'Beranda', 0),
            _buildNavItem(Icons.explore_outlined, Icons.explore, 'Katalog', 1),
            const SizedBox(width: 48),
            _buildNavItem(
              Icons.menu_book_outlined,
              Icons.menu_book,
              'Observasi',
              3,
            ),
            _buildNavItem(Icons.person_outline, Icons.person, 'Profil', 4),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _onCenterCameraButtonPressed,
        backgroundColor: AppColors.primary,
        elevation: 4,
        shape: CircleBorder(
          side: BorderSide(
            color: isCameraTab ? AppColors.surface : Colors.transparent,
            width: isCameraTab ? 3.0 : 0.0,
          ),
        ),
        child: Icon(
          isCameraTab ? Icons.camera : Icons.camera_alt,
          color: AppColors.surface,
          size: 30,
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }

  Widget _buildNavItem(
    IconData unselectedIcon,
    IconData selectedIcon,
    String label,
    int index,
  ) {
    final isSelected = _selectedIndex == index;

    return InkWell(
      onTap: () => setTab(index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isSelected ? selectedIcon : unselectedIcon,
            color: isSelected ? AppColors.primary : AppColors.grey500,
            size: 22,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected ? AppColors.primary : AppColors.grey500,
            ),
          ),
        ],
      ),
    );
  }
}
