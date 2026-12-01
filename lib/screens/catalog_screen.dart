import 'dart:async';
import 'package:flutter/material.dart';

import '../models/bird_species.dart';
import '../services/favorite_service.dart';
import '../services/inaturalist_service.dart';
import '../widgets/top_notification.dart';
import 'species_detail_screen.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final INaturalistService _iNaturalistService = INaturalistService();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<BirdSpecies> _birds = [];

  Timer? _debounce;
  String _currentQuery = '';
  int _currentPage = 1;
  int _emptyBatchCount = 0;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    FavoriteService.instance.init();
    _fetchInitialBirds();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchInitialBirds({String query = ''}) async {
    setState(() {
      _currentQuery = query.trim();
      _currentPage = 1;
      _emptyBatchCount = 0;
      _hasMore = true;
      _isLoading = true;
      _isLoadingMore = false;
    });

    final results = await _iNaturalistService.fetchBirdCatalog(
      query: _currentQuery,
      page: 1,
    );

    if (!mounted) return;
    setState(() {
      _birds
        ..clear()
        ..addAll(results);
      _isLoading = false;
      if (results.isEmpty) {
        _hasMore = false;
      }
    });
  }

  Future<void> _loadMoreBirds() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;

    setState(() => _isLoadingMore = true);

    final nextPage = _currentPage + 1;
    final moreResults = await _iNaturalistService.fetchBirdCatalog(
      query: _currentQuery,
      page: nextPage,
    );

    if (!mounted) return;

    if (moreResults.isEmpty) {
      _emptyBatchCount++;
      _currentPage = nextPage;
      setState(() {
        _isLoadingMore = false;
        if (_emptyBatchCount >= 3) {
          _hasMore = false;
        }
      });
      return;
    }

    final existingNames = _birds.map((b) => b.scientificName).toSet();
    final uniqueNewBirds = moreResults
        .where((b) => !existingNames.contains(b.scientificName))
        .toList();

    setState(() {
      _emptyBatchCount = 0;
      _birds.addAll(uniqueNewBirds);
      _currentPage = nextPage;
      _isLoadingMore = false;
    });
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _fetchInitialBirds(query: value);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    FocusScope.of(context).unfocus();
    _fetchInitialBirds(query: '');
  }

  Future<void> _toggleFavorite(BirdSpecies bird) async {
    final added = await FavoriteService.instance.toggleFavorite(bird);
    if (!mounted) return;
    TopNotification.show(
      context,
      added
          ? '${bird.commonName} ditambahkan ke Spesies Favorit'
          : '${bird.commonName} dihapus dari Spesies Favorit',
    );
  }

  _StatusBadgeStyle? _getStatusBadge(String? rawStatus) {
    if (rawStatus == null || rawStatus.trim().isEmpty) return null;
    final upper = rawStatus.toUpperCase();

    if (upper.contains('CR')) {
      return const _StatusBadgeStyle(
        label: 'Kritis (CR)',
        bgColor: Color(0xFFFDECEA),
        textColor: Color(0xFFB71C1C),
      );
    }
    if (upper.contains('EN')) {
      return const _StatusBadgeStyle(
        label: 'Genting (EN)',
        bgColor: Color(0xFFFFF3E0),
        textColor: Color(0xFFE65100),
      );
    }
    if (upper.contains('VU')) {
      return const _StatusBadgeStyle(
        label: 'Rentan (VU)',
        bgColor: Color(0xFFFFF8E1),
        textColor: Color(0xFFB45309),
      );
    }
    if (upper.contains('NT')) {
      return const _StatusBadgeStyle(
        label: 'Hampir Terancam',
        bgColor: Color(0xFFFFF8E1),
        textColor: Color(0xFF92400E),
      );
    }
    if (upper.contains('LC')) {
      return const _StatusBadgeStyle(
        label: 'LC',
        bgColor: Color(0xFFE8F5E9),
        textColor: Color(0xFF1B5E20),
      );
    }
    return _StatusBadgeStyle(
      label: rawStatus,
      bgColor: const Color(0xFFF1F8E9),
      textColor: const Color(0xFF1B5E20),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1B5E20);
    const softFieldBg = Color(0xFFF3F5F2);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Katalog Burung',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 22,
            color: Colors.black87,
          ),
        ),
        backgroundColor: Colors.white,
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
                    color: Colors.black87,
                    size: 26,
                  ),
                  Positioned(
                    top: 2,
                    right: 3,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD32F2F),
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
      body: Column(
        children: [
          // Kolom Pencarian
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              onSubmitted: (val) {
                _debounce?.cancel();
                _fetchInitialBirds(query: val);
              },
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari nama burung atau spesies...',
                hintStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
                prefixIcon: Icon(Icons.search_rounded, color: Colors.grey[600]),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          color: Colors.grey[600],
                          size: 20,
                        ),
                        onPressed: _clearSearch,
                      )
                    : null,
                filled: true,
                fillColor: softFieldBg,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // Daftar Grid Infinite Scroll
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: primaryGreen),
                  )
                : _birds.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 52,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Spesies burung tidak ditemukan.',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ValueListenableBuilder<List<FavoriteBird>>(
                    valueListenable: FavoriteService.instance.favoritesNotifier,
                    builder: (context, favorites, _) {
                      final favoriteNames = favorites
                          .map((e) => e.scientificName)
                          .toSet();

                      return NotificationListener<ScrollNotification>(
                        onNotification: (ScrollNotification scrollInfo) {
                          if (scrollInfo.metrics.extentAfter < 350) {
                            _loadMoreBirds();
                          }
                          return false;
                        },
                        child: RefreshIndicator(
                          onRefresh: () =>
                              _fetchInitialBirds(query: _currentQuery),
                          color: primaryGreen,
                          child: CustomScrollView(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  16,
                                ),
                                sliver: SliverGrid(
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing: 14,
                                        mainAxisSpacing: 14,
                                        childAspectRatio: 0.74,
                                      ),
                                  delegate: SliverChildBuilderDelegate((
                                    context,
                                    index,
                                  ) {
                                    final bird = _birds[index];
                                    final isFav = favoriteNames.contains(
                                      bird.scientificName,
                                    );
                                    return _buildCatalogCard(
                                      bird,
                                      isFav,
                                      softFieldBg,
                                      primaryGreen,
                                    );
                                  }, childCount: _birds.length),
                                ),
                              ),
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    4,
                                    16,
                                    105,
                                  ),
                                  child: _isLoadingMore
                                      ? const Center(
                                          child: Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: 12,
                                            ),
                                            child: SizedBox(
                                              height: 24,
                                              width: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                                color: primaryGreen,
                                              ),
                                            ),
                                          ),
                                        )
                                      : !_hasMore
                                      ? Center(
                                          child: Text(
                                            'Semua spesies telah ditampilkan',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogCard(
    BirdSpecies bird,
    bool isFavorite,
    Color cardBg,
    Color primaryGreen,
  ) {
    final badge = _getStatusBadge(bird.conservationStatus);

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => SpeciesDetailScreen(species: bird),
          ),
        );
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey[200]!),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  bird.imageUrl != null
                      ? Image.network(
                          bird.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: Colors.grey[200],
                            child: const Icon(
                              Icons.pets,
                              color: Colors.grey,
                              size: 36,
                            ),
                          ),
                        )
                      : Container(
                          color: Colors.grey[200],
                          child: const Icon(
                            Icons.pets,
                            color: Colors.grey,
                            size: 36,
                          ),
                        ),

                  // Tombol Favorit Pojok Kanan Atas
                  Positioned(
                    top: 10,
                    right: 10,
                    child: GestureDetector(
                      onTap: () => _toggleFavorite(bird),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.88),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 18,
                          color: isFavorite
                              ? const Color(0xFFD32F2F)
                              : Colors.black87,
                        ),
                      ),
                    ),
                  ),

                  // Badge Status Konservasi Pojok Kiri Bawah Foto
                  if (badge != null)
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badge.bgColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badge.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: badge.textColor,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bird.commonName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    bird.scientificName,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey[600],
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
}

class _StatusBadgeStyle {
  final String label;
  final Color bgColor;
  final Color textColor;

  const _StatusBadgeStyle({
    required this.label,
    required this.bgColor,
    required this.textColor,
  });
}
