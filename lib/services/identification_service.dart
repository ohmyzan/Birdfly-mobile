import 'dart:typed_data';
import 'gemini_service.dart';
import 'inaturalist_service.dart';
import '../models/identification_result.dart';
import '../models/bird_species.dart';

/// Paket keluaran fitur Identifikasi: hasil analisis Gemini dan detail takson iNaturalist.
class FullIdentificationData {
  final IdentificationResult geminiResult;
  final BirdSpecies? speciesDetails;

  FullIdentificationData({required this.geminiResult, this.speciesDetails});
}

/// Orkestrator fitur Identifikasi yang menghubungkan analisis foto dan pencarian taksonomi.
class IdentificationService {
  final GeminiService _geminiService = GeminiService();
  final INaturalistService _iNaturalistService = INaturalistService();

  /// Menjalankan Gemini terlebih dahulu, lalu mencari takson iNaturalist jika foto valid.
  Future<FullIdentificationData> processIdentification(
    Uint8List imageBytes,
  ) async {
    // 1. Analisis foto menggunakan Gemini API
    final geminiResult = await _geminiService.analyzeImage(imageBytes);

    // 2. Jika bukan burung atau foto tidak valid, kembalikan hasil penolakan
    if (!geminiResult.isBird ||
        !geminiResult.isImageValid ||
        geminiResult.scientificName == null) {
      return FullIdentificationData(geminiResult: geminiResult);
    }

    // 3. Ambil data taksonomi pendukung dari iNaturalist API
    final speciesDetails = await _iNaturalistService.searchByScientificName(
      geminiResult.scientificName!,
    );

    return FullIdentificationData(
      geminiResult: geminiResult,
      speciesDetails: speciesDetails,
    );
  }
}
