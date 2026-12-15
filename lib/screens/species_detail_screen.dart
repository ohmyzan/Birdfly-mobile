import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../database/app_database.dart';
import '../models/bird_species.dart';
import '../models/observation_journal.dart';
import '../services/identification_service.dart';
import '../theme/app_colors.dart';
import '../services/bird_call_player.dart';
import '../services/gemini_service.dart';
import '../services/inaturalist_service.dart';
import '../widgets/cross_platform_image.dart';
import '../widgets/top_notification.dart';
import 'main_navigation_screen.dart';

/// Fitur Detail Spesies: melihat taksonomi, konservasi, habitat, persebaran, dan suara burung.
class SpeciesDetailScreen extends StatefulWidget {
  final BirdSpecies species;
  final FullIdentificationData? identificationData;
  final Uint8List? imageBytes;
  final String? imagePath;
  final ObservationJournal? journal;

  const SpeciesDetailScreen({
    super.key,
    required this.species,
    this.identificationData,
    this.imageBytes,
    this.imagePath,
    this.journal,
  });

  factory SpeciesDetailScreen.forIdentification({
    Key? key,
    required FullIdentificationData identificationData,
    required Uint8List imageBytes,
    required String imagePath,
  }) {
    final result = identificationData.geminiResult;
    final species =
        identificationData.speciesDetails ??
        BirdSpecies(
          commonName: result.commonName?.trim().isNotEmpty == true
              ? result.commonName!.trim()
              : result.scientificName ?? 'Burung Tidak Dikenal',
          scientificName: result.scientificName ?? 'Tidak diketahui',
        );

    return SpeciesDetailScreen(
      key: key,
      species: species,
      identificationData: identificationData,
      imageBytes: imageBytes,
      imagePath: imagePath,
    );
  }

