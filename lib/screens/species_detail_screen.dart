import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_colors.dart';
import '../models/bird_species.dart';
import '../services/bird_call_player.dart';
import '../services/gemini_service.dart';
import '../services/inaturalist_service.dart';
import '../widgets/top_notification.dart';

/// Fitur Detail Spesies: melihat taksonomi, konservasi, habitat, persebaran, dan suara burung.
class SpeciesDetailScreen extends StatefulWidget {
  final BirdSpecies species;

  const SpeciesDetailScreen({super.key, required this.species});

  @override
  State<SpeciesDetailScreen> createState() => _SpeciesDetailScreenState();
}

class _SpeciesDetailScreenState extends State<SpeciesDetailScreen> {
  final INaturalistService _iNaturalistService = INaturalistService();
  final GeminiService _geminiService = GeminiService();
  final BirdCallPlayer _audioPlayer = BirdCallPlayer();
  final MapController _mapController = MapController();

  int? _resolvedTaxonId;
  String? _englishName;
  BirdAudioData? _audioData;
  SpeciesEnrichmentData? _enrichmentData;

  bool _isLoadingAudio = true;
  bool _isLoadingEnrichment = true;
  bool _isBookmarked = false;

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
    _resolvedTaxonId = widget.species.id;
    _englishName = widget.species.englishName;
    _setupAudioListeners();
    _loadDynamicDetails();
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

  /// Memuat rekaman suara dari iNaturalist dan spesifikasi tambahan dari Gemini secara paralel.
  Future<void> _loadDynamicDetails() async {
    // Jalankan pengambilan taxonId + audio dan spesifikasi teks secara paralel
    await Future.wait([_fetchTaxonAndAudio(), _fetchEnrichedSpecs()]);
  }

  /// Mencari ID takson bila perlu, lalu mengambil audio untuk kontrol pemutar di halaman.
  Future<void> _fetchTaxonAndAudio() async {
    int? taxonId = _resolvedTaxonId;

    if (taxonId == null) {
      final matched = await _iNaturalistService.searchByScientificName(
        widget.species.scientificName,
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

  /// Meminta Gemini melengkapi deskripsi, ukuran, habitat, makanan, dan status konservasi.
  Future<void> _fetchEnrichedSpecs() async {
    final enriched = await _geminiService.enrichSpeciesDetails(
      commonName: widget.species.commonName,
      scientificName: widget.species.scientificName,
    );

    if (!mounted) return;
    setState(() {
      _enrichmentData = enriched;
      _isLoadingEnrichment = false;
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

    final statusCode =
        _enrichmentData?.conservationCode ??
        _extractShortCode(widget.species.conservationStatus);
    final statusLabel =
        _enrichmentData?.conservationLabel ??
        _extractStatusLabel(widget.species.conservationStatus);
    final bodyLength = _enrichmentData?.bodyLength ?? '~20 - 30 cm (Dewasa)';
    final habitat = _enrichmentData?.habitat ?? 'Hutan & Lahan Basah';
    final diet = _enrichmentData?.diet ?? 'Serangga & Buah-buahan';
    final distributionRegion =
        _enrichmentData?.distributionRegion ?? 'Wilayah Indonesia';
    final descriptionText =
        (_enrichmentData != null &&
            _enrichmentData!.description.trim().isNotEmpty)
        ? _enrichmentData!.description
        : '${widget.species.commonName} (${widget.species.scientificName}) merupakan spesies burung yang tercatat dalam keanekaragaman hayati Indonesia.';
    final traits = _enrichmentData?.traits ?? [];

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'Detail Spesies',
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
                'Info ${widget.species.commonName} (${widget.species.scientificName}) siap dibagikan.',
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. HEADER PHOTO CARD DENGAN BADGE & BOOKMARK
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
                  widget.species.imageUrl != null
                      ? Image.network(
                          widget.species.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.pets,
                              size: 60,
                              color: AppColors.grey500,
                            ),
                          ),
                        )
                      : const Center(
                          child: Icon(
                            Icons.pets,
                            size: 60,
                            color: AppColors.grey500,
                          ),
                        ),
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

                  // Badge Kiri Atas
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
                            size: 14,
                            color: primaryGreen,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Ensiklopedia Spesies',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: primaryGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Tombol Bookmark Kanan Atas
                  Positioned(
                    top: 14,
                    right: 14,
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _isBookmarked = !_isBookmarked);
                        TopNotification.show(
                          context,
                          _isBookmarked
                              ? 'Disimpan ke daftar favorit'
                              : 'Dihapus dari daftar favorit',
                        );
                      },
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isBookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          size: 20,
                          color: _isBookmarked
                              ? primaryGreen
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),

                  // Judul & Nama Ilmiah di Bawah Foto
                  Positioned(
                    bottom: 16,
                    left: 16,
                    right: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_englishName != null && _englishName!.isNotEmpty)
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
                          widget.species.commonName,
                          style: const TextStyle(
                            color: AppColors.surface,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.species.scientificName,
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
                  _isLoadingEnrichment ? 'Memuat...' : bodyLength,
                ),
                _buildSpecCard(
                  softCardBg,
                  primaryGreen,
                  Icons.forest_outlined,
                  'Habitat',
                  _isLoadingEnrichment ? 'Memuat...' : habitat,
                ),
                _buildSpecCard(
                  softCardBg,
                  primaryGreen,
                  Icons.restaurant_outlined,
                  'Makanan Utama',
                  _isLoadingEnrichment ? 'Memuat...' : diet,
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
                  if (_isLoadingEnrichment)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: LinearProgressIndicator(
                        color: primaryGreen,
                        backgroundColor: AppColors.surface,
                      ),
                    )
                  else ...[
                    Text(
                      descriptionText,
                      style: TextStyle(
                        color: AppColors.grey800,
                        fontSize: 13.5,
                        height: 1.5,
                      ),
                    ),
                    if (traits.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: traits
                            .map(
                              (trait) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  trait,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 5. KARTU WILAYAH PERSEBARAN (INTERACTIVE MAP + INATURALIST OVERLAY)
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                      Flexible(
                        child: Text(
                          distributionRegion,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: primaryGreen,
                          ),
                          overflow: TextOverflow.ellipsis,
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
                                userAgentPackageName: 'com.birdfly2.birdfly2',
                              ),
                              TileLayer(
                                urlTemplate:
                                    'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Reference/MapServer/tile/{z}/{y}/{x}',
                                userAgentPackageName: 'com.birdfly2.birdfly2',
                              ),
                              if (_resolvedTaxonId != null)
                                TileLayer(
                                  urlTemplate:
                                      'https://api.inaturalist.org/v1/grid/{z}/{x}/{y}.png?taxon_id=$_resolvedTaxonId&color=forest',
                                  userAgentPackageName: 'com.birdfly2.birdfly2',
                                ),
                            ],
                          ),

                          // Legenda titik persebaran di pojok kiri bawah peta
                          Positioned(
                            bottom: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface.withValues(alpha: 0.9),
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
                          // Tombol reset posisi peta Indonesia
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
                ],
              ),
            ),
          ],
        ),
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

  String _extractShortCode(String? raw) {
    if (raw == null || raw.isEmpty) return 'LC';
    final upper = raw.toUpperCase();
    for (final code in ['CR', 'EN', 'VU', 'NT', 'LC']) {
      if (upper.contains(code)) return code;
    }
    return 'LC';
  }

  String _extractStatusLabel(String? raw) {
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
