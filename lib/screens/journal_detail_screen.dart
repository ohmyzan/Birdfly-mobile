import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_colors.dart';
import '../database/app_database.dart';
import '../models/observation_journal.dart';
import '../services/bird_call_player.dart';
import '../services/inaturalist_service.dart';
import '../widgets/cross_platform_image.dart';
import '../widgets/top_notification.dart';

/// Fitur Detail Jurnal: melihat foto dan data observasi, mengedit catatan, serta memutar audio.
class JournalDetailScreen extends StatefulWidget {
  final ObservationJournal journal;

  const JournalDetailScreen({super.key, required this.journal});

  @override
  State<JournalDetailScreen> createState() => _JournalDetailScreenState();
}

class _JournalDetailScreenState extends State<JournalDetailScreen> {
  final INaturalistService _iNaturalistService = INaturalistService();
  final BirdCallPlayer _audioPlayer = BirdCallPlayer();
  final MapController _mapController = MapController();

  late String _location;
  late String _userNotes;

  int? _resolvedTaxonId;
  String? _englishName;
  BirdAudioData? _audioData;

  bool _isLoadingAudio = true;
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
    _location =
        (widget.journal.location != null &&
            widget.journal.location!.trim().isNotEmpty)
        ? widget.journal.location!.trim()
        : 'Lokasi Pengamatan';
    _userNotes = widget.journal.userNotes ?? '';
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

  /// Mencocokkan nama ilmiah catatan ke iNaturalist agar rekaman suara dapat dimuat.
  Future<void> _loadTaxonAndAudio() async {
    final scientificName = widget.journal.scientificName.trim();
    if (scientificName.isEmpty || scientificName == '-') {
      if (mounted) setState(() => _isLoadingAudio = false);
      return;
    }

    final matched = await _iNaturalistService.searchByScientificName(
      scientificName,
    );

    int? taxonId = matched?.id;
    BirdAudioData? audio;
    if (taxonId != null) {
      audio = await _iNaturalistService.fetchBirdCallAudio(taxonId);
    }

    if (!mounted) return;
    setState(() {
      _resolvedTaxonId = taxonId;
      _englishName = matched?.englishName;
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

  String _formatIndonesianDate(String rawDate) {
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
      final year = parsed.year;
      final hour = parsed.hour.toString().padLeft(2, '0');
      final minute = parsed.minute.toString().padLeft(2, '0');
      return '$day $month $year • $hour:$minute WIB';
    } catch (_) {
      return rawDate;
    }
  }

  /// Aksi Edit Catatan: menyimpan perubahan lokasi dan catatan lapangan observasi ini.
  void _showEditNotesDialog() {
    final locationController = TextEditingController(text: _location);
    final notesController = TextEditingController(text: _userNotes);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Edit Catatan Lapangan',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: locationController,
                decoration: InputDecoration(
                  labelText: 'Lokasi Pengamatan',
                  hintText: 'Contoh: Taman Nasional Gunung Gede',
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
                  labelText: 'Catatan Perilaku / Kondisi',
                  hintText:
                      'Contoh: Terlihat bertengger di dahan tinggi pagi hari...',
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
            onPressed: () async {
              final newLocation = locationController.text.trim().isEmpty
                  ? 'Lokasi Pengamatan'
                  : locationController.text.trim();
              final newNotes = notesController.text.trim();

              if (widget.journal.id != null) {
                await AppDatabase.instance.updateJournalFieldNotes(
                  widget.journal.id!,
                  newLocation,
                  newNotes,
                );
              }

              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);

              setState(() {
                _location = newLocation;
                _userNotes = newNotes;
              });

              if (!mounted) return;
              TopNotification.show(context, 'Catatan pengamatan diperbarui!');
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

  /// Aksi Hapus: menghapus entri jurnal ini hanya setelah konfirmasi pengguna.
  Future<void> _confirmDelete() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Hapus Observasi?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Text(
          'Catatan pengamatan "${widget.journal.speciesName}" akan dihapus dari perangkat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppColors.grey500),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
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

    if (shouldDelete == true && widget.journal.id != null) {
      await _audioPlayer.stop();
      await AppDatabase.instance.deleteJournal(widget.journal.id!);
      if (!mounted) return;
      TopNotification.show(context, 'Catatan observasi berhasil dihapus');
      Navigator.pop(context, true);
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

    final j = widget.journal;
    final rawStatus = j.conservationStatus ?? 'LC (Risiko Rendah)';
    final statusCode = _extractShortCode(rawStatus);
    final statusLabel = _extractStatusLabel(rawStatus);
    final formattedDate = _formatIndonesianDate(j.date);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'Detail Observasi',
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
          if (j.id != null)
            IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
                size: 24,
              ),
              tooltip: 'Hapus Observasi',
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. HEADER PHOTO CARD DENGAN TANGGAL & IDENTITAS SPESIES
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
                  _buildLocalPhoto(j.imagePath),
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
                        color: AppColors.black.withValues(alpha: 0.68),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            color: AppColors.surface,
                            size: 13,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            formattedDate,
                            style: const TextStyle(
                              color: AppColors.surface,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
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
                      onTap: _showEditNotesDialog,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.92),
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
                          j.speciesName,
                          style: const TextStyle(
                            color: AppColors.surface,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          j.scientificName,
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
                  j.bodyLength ?? '~20 - 30 cm',
                ),
                _buildSpecCard(
                  softCardBg,
                  primaryGreen,
                  Icons.forest_outlined,
                  'Habitat',
                  j.habitat ?? 'Hutan & Lahan Basah',
                ),
                _buildSpecCard(
                  softCardBg,
                  primaryGreen,
                  Icons.restaurant_outlined,
                  'Makanan Utama',
                  j.diet ?? 'Serangga & Biji-bijian',
                ),
              ],
            ),

            const SizedBox(height: 16),

            // 3. KARTU CATATAN LAPANGAN SAYA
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
                            Icons.edit_location_alt_outlined,
                            size: 20,
                            color: primaryGreen,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Catatan Lapangan Saya',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: _showEditNotesDialog,
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.edit_rounded,
                                size: 15,
                                color: primaryGreen,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Edit Catatan',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: primaryGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 18,
                              color: primaryGreen,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _location,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Text(
                          _userNotes.isNotEmpty
                              ? _userNotes
                              : 'Belum ada catatan lapangan. Tekan "Edit Catatan" untuk menambahkan lokasi spesifik atau perilaku burung saat ditemukan.',
                          style: TextStyle(
                            color: _userNotes.isNotEmpty
                                ? AppColors.grey800
                                : AppColors.grey500,
                            fontStyle: _userNotes.isNotEmpty
                                ? FontStyle.normal
                                : FontStyle.italic,
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 4. KARTU SUARA BURUNG (BIRD CALL)
            _buildAudioPlayerCard(softCardBg, primaryGreen),

            const SizedBox(height: 16),

            // 5. KARTU DESKRIPSI & CIRI FISIK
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
                    (j.notes != null && j.notes!.trim().isNotEmpty)
                        ? j.notes!
                        : 'Tidak ada deskripsi fisik tercatat.',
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

            // 6. KARTU WILAYAH PERSEBARAN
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
                            (j.distribution != null &&
                                    j.distribution!.trim().isNotEmpty)
                                ? j.distribution!
                                : 'Wilayah kepulauan Indonesia',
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
    );
  }

  Widget _buildLocalPhoto(String imagePath) {
    return CrossPlatformImage(
      path: imagePath,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      errorWidget: Container(
        color: AppColors.grey200,
        child: const Center(
          child: Icon(Icons.pets, size: 50, color: AppColors.grey500),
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