  factory SpeciesDetailScreen.forObservation({
    Key? key,
    required ObservationJournal journal,
  }) {
    return SpeciesDetailScreen(
      key: key,
      species: BirdSpecies(
        commonName: journal.speciesName,
        scientificName: journal.scientificName,
      ),
      imagePath: journal.imagePath,
      journal: journal,
    );
  }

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
  bool _isSavingObservation = false;
  bool _isDeletingObservation = false;
  late ObservationJournal? _journal;
  late String _location;
  late String _userNotes;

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
    _journal = widget.journal;
    _location = widget.journal?.location ?? '';
    _userNotes = widget.journal?.userNotes ?? '';
    _setupAudioListeners();
    _loadDynamicDetails();
  }

  Future<void> _openObservationEditor() async {
    if (_isSavingObservation) return;
    if (_journal?.id == null && _journal != null) {
      TopNotification.show(
        context,
        'Observasi ini tidak memiliki ID yang valid.',
        isError: true,
      );
      return;
    }

    final locationController = TextEditingController(text: _location);
    final notesController = TextEditingController(text: _userNotes);
    final isEditing = _journal != null;

    final draft = await showDialog<_ObservationDraft>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isEditing ? 'Edit Catatan Lapangan' : 'Simpan Observasi',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: locationController,
                decoration: InputDecoration(
                  labelText: 'Lokasi Pengamatan (opsional)',
                  hintText: 'Contoh: Taman Suropati, Menteng',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: notesController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Catatan Lapangan (opsional)',
                  hintText: 'Tulis perilaku atau ciri burung yang diamati...',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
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
            onPressed: () {
              Navigator.pop(
                dialogContext,
                _ObservationDraft(
                  location: locationController.text.trim(),
                  notes: notesController.text.trim(),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(isEditing ? 'Simpan' : 'Simpan Observasi'),
          ),
        ],
      ),
    );
    locationController.dispose();
    notesController.dispose();

    if (draft == null || !mounted) return;
    if (isEditing) {
      await _updateObservation(draft);
    } else {
      await _createObservation(draft);
    }
  }

  Future<void> _createObservation(_ObservationDraft draft) async {
    if (_isSavingObservation) return;
    setState(() => _isSavingObservation = true);

    final identification = widget.identificationData?.geminiResult;
    final species = widget.species;
    final description =
        identification?.description ??
        _enrichmentData?.description ??
        '${species.commonName} (${species.scientificName})';
    final observation = ObservationJournal(
      speciesName: identification?.commonName ?? species.commonName,
      scientificName: identification?.scientificName ?? species.scientificName,
      imagePath: widget.imagePath ?? '',
      date: DateTime.now().toString().split('.')[0],
      location: draft.location.isEmpty ? null : draft.location,
      notes: description,
      userNotes: draft.notes,
      conservationStatus:
          identification?.conservationStatus ??
          _enrichmentData?.conservationLabel ??
          species.conservationStatus,
      bodyLength:
          identification?.bodyLength ??
          _enrichmentData?.bodyLength ??
          '~20 - 30 cm',
      habitat:
          identification?.habitat ??
          _enrichmentData?.habitat ??
          'Hutan & Lahan Basah',
      diet:
          identification?.diet ??
          _enrichmentData?.diet ??
          'Serangga & Buah-buahan',
      distribution:
          identification?.distribution ??
          _enrichmentData?.distributionRegion ??
          'Wilayah Indonesia',
    );

    try {
      final id = await AppDatabase.instance.insertJournal(observation);
      if (!mounted) return;
      setState(() {
        _journal = ObservationJournal(
          id: id,
          speciesName: observation.speciesName,
          scientificName: observation.scientificName,
          imagePath: observation.imagePath,
          date: observation.date,
          location: observation.location,
          notes: observation.notes,
          userNotes: observation.userNotes,
          conservationStatus: observation.conservationStatus,
          bodyLength: observation.bodyLength,
          habitat: observation.habitat,
          diet: observation.diet,
          distribution: observation.distribution,
        );
        _location = draft.location;
        _userNotes = draft.notes;
        _isSavingObservation = false;
      });
      TopNotification.show(context, 'Observasi berhasil disimpan.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSavingObservation = false);
      TopNotification.show(
        context,
        'Gagal menyimpan observasi: $error',
        isError: true,
      );
    }
  }

  Future<void> _updateObservation(_ObservationDraft draft) async {
    final journal = _journal;
    if (journal == null || journal.id == null) return;

    setState(() => _isSavingObservation = true);
    try {
      final location = draft.location.isEmpty ? null : draft.location;
      final updated = await AppDatabase.instance.updateJournalFieldNotes(
        journal.id!,
        location ?? '',
        draft.notes,
      );
      if (updated == 0) {
        throw StateError('Observasi tidak ditemukan di penyimpanan.');
      }

      if (!mounted) return;
      setState(() {
        _journal = ObservationJournal(
          id: journal.id,
          speciesName: journal.speciesName,
          scientificName: journal.scientificName,
          imagePath: journal.imagePath,
          date: journal.date,
          location: location,
          notes: journal.notes,
          userNotes: draft.notes,
          conservationStatus: journal.conservationStatus,
          bodyLength: journal.bodyLength,
          habitat: journal.habitat,
          diet: journal.diet,
          distribution: journal.distribution,
        );
        _location = draft.location;
        _userNotes = draft.notes;
        _isSavingObservation = false;
      });
      TopNotification.show(context, 'Catatan observasi diperbarui.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSavingObservation = false);
      TopNotification.show(
        context,
        'Gagal memperbarui catatan: $error',
        isError: true,
      );
    }
  }

  Future<void> _confirmDeleteObservation() async {
    final journal = _journal;
    final journalId = journal?.id;
    if (journal == null || journalId == null || _isDeletingObservation) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Hapus Observasi?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Text(
          'Catatan pengamatan "${journal.speciesName}" akan dihapus dari perangkat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppColors.grey500),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted) return;
    setState(() => _isDeletingObservation = true);
    try {
      await _audioPlayer.stop();
      final deleted = await AppDatabase.instance.deleteJournal(journalId);
      if (deleted == 0) {
        throw StateError('Observasi tidak ditemukan di penyimpanan.');
      }
      if (!mounted) return;
      TopNotification.show(context, 'Observasi berhasil dihapus.');
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isDeletingObservation = false);
      TopNotification.show(
        context,
        'Gagal menghapus observasi: $error',
        isError: true,
      );
    }
  }

  void _startIdentification() {
    MainNavigationScreen.switchToTab(2);
    Navigator.of(context).popUntil((route) => route.isFirst);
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

    final journal = _journal;
    final identification = widget.identificationData?.geminiResult;
    if (identification != null &&
        (!identification.isBird || !identification.isImageValid)) {
      return _buildRejectedIdentification(identification.rejectionReason);
    }

    final species = widget.species;
    final commonName =
        journal?.speciesName ??
        identification?.commonName ??
        species.commonName;
    final scientificName =
        journal?.scientificName ??
        identification?.scientificName ??
        species.scientificName;
    final rawStatus =
        journal?.conservationStatus ??
        identification?.conservationStatus ??
        species.conservationStatus ??
        _enrichmentData?.conservationLabel;
    final statusCode = rawStatus != null
        ? _extractShortCode(rawStatus)
        : _enrichmentData?.conservationCode ?? 'LC';
    final statusLabel = rawStatus != null
        ? _extractStatusLabel(rawStatus)
        : _enrichmentData?.conservationLabel ?? 'Risiko Rendah';
    final bodyLength =
        journal?.bodyLength ??
        identification?.bodyLength ??
        _enrichmentData?.bodyLength ??
        '~20 - 30 cm (Dewasa)';
    final habitat =
        journal?.habitat ??
        identification?.habitat ??
        _enrichmentData?.habitat ??
        'Hutan & Lahan Basah';
    final diet =
        journal?.diet ??
        identification?.diet ??
        _enrichmentData?.diet ??
        'Serangga & Buah-buahan';
    final distributionRegion =
        journal?.distribution ??
        identification?.distribution ??
        _enrichmentData?.distributionRegion ??
        'Wilayah Indonesia';
    final descriptionText =
        journal?.notes ??
        identification?.description ??
        (_enrichmentData != null &&
                _enrichmentData!.description.trim().isNotEmpty
            ? _enrichmentData!.description
            : '$commonName ($scientificName) merupakan spesies burung yang tercatat dalam keanekaragaman hayati Indonesia.');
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
          if (journal?.id != null)
            IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
                size: 24,
              ),
              tooltip: 'Hapus Observasi',
              onPressed: _isDeletingObservation
                  ? null
                  : _confirmDeleteObservation,
            ),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              4,
              16,
              identification != null && journal == null ? 110 : 36,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Foto utama dan badge konteks layar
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
                      if (widget.imageBytes != null)
                        Image.memory(
                          widget.imageBytes!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.pets,
                              size: 60,
                              color: AppColors.grey500,
                            ),
                          ),
                        )
                      else
                        CrossPlatformImage(
                          path:
                              journal?.imagePath ??
                              widget.imagePath ??
                              species.imageUrl ??
                              '',
                          fit: BoxFit.cover,
                          errorWidget: const Center(
                            child: Icon(
                              Icons.pets,
                              size: 60,
                              color: AppColors.grey500,
                            ),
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

                      // Badge konteks halaman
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
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                journal != null
                                    ? Icons.event_note_rounded
                                    : identification != null
                                    ? Icons.auto_awesome
                                    : Icons.menu_book_rounded,
                                size: 14,
                                color: primaryGreen,
                              ),
                              SizedBox(width: 5),
                              Text(
                                journal != null
                                    ? 'Observasi • ${_formatDate(journal.date)}'
                                    : identification != null
                                    ? 'Hasil Identifikasi AI'
                                    : 'Ensiklopedia Spesies',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: primaryGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      if (journal != null)
                        Positioned(
                          top: 14,
                          right: 14,
                          child: GestureDetector(
                            onTap: _openObservationEditor,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.surface.withValues(
                                  alpha: 0.92,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.edit_note_rounded,
                                size: 21,
                                color: AppColors.textPrimary,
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
                              commonName,
                              style: const TextStyle(
                                color: AppColors.surface,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              scientificName,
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

                if (journal != null) ...[
                  _buildObservationCard(journal, softCardBg, primaryGreen),
                  const SizedBox(height: 16),
                ],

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
          if (identification != null && journal == null)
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
                        onPressed: _startIdentification,
                        icon: const Icon(Icons.camera_alt_rounded, size: 18),
                        label: const Text('Identifikasi Ulang'),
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
                        onPressed: _isSavingObservation
                            ? null
                            : _openObservationEditor,
                        icon: _isSavingObservation
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: AppColors.surface,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.bookmark_rounded, size: 18),
                        label: Text(
                          'Simpan Observasi',
                          style: const TextStyle(fontWeight: FontWeight.bold),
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

  Widget _buildObservationCard(
    ObservationJournal journal,
    Color softCardBg,
    Color primaryGreen,
  ) {
    final location = _location.trim().isEmpty
        ? 'Lokasi belum dicatat'
        : _location.trim();
    final notes = _userNotes.trim().isEmpty
        ? 'Belum ada catatan lapangan.'
        : _userNotes.trim();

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
              Icon(
                Icons.edit_location_alt_outlined,
                size: 20,
                color: primaryGreen,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Detail Pengamatan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _openObservationEditor,
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: const Text('Edit'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildObservationInfoRow(
            Icons.calendar_today_rounded,
            _formatDate(journal.date),
          ),
          const SizedBox(height: 8),
          _buildObservationInfoRow(Icons.location_on_outlined, location),
          const SizedBox(height: 12),
          Text(
            'Catatan Lapangan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.grey600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            notes,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildObservationInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
          ),
        ),
      ],
    );
  }

  Widget _buildRejectedIdentification(String? reason) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Hasil Identifikasi'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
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
              reason ??
                  'Gambar tidak terdeteksi sebagai burung atau kualitas foto kurang jelas.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.grey500),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _startIdentification,
              icon: const Icon(Icons.refresh),
              label: const Text('Pindai Ulang'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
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

  String _formatDate(String rawDate) {
    try {
      final date = DateTime.parse(rawDate);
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
      final day = date.day.toString().padLeft(2, '0');
      final hour = date.hour.toString().padLeft(2, '0');
      final minute = date.minute.toString().padLeft(2, '0');
      return '$day ${months[date.month - 1]} ${date.year} • $hour:$minute WIB';
    } catch (_) {
      return rawDate;
    }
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

class _ObservationDraft {
  final String location;
  final String notes;

  const _ObservationDraft({required this.location, required this.notes});
}
