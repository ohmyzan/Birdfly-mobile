import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../database/app_database.dart';
import '../models/observation_journal.dart';
import '../widgets/cross_platform_image.dart';
import '../widgets/top_notification.dart';
import 'journal_detail_screen.dart';
import 'main_navigation_screen.dart';

/// Fitur Jurnal Observasi: menampilkan dan mengelola riwayat pengamatan lokal.
class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => JournalScreenState();
}

class JournalScreenState extends State<JournalScreen> {
  List<ObservationJournal> _journals = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    refreshJournals();
  }

  /// Fungsi publik agar dapat dipanggil dari MainNavigationScreen saat tab dipilih
  /// Mengambil ulang jurnal agar daftar mengikuti catatan yang baru ditambah atau diedit.
  Future<void> refreshJournals() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final data = await AppDatabase.instance.getAllJournals();
      if (!mounted) return;
      setState(() {
        _journals = data;
      });
    } catch (e) {
      debugPrint('Gagal memuat jurnal observasi: $e');
      if (!mounted) return;
      setState(() {
        _journals = [];
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openDetail(ObservationJournal journal) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => JournalDetailScreen(journal: journal),
      ),
    );
    refreshJournals();
  }

  /// Aksi Edit pada entri jurnal: membuka formulir lokasi dan catatan lapangan.
  void _showEditNotesDialog(ObservationJournal journal) {
    if (journal.id == null) return;

    final locationController = TextEditingController(
      text: journal.location ?? '',
    );
    final notesController = TextEditingController(
      text: journal.userNotes ?? '',
    );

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
                  labelText: 'Catatan Lapangan',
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
            onPressed: () async {
              await AppDatabase.instance.updateJournalFieldNotes(
                journal.id!,
                locationController.text.trim(),
                notesController.text.trim(),
              );
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              refreshJournals();
              if (!mounted) return;
              TopNotification.show(
                context,
                'Catatan lapangan berhasil diperbarui!',
              );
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

  /// Aksi Hapus pada entri jurnal: meminta persetujuan sebelum menghapus data lokal.
  void _confirmDeleteJournal(ObservationJournal journal) {
    if (journal.id == null) return;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Hapus Observasi?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Text(
          'Catatan pengamatan "${journal.speciesName}" akan dihapus permanen dari perangkat.',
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
              await AppDatabase.instance.deleteJournal(journal.id!);
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              refreshJournals();
              if (!mounted) return;
              TopNotification.show(context, 'Observasi berhasil dihapus.');
            },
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

  String _extractShortCode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'LC';
    final upper = raw.toUpperCase();
    for (final code in ['CR', 'EN', 'VU', 'NT', 'LC']) {
      if (upper.contains(code)) return code;
    }
    return 'LC';
  }

  _StatusPillStyle _getStatusPillStyle(String? rawStatus) {
    final code = _extractShortCode(rawStatus);
    final displayText = (rawStatus != null && rawStatus.trim().isNotEmpty)
        ? rawStatus.trim()
        : 'LC (Risiko Rendah)';

    if (code == 'CR' || code == 'EN' || code == 'VU' || code == 'NT') {
      return _StatusPillStyle(
        label: displayText,
        bgColor: AppColors.amberBackground,
        textColor: AppColors.nearThreatenedForeground,
        showShield: true,
      );
    }

    return _StatusPillStyle(
      label: displayText,
      bgColor: AppColors.blueBackground,
      textColor: AppColors.blueForeground,
      showShield: false,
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
          'Observasi',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 22,
            color: AppColors.textPrimary,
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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryGreen))
          : _journals.isEmpty
          ? _buildEmptyState(primaryGreen)
          : RefreshIndicator(
              onRefresh: refreshJournals,
              color: primaryGreen,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 105),
                itemCount: _journals.length,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final journal = _journals[index];
                  if (index == 0) {
                    return _buildFeaturedObservationCard(
                      journal,
                      softCardBg,
                      primaryGreen,
                    );
                  }
                  return _buildStandardObservationCard(
                    journal,
                    softCardBg,
                    primaryGreen,
                  );
                },
              ),
            ),
    );
  }

  /// Kartu Utama (Observasi Terbaru - Indeks 0)
  Widget _buildFeaturedObservationCard(
    ObservationJournal journal,
    Color softCardBg,
    Color primaryGreen,
  ) {
    final formattedDate = _formatIndonesianDate(journal.date);
    final hasLocation =
        journal.location != null && journal.location!.trim().isNotEmpty;
    final hasUserNotes =
        journal.userNotes != null && journal.userNotes!.trim().isNotEmpty;
    final statusCode = _extractShortCode(journal.conservationStatus);

    return InkWell(
      onTap: () => _openDetail(journal),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: softCardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.grey200),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 215,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildLocalImage(
                    journal.imagePath,
                    iconSize: 48,
                    alignment: Alignment.topCenter,
                  ),

                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: primaryGreen.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            color: AppColors.surface,
                            size: 14,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Teridentifikasi AI',
                            style: TextStyle(
                              color: AppColors.surface,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  Positioned(
                    top: 12,
                    right: 12,
                    child: GestureDetector(
                      onTap: () => _showEditNotesDialog(journal),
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
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 18, 12, 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            AppColors.black.withValues(alpha: 0.8),
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            color: AppColors.surface,
                            size: 14,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              formattedDate,
                              style: const TextStyle(
                                color: AppColors.surface,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'IUCN: $statusCode',
                              style: const TextStyle(
                                color: AppColors.surface,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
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

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              journal.speciesName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              journal.scientificName,
                              style: TextStyle(
                                fontSize: 13,
                                fontStyle: FontStyle.italic,
                                color: AppColors.grey600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Observasi #${journal.id ?? _journals.length}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.grey700,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (hasLocation) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: AppColors.grey600,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            journal.location!.trim(),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.grey700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],

                  if (hasUserNotes) ...[
                    const SizedBox(height: 8),
                    Text(
                      '"${journal.userNotes!.trim()}"',
                      style: const TextStyle(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        color: AppColors.textPrimary,
                        height: 1.35,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Kartu Daftar Observasi (Indeks 1 dst.)
  Widget _buildStandardObservationCard(
    ObservationJournal journal,
    Color softCardBg,
    Color primaryGreen,
  ) {
    final formattedDate = _formatIndonesianDate(journal.date);
    final statusPill = _getStatusPillStyle(journal.conservationStatus);
    final shortCode = _extractShortCode(journal.conservationStatus);
    final hasLocation =
        journal.location != null && journal.location!.trim().isNotEmpty;
    final hasUserNotes =
        journal.userNotes != null && journal.userNotes!.trim().isNotEmpty;

    return InkWell(
      onTap: () => _openDetail(journal),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: softCardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.grey200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 88,
                    height: 88,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildLocalImage(journal.imagePath, iconSize: 30),
                        Positioned(
                          bottom: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              shortCode,
                              style: const TextStyle(
                                color: AppColors.surface,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        journal.speciesName,
                        style: const TextStyle(
                          fontSize: 16.5,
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
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                          color: AppColors.grey600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 13,
                            color: AppColors.grey600,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              formattedDate,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.grey700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: statusPill.bgColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (statusPill.showShield) ...[
                              Icon(
                                Icons.verified_user_outlined,
                                size: 13,
                                color: statusPill.textColor,
                              ),
                              const SizedBox(width: 4),
                            ],
                            Flexible(
                              child: Text(
                                statusPill.label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: statusPill.textColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.grey700,
                    size: 20,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onSelected: (value) {
                    if (value == 'detail') {
                      _openDetail(journal);
                    } else if (value == 'edit') {
                      _showEditNotesDialog(journal);
                    } else if (value == 'delete') {
                      _confirmDeleteJournal(journal);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'detail',
                      child: Row(
                        children: [
                          Icon(Icons.visibility_outlined, size: 18),
                          SizedBox(width: 8),
                          Text('Lihat Detail'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_note_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Edit Catatan'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppColors.danger,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Hapus',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            if (hasLocation || hasUserNotes) const SizedBox(height: 10),

            if (hasLocation)
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: AppColors.grey600,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      journal.location!.trim(),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.grey700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),

            if (hasUserNotes) ...[
              const SizedBox(height: 6),
              Text(
                '"${journal.userNotes!.trim()}"',
                style: const TextStyle(
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  color: AppColors.textPrimary,
                  height: 1.35,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLocalImage(
    String imagePath, {
    required double iconSize,
    Alignment alignment = Alignment.center,
  }) {
    return CrossPlatformImage(
      path: imagePath,
      fit: BoxFit.cover,
      alignment: alignment,
      errorWidget: Container(
        color: AppColors.grey200,
        child: Icon(Icons.pets, color: AppColors.grey500, size: iconSize),
      ),
    );
  }

  Widget _buildEmptyState(Color primaryGreen) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: AppColors.softSurface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.menu_book_rounded,
                size: 40,
                color: primaryGreen,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum Ada Observasi',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Mulai identifikasi burung liar di sekitarmu dan simpan hasil pengamatan ke jurnal ini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.grey600,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => MainNavigationScreen.switchToTab(2),
              icon: const Icon(Icons.camera_alt_outlined, size: 18),
              label: const Text(
                'Mulai Identifikasi',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: AppColors.surface,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 13,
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
}

class _StatusPillStyle {
  final String label;
  final Color bgColor;
  final Color textColor;
  final bool showShield;

  const _StatusPillStyle({
    required this.label,
    required this.bgColor,
    required this.textColor,
    required this.showShield,
  });
}
