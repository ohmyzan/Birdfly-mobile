import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../database/app_database.dart';
import '../models/bird_species.dart';
import '../models/observation_journal.dart';
import '../services/inaturalist_service.dart';
import '../widgets/cross_platform_image.dart';
import '../widgets/top_notification.dart';
import 'journal_detail_screen.dart';
import 'main_navigation_screen.dart';
import 'species_detail_screen.dart';

/// Fitur Beranda: akses ke identifikasi, ringkasan jurnal terbaru, dan jelajah spesies.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  final INaturalistService _iNaturalistService = INaturalistService();

  List<BirdSpecies> _exploreBirds = [];
  List<ObservationJournal> _recentIdentifications = [];
  String? _heroImageUrl;
  bool _isLoadingExplore = true;
  bool _isLoadingJournals = true;

  @override
  void initState() {
    super.initState();
    loadHomeData();
  }

  /// Fungsi publik agar dapat dipanggil otomatis dari MainNavigationScreen
  /// Menyegarkan dua bagian Beranda: rekomendasi spesies dan hasil identifikasi tersimpan.
  Future<void> loadHomeData() async {
    await Future.wait([_loadExploreBirds(), refreshRecentIdentifications()]);
  }

  /// Mengisi bagian Jelajah di Beranda dengan spesies dari katalog iNaturalist.
  Future<void> _loadExploreBirds() async {
    if (mounted) setState(() => _isLoadingExplore = true);

    final birds = await _iNaturalistService.fetchBirdCatalog(page: 1);
    if (!mounted) return;

    setState(() {
      if (birds.isNotEmpty) {
        _heroImageUrl = birds.first.imageUrl;
        _exploreBirds = birds.length > 1
            ? birds.skip(1).take(6).toList()
            : birds.take(6).toList();
      } else {
        _exploreBirds = [];
      }
      _isLoadingExplore = false;
    });
  }

  /// Mengisi bagian Hasil Identifikasi Saya dari jurnal lokal terbaru.
  Future<void> refreshRecentIdentifications() async {
    if (mounted) setState(() => _isLoadingJournals = true);

    final journals = await AppDatabase.instance.getAllJournals();
    if (!mounted) return;

    setState(() {
      _recentIdentifications = journals.take(6).toList();
      _isLoadingJournals = false;
    });
  }

  void _openSpeciesDetail(BirdSpecies bird) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SpeciesDetailScreen(species: bird),
      ),
    );
  }

  Future<void> _openJournalDetail(ObservationJournal journal) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => JournalDetailScreen(journal: journal),
      ),
    );
    refreshRecentIdentifications();
  }

  String _formatShortDate(String rawDate) {
    try {
      final parsed = DateTime.parse(rawDate.trim());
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
        'Des',
      ];
      final day = parsed.day.toString().padLeft(2, '0');
      final month = months[parsed.month - 1];
      final hour = parsed.hour.toString().padLeft(2, '0');
      final minute = parsed.minute.toString().padLeft(2, '0');
      return '$day $month • $hour:$minute';
    } catch (_) {
      return rawDate;
    }
  }

  String _extractShortCode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'LC';
    final upper = raw.toUpperCase();
    for (final code in ['CR', 'EN', 'VU', 'NT', 'LC']) {
      if (upper.contains(code)) return code;
    }
    return 'LC';
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = AppColors.primary;
    const softCardBg = AppColors.softSurface;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'BirdFly',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 22,
            color: primaryGreen,
          ),
        ),
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: IconButton(
              onPressed: () {
                TopNotification.show(
                  context,
                  'Belum ada notifikasi baru hari ini.',
                );
              },
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(
                    Icons.notifications_none_rounded,
                    color: AppColors.textPrimary,
                    size: 26,
                  ),
                  Positioned(
                    top: 2,
                    right: 3,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.danger,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadHomeData,
        color: primaryGreen,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. HERO CARD: KENALI BURUNG DI SEKITARMU
              _buildHeroCard(primaryGreen, softCardBg),
              const SizedBox(height: 24),

              // 2. SECTION: HASIL IDENTIFIKASI SAYA (Terhubung langsung dengan SQLite)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.auto_awesome, color: primaryGreen, size: 20),
                      SizedBox(width: 6),
                      Text(
                        'Hasil Identifikasi Saya',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  if (_recentIdentifications.isNotEmpty)
                    InkWell(
                      onTap: () => MainNavigationScreen.switchToTab(3),
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Semua',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: primaryGreen,
                              ),
                            ),
                            SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: primaryGreen,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              if (_isLoadingJournals)
                const SizedBox(
                  height: 160,
                  child: Center(
                    child: CircularProgressIndicator(color: primaryGreen),
                  ),
                )
              else if (_recentIdentifications.isEmpty)
                _buildEmptyIdentificationCard(primaryGreen, softCardBg)
              else
                SizedBox(
                  height: 245,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _recentIdentifications.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      return _buildIdentificationCard(
                        _recentIdentifications[index],
                        primaryGreen,
                        softCardBg,
                      );
                    },
                  ),
                ),

              const SizedBox(height: 26),

              // 3. SECTION: JELAJAHI BURUNG (Grid Vertikal 2 Kolom)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Jelajahi Burung',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Spesies endemik kebanggaan Indonesia',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.grey600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => MainNavigationScreen.switchToTab(1),
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: Row(
                        children: [
                          Text(
                            'Lihat Semua',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: primaryGreen,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: primaryGreen,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (_isLoadingExplore)
                const SizedBox(
                  height: 220,
                  child: Center(
                    child: CircularProgressIndicator(color: primaryGreen),
                  ),
                )
              else if (_exploreBirds.isEmpty)
                _buildEmptyState()
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _exploreBirds.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.74,
                  ),
                  itemBuilder: (context, index) {
                    return _buildExploreCard(_exploreBirds[index]);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard(Color primaryGreen, Color softCardBg) {
    return Container(
      decoration: BoxDecoration(
        color: softCardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.grey200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              SizedBox(
                height: 165,
                width: double.infinity,
                child: _heroImageUrl != null
                    ? Image.network(
                        _heroImageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _buildHeroFallbackBanner(),
                      )
                    : _buildHeroFallbackBanner(),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.35, 0.85, 1.0],
                      colors: [
                        Colors.transparent,
                        softCardBg.withValues(alpha: 0.85),
                        softCardBg,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 14,
                right: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        size: 16,
                        color: AppColors.heroAccent,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'BirdFly AI',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.heroDeepGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Kenali Burung di Sekitarmu',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Ambil foto burung liar di alam atau unggah dari galeri. BirdFly AI akan mengenali spesies secara instan.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.grey700,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => MainNavigationScreen.switchToTab(2),
                    icon: const Icon(Icons.camera_alt_outlined, size: 20),
                    label: const Text(
                      'Mulai Identifikasi',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryGreen,
                      foregroundColor: AppColors.surface,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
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

  Widget _buildHeroFallbackBanner() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.heroGradientStart, AppColors.heroGradientEnd],
        ),
      ),
      child: const Center(
        child: Icon(Icons.flutter_dash, size: 64, color: AppColors.white54),
      ),
    );
  }

  /// Kartu Hasil Identifikasi Pengguna dari SQLite
  Widget _buildIdentificationCard(
    ObservationJournal journal,
    Color primaryGreen,
    Color softCardBg,
  ) {
    final shortCode = _extractShortCode(journal.conservationStatus);
    final formattedDate = _formatShortDate(journal.date);

    return InkWell(
      onTap: () => _openJournalDetail(journal),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 235,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: softCardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.grey200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: 122,
                    width: double.infinity,
                    child: CrossPlatformImage(
                      path: journal.imagePath,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      formattedDate,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.surface,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.leastConcernBackground,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      shortCode,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: primaryGreen,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              journal.speciesName,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              journal.scientificName,
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: AppColors.grey600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Lihat Detail Observasi',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: primaryGreen,
                  ),
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: primaryGreen,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyIdentificationCard(Color primaryGreen, Color softCardBg) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: softCardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.camera_enhance_outlined,
              color: primaryGreen,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Belum ada riwayat identifikasi',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Foto burung di sekitar Anda agar muncul di sini.',
                  style: TextStyle(fontSize: 12, color: AppColors.grey600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExploreCard(BirdSpecies bird) {
    return InkWell(
      onTap: () => _openSpeciesDetail(bird),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.grey200),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: bird.imageUrl != null
                    ? Image.network(
                        bird.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: AppColors.grey200,
                          child: const Icon(
                            Icons.pets,
                            color: AppColors.grey500,
                          ),
                        ),
                      )
                    : Container(
                        color: AppColors.grey200,
                        child: const Icon(Icons.pets, color: AppColors.grey500),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bird.commonName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    bird.scientificName,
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
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.grey100,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'Tarik layar ke bawah untuk memuat data burung Indonesia.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.grey600, fontSize: 13),
      ),
    );
  }
}
