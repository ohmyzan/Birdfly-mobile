import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/bird_species.dart';

/// Hasil pencarian audio iNaturalist untuk kontrol pemutar pada halaman spesies/jurnal.
class BirdAudioData {
  final String audioUrl;
  final String attribution;

  const BirdAudioData({required this.audioUrl, required this.attribution});
}

/// Layanan data eksternal untuk fitur Katalog, pencocokan spesies, dan rekaman suara.
class INaturalistService {
  static const String _baseUrl = 'https://api.inaturalist.org/v1';
  static const int _indonesiaPlaceId = 6966;

  /// Mencari detail spesies berdasarkan nama ilmiah hasil prediksi Gemini
  /// Fitur Identifikasi/Detail Spesies: mencocokkan nama ilmiah ke ID dan nama takson.
  Future<BirdSpecies?> searchByScientificName(String scientificName) async {
    try {
      final uri = Uri.parse(
        '$_baseUrl/taxa?q=${Uri.encodeComponent(scientificName)}&rank=species&locale=id&per_page=1',
      );

      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final results = data['results'] as List;

        if (results.isNotEmpty) {
          return BirdSpecies.fromJson(results.first);
        }
      }
      return null;
    } catch (e) {
      debugPrint('Error memanggil iNaturalist API: $e');
      return null;
    }
  }

  /// Mengambil daftar spesies burung wilayah Indonesia dengan nama lokal
  /// Fitur Katalog dan Jelajah: mengambil satu halaman spesies burung di Indonesia.
  Future<List<BirdSpecies>> fetchBirdCatalog({
    String query = '',
    int page = 1,
  }) async {
    try {
      final String endpoint = query.isEmpty
          ? '$_baseUrl/taxa?taxon_id=3&place_id=$_indonesiaPlaceId&rank=species&locale=id&per_page=30&page=$page'
          : '$_baseUrl/taxa?taxon_id=3&place_id=$_indonesiaPlaceId&q=${Uri.encodeComponent(query)}&rank=species&locale=id&per_page=30&page=$page';

      final response = await http.get(Uri.parse(endpoint));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final results = data['results'] as List;

        final localizedResults = results.where((item) {
          final commonName =
              item['preferred_common_name']?.toString().trim() ?? '';
          final scientificName = item['name']?.toString().trim() ?? '';
          return commonName.isNotEmpty &&
              commonName.toLowerCase() != scientificName.toLowerCase();
        }).toList();

        final finalResults = (localizedResults.isEmpty && query.isNotEmpty)
            ? results
            : localizedResults;

        return finalResults.map((json) => BirdSpecies.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      debugPrint('Error mengambil katalog iNaturalist: $e');
      return [];
    }
  }

  /// Mengambil rekaman suara burung (Bird Call) dari observasi iNaturalist
  /// Fitur audio spesies/jurnal: mencari URL rekaman burung dari observasi iNaturalist.
  Future<BirdAudioData?> fetchBirdCallAudio(int taxonId) async {
    try {
      final uri = Uri.parse(
        '$_baseUrl/observations?taxon_id=$taxonId&sounds=true&per_page=5&order_by=votes',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final results = data['results'] as List? ?? [];
        final candidates = <BirdAudioData>[];

        for (final obs in results) {
          final sounds = obs['sounds'] as List? ?? [];
          for (final sound in sounds) {
            final fileUrl = sound['file_url']?.toString().trim() ?? '';
            if (fileUrl.startsWith('http')) {
              final parsedUrl = Uri.tryParse(fileUrl);
              if (parsedUrl == null) continue;

              final observer = obs['user']?['name']?.toString().trim();
              candidates.add(
                BirdAudioData(
                  audioUrl: kIsWeb && parsedUrl.scheme == 'http'
                      ? parsedUrl.replace(scheme: 'https').toString()
                      : fileUrl,
                  attribution: (observer != null && observer.isNotEmpty)
                      ? 'Rekaman lapangan oleh $observer'
                      : 'Rekaman suara lapangan iNaturalist',
                ),
              );
            }
          }
        }

        if (candidates.isEmpty) return null;
        if (!kIsWeb) return candidates.first;

        var selected = candidates.first;
        for (final candidate in candidates.skip(1)) {
          if (_browserAudioFormatPriority(candidate.audioUrl) <
              _browserAudioFormatPriority(selected.audioUrl)) {
            selected = candidate;
          }
        }
        return selected;
      }
      return null;
    } catch (e) {
      debugPrint('Error mengambil suara burung iNaturalist: $e');
      return null;
    }
  }

  int _browserAudioFormatPriority(String url) {
    final path = Uri.parse(url).path.toLowerCase();
    if (path.endsWith('.mp3')) return 0;
    if (path.endsWith('.ogg')) return 1;
    if (path.endsWith('.wav')) return 2;
    if (path.endsWith('.m4a')) return 3;
    return 4;
  }
}
