import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../database/app_database.dart';
import '../services/favorite_service.dart';
import '../widgets/top_notification.dart';
import 'main_navigation_screen.dart';

/// Fitur Profil: mengelola identitas pengamat serta melihat statistik dan spesies favorit.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => ProfileScreenState();
}

class ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic> _profile = {
    'name': 'Pengguna BirdFly',
    'role': 'Pengamat Burung Pemula',
  };
  int _totalJournals = 0;

  @override
  void initState() {
    super.initState();
    FavoriteService.instance.init();
    loadProfileData();
  }

  /// Memperbarui nama/peran dan jumlah jurnal yang ditampilkan pada Profil.
  Future<void> loadProfileData() async {
    await FavoriteService.instance.init();
    final profile = await AppDatabase.instance.getProfile();
    final journals = await AppDatabase.instance.getAllJournals();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _totalJournals = journals.length;
    });
  }

  /// Aksi Edit Profil: membuka formulir nama dan peran, lalu menyimpan perubahannya.
  void _showEditProfileDialog() {
    final nameController = TextEditingController(
      text: _profile['name'] ?? 'Pengguna BirdFly',
    );
    final roleController = TextEditingController(
      text: _profile['role'] ?? 'Pengamat Burung Pemula',
    );

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Edit Profil',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: 'Nama Lengkap',
                prefixIcon: const Icon(Icons.person_outline_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: roleController,
              decoration: InputDecoration(
                labelText: 'Status / Peran',
                prefixIcon: const Icon(Icons.badge_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppColors.grey500),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final cleanName = nameController.text.trim().isEmpty
                  ? 'Pengguna BirdFly'
                  : nameController.text.trim();
              final cleanRole = roleController.text.trim().isEmpty
                  ? 'Pengamat Burung Pemula'
                  : roleController.text.trim();

              await AppDatabase.instance.updateProfile(
                cleanName,
                cleanRole,
                null,
              );
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              await loadProfileData();
              if (!mounted) return;
              TopNotification.show(context, 'Profil berhasil diperbarui!');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  /// Aksi Spesies Favorit: menampilkan daftar yang diperbarui saat data favorit berubah.
  void _showFavoritesBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) {
        return ValueListenableBuilder<List<FavoriteBird>>(
          valueListenable: FavoriteService.instance.favoritesNotifier,
          builder: (context, currentFavorites, _) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.grey300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Spesies Favorit Saya',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${currentFavorites.length} Spesies',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (currentFavorites.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Text(
                          'Belum ada spesies favorit. Ketuk ikon hati pada Katalog Burung untuk menyimpannya.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.grey600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: currentFavorites.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = currentFavorites[index];
                          return Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.softSurface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: item.imageUrl != null
                                        ? Image.network(
                                            item.imageUrl!,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) =>
                                                Container(
                                                  color: AppColors.grey200,
                                                  child: const Icon(
                                                    Icons.pets,
                                                    color: AppColors.grey500,
                                                  ),
                                                ),
                                          )
                                        : Container(
                                            color: AppColors.grey200,
                                            child: const Icon(
                                              Icons.pets,
                                              color: AppColors.grey500,
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.commonName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14.5,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        item.scientificName,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontStyle: FontStyle.italic,
                                          color: AppColors.grey600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.favorite_rounded,
                                    color: AppColors.danger,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    FavoriteService.instance.removeFavorite(
                                      item.scientificName,
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showAboutAppSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.grey300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Tentang BirdFly',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'BirdFly adalah aplikasi identifikasi spesies burung berbasis kecerdasan buatan (Gemini AI) yang terintegrasi dengan katalog taksonomi iNaturalist serta jurnal pengamatan lapangan offline.',
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.grey700,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            _buildInfoRow('Versi Aplikasi', '1.0.0'),
            const Divider(height: 18),
            _buildInfoRow('Penyimpanan Jurnal', 'SQLite Lokal (Offline-First)'),
            const Divider(height: 18),
            _buildInfoRow('Sumber Taksonomi', 'iNaturalist API v1'),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: AppColors.grey600)),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = AppColors.primary;
    const softCardBg = AppColors.softSurface;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'Profil',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 22,
            color: AppColors.textPrimary,
          ),
        ),
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: loadProfileData,
        color: primaryGreen,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 105),
          child: ValueListenableBuilder<List<FavoriteBird>>(
            valueListenable: FavoriteService.instance.favoritesNotifier,
            builder: (context, favorites, _) {
              final favoritesCount = favorites.length;

              return Column(
                children: [
                  // 1. HEADER PROFIL PENGGUNA
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: primaryGreen.withValues(alpha: 0.2),
                        width: 2,
                      ),
                    ),
                    child: const CircleAvatar(
                      radius: 44,
                      backgroundColor: primaryGreen,
                      child: Icon(
                        Icons.person_rounded,
                        size: 52,
                        color: AppColors.surface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _profile['name'] ?? 'Pengguna BirdFly',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _profile['role'] ?? 'Pengamat Burung Pemula',
                    style: TextStyle(fontSize: 13.5, color: AppColors.grey600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: _showEditProfileDialog,
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: primaryGreen,
                    ),
                    label: const Text(
                      'Edit Profil',
                      style: TextStyle(
                        color: primaryGreen,
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      backgroundColor: softCardBg,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),

                  const SizedBox(height: 26),

                  // 2. RINGKASAN AKTIVITAS (2 KARTU DINAMIS)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Aktivitas Saya',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildCleanStatCard(
                          icon: Icons.center_focus_strong_outlined,
                          count: '$_totalJournals',
                          label: 'Identifikasi Sukses',
                          onTap: () => MainNavigationScreen.switchToTab(3),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildCleanStatCard(
                          icon: Icons.favorite_border_rounded,
                          count: '$favoritesCount',
                          label: 'Spesies Favorit',
                          onTap: _showFavoritesBottomSheet,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // 3. MENU VERTIKAL FUNGSIONAL (SEMUA DAPAT DIAKSES)
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.grey200),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        _buildMenuItem(
                          icon: Icons.favorite_border_rounded,
                          title: 'Spesies Favorit Saya',
                          subtitle: '$favoritesCount spesies burung tersimpan',
                          onTap: _showFavoritesBottomSheet,
                        ),
                        Divider(height: 1, color: AppColors.grey200),
                        _buildMenuItem(
                          icon: Icons.menu_book_outlined,
                          title: 'Riwayat Observasi',
                          subtitle:
                              '$_totalJournals catatan identifikasi lapangan',
                          onTap: () => MainNavigationScreen.switchToTab(3),
                        ),
                        Divider(height: 1, color: AppColors.grey200),
                        _buildMenuItem(
                          icon: Icons.info_outline_rounded,
                          title: 'Tentang BirdFly',
                          subtitle: 'Informasi aplikasi & sumber data (v1.0.0)',
                          onTap: _showAboutAppSheet,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCleanStatCard({
    required IconData icon,
    required String count,
    required String label,
    required VoidCallback onTap,
  }) {
    const primaryGreen = AppColors.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        decoration: BoxDecoration(
          color: AppColors.softSurface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: primaryGreen, size: 24),
            const SizedBox(height: 10),
            Text(
              count,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontSize: 12, color: AppColors.grey600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.softSurface,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12.5, color: AppColors.grey600),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.grey500,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
