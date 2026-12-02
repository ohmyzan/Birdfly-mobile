import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_colors.dart';
import '../database/app_database.dart';
import '../models/observation_journal.dart';
import '../services/bird_call_player.dart';
import '../services/identification_service.dart';
import '../services/inaturalist_service.dart';
import '../widgets/top_notification.dart';
import 'main_navigation_screen.dart';

/// Fitur Hasil Identifikasi: menampilkan hasil AI, data spesies, audio, dan tombol simpan jurnal.
class IdentificationResultScreen extends StatefulWidget {
  final FullIdentificationData identificationData;
  final Uint8List imageBytes;
  final String imagePath;

  const IdentificationResultScreen({
    super.key,
    required this.identificationData,
    required this.imageBytes,
    required this.imagePath,
  });

  @override
  State<IdentificationResultScreen> createState() =>
      _IdentificationResultScreenState();
}

class _IdentificationResultScreenState
    extends State<IdentificationResultScreen> {
  final INaturalistService _iNaturalistService = INaturalistService();
  final BirdCallPlayer _audioPlayer = BirdCallPlayer();
  final MapController _mapController = MapController();

  int? _resolvedTaxonId;
  String? _englishName;
  BirdAudioData? _audioData;

  bool _isLoadingAudio = true;
  bool _isSaving = false;
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  static const List<double> _waveformBars = [
    0.35,
    0.65,
    0.90,
    0.50,
    0.80,
    1.00,
    0.60,
    0.85,
    0.45,
    0.75,
    0.95,
    0.55,
    0.40,
    0.70,
    0.85,
    0.50,
    0.65,
    0.40,
    0.55,
    0.35,
    0.60,
    0.45,
    0.30,
    0.40,
  ];

  @override
  void initState() {
    super.initState();
    final species = widget.identificationData.speciesDetails;
    _resolvedTaxonId = species?.id;
    _englishName = species?.englishName;
    _setupAudioListeners();
    _loadTaxonAndAudio();
  }

  void _setupAudioListeners() {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() {
        _isPlaying = state == PlayerState.playing;
      });
    });

    _audioPlayer.onDurationChanged.listen((newDuration) {
      if (!mounted) return;
      setState(() => _duration = newDuration);
    });

    _audioPlayer.onPositionChanged.listen((newPosition) {
      if (!mounted) return;
      setState(() => _position = newPosition);
    });

    _audioPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _isPlaying = false;
        _position = Duration.zero;
      });
    });

    _audioPlayer.onError.listen((error) {
      debugPrint('Gagal memutar rekaman suara: $error');
      if (!mounted) return;
      TopNotification.show(
        context,
        BirdCallPlayer.playbackErrorMessage,
        isError: true,
      );
    });
  }

  /// Melengkapi hasil dengan ID takson dan rekaman suara dari iNaturalist.
  Future<void> _loadTaxonAndAudio() async {
    final gemini = widget.identificationData.geminiResult;
    if (!gemini.isBird || !gemini.isImageValid) return;

    int? taxonId = _resolvedTaxonId;
    final scientificName =
        gemini.scientificName ??
        widget.identificationData.speciesDetails?.scientificName ??
        '';

    if (taxonId == null && scientificName.isNotEmpty) {
      final matched = await _iNaturalistService.searchByScientificName(
        scientificName,
      );
      if (matched != null) {
        taxonId = matched.id;
        _englishName ??= matched.englishName;
      }
    }

    BirdAudioData? audio;
    if (taxonId != null) {
      audio = await _iNaturalistService.fetchBirdCallAudio(taxonId);
    }

    if (!mounted) return;
    setState(() {
      _resolvedTaxonId = taxonId;
      _audioData = audio;
      _isLoadingAudio = false;
    });
  }

  Future<void> _toggleAudioPlayback() async {
    if (_audioData == null) return;

    try {
      if (_isPlaying) {
        await _audioPlayer.pause();
      } else {
        await _audioPlayer.play(_audioData!.audioUrl);
      }
    } catch (error) {
      debugPrint('Gagal memutar rekaman suara: $error');
      if (!mounted) return;
      TopNotification.show(
        context,
        BirdCallPlayer.playbackErrorMessage,
        isError: true,
      );
    }
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString();
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Tombol Simpan ke Jurnal: menyimpan foto, waktu, spesies, dan detail hasil identifikasi.
  Future<void> _saveToJournal() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    await _audioPlayer.stop();

    try {
      final gemini = widget.identificationData.geminiResult;
      final species = widget.identificationData.speciesDetails;

      final String resolvedName =
          (gemini.commonName != null && gemini.commonName!.trim().isNotEmpty)
          ? gemini.commonName!
          : (species?.commonName ?? 'Burung Tidak Dikenal');

      final String resolvedStatus =
          gemini.conservationStatus ??
          species?.conservationStatus ??
          'LC (Risiko Rendah)';

      final newJournal = ObservationJournal(
        speciesName: resolvedName,
        scientificName: gemini.scientificName ?? species?.scientificName ?? '-',
        imagePath: widget.imagePath,
        date: DateTime.now().toString().split('.')[0],
        location: 'Lokasi Pengamatan',
        notes: gemini.description,
        userNotes: '',
        conservationStatus: resolvedStatus,
        bodyLength: gemini.bodyLength ?? '~20 - 30 cm',
        habitat: gemini.habitat ?? 'Hutan & Lahan Basah',
        diet: gemini.diet ?? 'Serangga & Biji-bijian',
        distribution: gemini.distribution ?? 'Wilayah kepulauan Indonesia',
      );

      await AppDatabase.instance.insertJournal(newJournal);

      if (!mounted) return;
      setState(() => _isSaving = false);

      MainNavigationScreen.switchToTab(3);
      TopNotification.show(
        context,
        'Hasil pengamatan berhasil disimpan ke Jurnal!',
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      TopNotification.show(
        context,
        'Gagal menyimpan observasi: $e',
        isError: true,
      );
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = AppColors.primary;
    const softCardBg = AppColors.softSurface;

    final gemini = widget.identificationData.geminiResult;
    final species = widget.identificationData.speciesDetails;

    if (!gemini.isBird || !gemini.isImageValid) {
      return Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          title: const Text(
            'Hasil Identifikasi',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
        ),
        body: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 80,
                color: AppColors.orange,
              ),
              const SizedBox(height: 16),
              const Text(
                'Identifikasi Tidak Dapat Dilanjutkan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                gemini.rejectionReason ??
                    'Gambar tidak terdeteksi sebagai burung atau kualitas foto kurang jelas.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.grey500),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.refresh),
                label: const Text('Pindai Ulang'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryGreen,
                  foregroundColor: AppColors.surface,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final displayCommonName =
        (gemini.commonName != null && gemini.commonName!.trim().isNotEmpty)
        ? gemini.commonName!
        : (species?.commonName ?? 'Tidak Diketahui');
    final displayScientificName =
        gemini.scientificName ?? species?.scientificName ?? '';
    final rawStatus =
        gemini.conservationStatus ??
        species?.conservationStatus ??
        'LC (Risiko Rendah)';
    final statusCode = _extractShortCode(rawStatus);
    final statusLabel = _extractStatusLabel(rawStatus);
    final displayLength = gemini.bodyLength ?? '~20 - 30 cm';
    final displayHabitat = gemini.habitat ?? 'Hutan & Lahan Basah';
    final displayDiet = gemini.diet ?? 'Serangga & Biji-bijian';
    final displayDistribution =
        gemini.distribution ??
        'Tersebar di berbagai wilayah kepulauan Indonesia.';

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'Identifikasi Burung',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: AppColors.textPrimary,
          ),
        ),
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined, size: 22),
            onPressed: () {
              TopNotification.show(
                context,
                'Hasil identifikasi $displayCommonName ($displayScientificName) siap dibagikan.',
              );
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 105),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. HEADER PHOTO CARD (Lintas Platform: Android/iOS & Chrome Web)
                Container(
                  height: 270,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    color: AppColors.grey200,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.memory(widget.imageBytes, fit: BoxFit.cover),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.35, 1.0],
                            colors: [
                              Colors.transparent,
                              AppColors.black.withValues(alpha: 0.82),
                            ],
                          ),
                        ),
                      ),

                      Positioned(
                        top: 14,
                        left: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome,
                                color: primaryGreen,
                                size: 14,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Kandidat Utama AI',
                                style: TextStyle(
                                  color: primaryGreen,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      Positioned(
                        top: 14,
                        right: 14,
                        child: GestureDetector(
                          onTap: _isSaving ? null : _saveToJournal,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.surface.withValues(alpha: 0.92),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.bookmark_border_rounded,
                              size: 20,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),

                      Positioned(
                        bottom: 16,
                        left: 16,
                        right: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_englishName != null &&
                                _englishName!.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.cyanForeground,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _englishName!.toUpperCase(),
                                  style: const TextStyle(
                                    color: AppColors.surface,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            Text(
                              displayCommonName,
                              style: const TextStyle(
                                color: AppColors.surface,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              displayScientificName,
                              style: const TextStyle(
                                color: AppColors.white70,
                                fontSize: 15,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 2. GRID SPESIFIKASI 2x2
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  childAspectRatio: 2.25,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  children: [
                    _buildConservationSpecCard(
                      softCardBg,
                      primaryGreen,
                      statusCode,
                      statusLabel,
                    ),
                    _buildSpecCard(
                      softCardBg,
                      primaryGreen,
                      Icons.straighten_rounded,
                      'Panjang Tubuh',
                      displayLength,
                    ),
                    _buildSpecCard(
                      softCardBg,
                      primaryGreen,
                      Icons.forest_outlined,
                      'Habitat',
                      displayHabitat,
                    ),
                    _buildSpecCard(
                      softCardBg,
                      primaryGreen,
                      Icons.restaurant_outlined,
                      'Makanan Utama',
                      displayDiet,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // 3. KARTU SUARA BURUNG (BIRD CALL)
                _buildAudioPlayerCard(softCardBg, primaryGreen),

                const SizedBox(height: 16),

                // 4. KARTU DESKRIPSI & CIRI FISIK
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: softCardBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.menu_book_rounded,
                            size: 20,
                            color: primaryGreen,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Deskripsi & Ciri Fisik',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        gemini.description ??
                            'Belum ada deskripsi lengkap untuk spesies ini.',
                        style: TextStyle(
                          color: AppColors.grey800,
                          fontSize: 13.5,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 5. KARTU WILAYAH PERSEBARAN
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: softCardBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.explore_outlined,
                            size: 20,
                            color: primaryGreen,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Wilayah Persebaran',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          height: 175,
                          width: double.infinity,
                          child: Stack(
                            children: [
                              FlutterMap(
                                mapController: _mapController,
                                options: const MapOptions(
                                  initialCenter: LatLng(-2.5, 118.0),
                                  initialZoom: 4.1,
                                  interactionOptions: InteractionOptions(
                                    flags:
                                        InteractiveFlag.pinchZoom |
                                        InteractiveFlag.drag,
                                  ),
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate:
                                        'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}',
                                    userAgentPackageName:
                                        'com.birdfly2.birdfly2',
                                  ),
                                  TileLayer(
                                    urlTemplate:
                                        'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Reference/MapServer/tile/{z}/{y}/{x}',
                                    userAgentPackageName:
                                        'com.birdfly2.birdfly2',
                                  ),
                                  if (_resolvedTaxonId != null)
                                    TileLayer(
                                      urlTemplate:
                                          'https://api.inaturalist.org/v1/grid/{z}/{x}/{y}.png?taxon_id=$_resolvedTaxonId&color=forest',
                                      userAgentPackageName:
                                          'com.birdfly2.birdfly2',
                                    ),
                                ],
                              ),
                              Positioned(
                                bottom: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface.withValues(
                                      alpha: 0.9,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.circle,
                                        size: 8,
                                        color: primaryGreen,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'Titik temuan tercatat',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: () {
                                    _mapController.move(
                                      const LatLng(-2.5, 118.0),
                                      4.1,
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface.withValues(
                                        alpha: 0.9,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.my_location_rounded,
                                      size: 16,
                                      color: primaryGreen,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.public_rounded,
                              size: 18,
                              color: primaryGreen,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                displayDistribution,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.grey800,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 6. STICKY BOTTOM ACTION BUTTONS
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await _audioPlayer.stop();
                        if (context.mounted) {
                          Navigator.pop(context);
                        }
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text(
                        'Pindai Ulang',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        backgroundColor: softCardBg,
                        side: BorderSide(color: AppColors.grey300),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isSaving ? null : _saveToJournal,
                      icon: _isSaving
                          ? const SizedBox.shrink()
                          : const Icon(Icons.bookmark_rounded, size: 18),
                      label: _isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: AppColors.surface,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Simpan Observasi',
                              style: TextStyle(fontWeight: FontWeight.bold),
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
          ),
        ],
      ),
    );
  }

  Widget _buildAudioPlayerCard(Color softCardBg, Color primaryGreen) {
    final totalMs = _duration.inMilliseconds;
    final posMs = _position.inMilliseconds;
    final double progress = (totalMs > 0)
        ? (posMs / totalMs).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: softCardBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.lightBlueBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.graphic_eq_rounded,
                  color: AppColors.lightBlueForeground,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Suara Burung (Bird Call)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      _isLoadingAudio
                          ? 'Mencari rekaman suara...'
                          : (_audioData != null
                                ? _audioData!.attribution
                                : 'Rekaman suara belum tersedia untuk spesies ini'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.grey600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (_audioData != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cyanBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Audio',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.lightBlueForeground,
                    ),
                  ),
                ),
            ],
          ),
          if (_audioData != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _toggleAudioPlayback,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: primaryGreen,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: AppColors.surface,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      children: [
                        SizedBox(
                          height: 24,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: List.generate(_waveformBars.length, (i) {
                              final barProgress = i / _waveformBars.length;
                              final isActive = barProgress <= progress;
                              return Container(
                                width: 3,
                                height: 22 * _waveformBars[i],
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? primaryGreen
                                      : AppColors.grey300,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              );
                            }),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatDuration(_position),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.grey600,
                              ),
                            ),
                            Text(
                              _duration == Duration.zero
                                  ? '--:--'
                                  : _formatDuration(_duration),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.grey600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConservationSpecCard(
    Color softCardBg,
    Color primaryGreen,
    String code,
    String label,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: softCardBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 15, color: primaryGreen),
              const SizedBox(width: 5),
              Text(
                'Status Konservasi',
                style: TextStyle(fontSize: 11, color: AppColors.grey600),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: primaryGreen,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  code,
                  style: const TextStyle(
                    color: AppColors.surface,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSpecCard(
    Color softCardBg,
    Color primaryGreen,
    IconData icon,
    String label,
    String value,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: softCardBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: primaryGreen),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(fontSize: 11, color: AppColors.grey600),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  String _extractShortCode(String raw) {
    final upper = raw.toUpperCase();
    for (final code in ['CR', 'EN', 'VU', 'NT', 'LC']) {
      if (upper.contains(code)) return code;
    }
    return 'LC';
  }

  String _extractStatusLabel(String raw) {
    final code = _extractShortCode(raw);
    switch (code) {
      case 'CR':
        return 'Kritis';
      case 'EN':
        return 'Genting';
      case 'VU':
        return 'Rentan';
      case 'NT':
        return 'Hampir Terancam';
      default:
        return 'Risiko Rendah';
    }
  }
}
