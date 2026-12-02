import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../models/identification_result.dart';

/// Data pengayaan AI untuk fitur Detail Spesies, seperti ciri, habitat, dan konservasi.
class SpeciesEnrichmentData {
  final String conservationCode;
  final String conservationLabel;
  final String bodyLength;
  final String habitat;
  final String diet;
  final String distributionRegion;
  final String description;
  final List<String> traits;

  const SpeciesEnrichmentData({
    required this.conservationCode,
    required this.conservationLabel,
    required this.bodyLength,
    required this.habitat,
    required this.diet,
    required this.distributionRegion,
    required this.description,
    required this.traits,
  });

  factory SpeciesEnrichmentData.fromJson(Map<String, dynamic> json) {
    final rawTraits = json['traits'];
    final List<String> parsedTraits = rawTraits is List
        ? rawTraits.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : [];

    return SpeciesEnrichmentData(
      conservationCode: json['conservation_code']?.toString() ?? 'LC',
      conservationLabel:
          json['conservation_label']?.toString() ?? 'Risiko Rendah',
      bodyLength: json['body_length']?.toString() ?? '~20 - 30 cm (Dewasa)',
      habitat: json['habitat']?.toString() ?? 'Hutan & Lahan Basah',
      diet: json['diet']?.toString() ?? 'Serangga & Buah-buahan',
      distributionRegion:
          json['distribution_region']?.toString() ?? 'Wilayah Indonesia',
      description: json['description']?.toString() ?? '',
      traits: parsedTraits,
    );
  }
}

/// Layanan AI untuk fitur Identifikasi foto dan pengayaan informasi pada Detail Spesies.
class GeminiService {
  // Urutan prioritas: gemini-3.5-flash-lite di posisi pertama agar lebih cepat & stabil saat demo
  final List<String> _candidateModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
    'gemini-3.1-pro-preview',
  ];

  /// Mengambil daftar API key yang tersedia di .env (mendukung key cadangan saat presentasi)
  List<String> _getAvailableApiKeys() {
    final keys = <String>[];
    final primary = dotenv.env['GEMINI_API_KEY']?.trim() ?? '';
    final backup = dotenv.env['GEMINI_API_KEY_BACKUP']?.trim() ?? '';

    if (primary.isNotEmpty) keys.add(primary);
    if (backup.isNotEmpty && backup != primary) keys.add(backup);
    return keys;
  }

  /// Membersihkan respons AI agar teks JSON dapat diparsing oleh fitur identifikasi.
  String _cleanJsonString(String raw) {
    return raw
        .replaceAll(RegExp(r'^```json\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^```\s*', multiLine: true), '')
        .trim();
  }

  /// Mengambil spesifikasi lengkap & ciri khas spesies berbasis nama (tanpa gambar, cepat)
  /// Fitur Detail Spesies: meminta Gemini mengisi spesifikasi spesies berdasarkan namanya.
  Future<SpeciesEnrichmentData?> enrichSpeciesDetails({
    required String commonName,
    required String scientificName,
  }) async {
    final apiKeys = _getAvailableApiKeys();
    if (apiKeys.isEmpty) return null;

    final prompt =
        '''
Kamu adalah ahli ornitologi Indonesia. Berikan informasi ringkas dan akurat mengenai spesies burung "$commonName" ($scientificName).
Kembalikan JSON murni tanpa markdown dengan struktur persis berikut:
{
  "conservation_code": "Kode IUCN 2 huruf seperti LC, NT, VU, EN, atau CR",
  "conservation_label": "Arti kode IUCN dalam Bahasa Indonesia seperti Risiko Rendah, Rentan, Genting, atau Kritis",
  "body_length": "Perkiraan panjang tubuh dewasa singkat (contoh: ~25 cm (Dewasa))",
  "habitat": "Habitat utama singkat maksimal 3 kata (contoh: Lahan Basah & Hutan)",
  "diet": "Makanan utama singkat maksimal 3 kata (contoh: Ikan Kecil & Serangga)",
  "distribution_region": "Wilayah persebaran utama di Indonesia singkat (contoh: Pulau Jawa & Bali)",
  "description": "Deskripsi ciri fisik utama dan perilaku khas burung ini dalam Bahasa Indonesia (3 kalimat padat)",
  "traits": ["Ciri khas 1 maksimal 3 kata", "Ciri khas 2 maksimal 3 kata", "Status menetap/migran"]
}
''';

    for (final apiKey in apiKeys) {
      for (final model in _candidateModels) {
        final url =
            'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey';
        try {
          final response = await http
              .post(
                Uri.parse(url),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  "contents": [
                    {
                      "parts": [
                        {"text": prompt},
                      ],
                    },
                  ],
                  "generationConfig": {
                    "response_mime_type": "application/json",
                  },
                }),
              )
              .timeout(const Duration(seconds: 25));

          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            final rawText = data['candidates'][0]['content']['parts'][0]['text']
                .toString();
            final jsonMap = jsonDecode(_cleanJsonString(rawText));
            return SpeciesEnrichmentData.fromJson(jsonMap);
          }
        } catch (e) {
          debugPrint('Enrich fallback dari $model: $e');
        }
      }
    }
    return null;
  }

  /// Fitur Identifikasi: menganalisis foto dan menghasilkan data burung/validasi dalam JSON.
  Future<IdentificationResult> analyzeImage(Uint8List imageBytes) async {
    final apiKeys = _getAvailableApiKeys();

    if (apiKeys.isEmpty) {
      return IdentificationResult(
        isBird: false,
        isImageValid: false,
        rejectionReason: 'API Key Gemini tidak ditemukan di berkas .env.',
      );
    }

    try {
      final base64Image = base64Encode(imageBytes);

      final prompt = '''
Analisis gambar ini. Kamu adalah ahli ornitologi yang memahami spesies burung di Indonesia.

Identifikasi objek dalam gambar dan kembalikan data dalam format JSON murni tanpa tambahan teks, markdown, atau code block.

Gunakan struktur JSON berikut secara persis:

{
  "is_bird": true,
  "is_image_valid": true,
  "common_name": "Nama umum spesies burung dalam Bahasa Indonesia",
  "scientific_name": "Nama Latin atau ilmiah spesies",
  "conservation_status": "Status konservasi IUCN, misalnya LC (Risiko Rendah), NT (Hampir Terancam), VU (Rentan), EN (Genting), atau CR (Kritis)",
  "body_length": "Perkiraan panjang tubuh burung dewasa dalam cm",
  "habitat": "Habitat utama burung dalam Bahasa Indonesia",
  "diet": "Makanan utama burung dalam Bahasa Indonesia",
  "distribution": "Wilayah persebaran burung di Indonesia secara ringkas",
  "description": "Deskripsi ciri fisik dan karakteristik utama burung dalam Bahasa Indonesia",
  "rejection_reason": "Alasan jika objek bukan burung atau gambar tidak cukup jelas"
}

Ketentuan analisis:
1. Semua informasi harus menggunakan Bahasa Indonesia, kecuali nama ilmiah.
2. Jika objek bukan burung, isi "is_bird" dengan false dan jelaskan alasannya pada "rejection_reason".
3. Jika gambar terlalu buram atau tidak jelas untuk identifikasi, isi "is_image_valid" dengan false.
4. Jika gambar bukan burung atau tidak dapat diidentifikasi, jangan mengarang informasi spesies.
5. Gunakan status konservasi berdasarkan kategori IUCN yang diketahui. Jika tidak yakin, tuliskan "Tidak diketahui".
6. Panjang tubuh merupakan perkiraan ukuran burung dewasa, bukan ukuran burung pada foto.
7. Jelaskan habitat, makanan utama, dan persebaran secara ringkas dan relevan dengan spesies yang diidentifikasi.
8. Untuk informasi persebaran, prioritaskan wilayah Indonesia. Jika spesies tidak ditemukan di Indonesia, jelaskan persebaran aslinya secara jujur.
9. Pastikan seluruh properti JSON tersedia. Gunakan string kosong jika informasi tidak tersedia.
10. Jangan menambahkan komentar atau teks di luar objek JSON.
''';

      String lastErrorMessage = 'Gagal terhubung ke server Gemini.';

      for (int keyIdx = 0; keyIdx < apiKeys.length; keyIdx++) {
        final apiKey = apiKeys[keyIdx];

        for (final model in _candidateModels) {
          final url =
              'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey';

          for (int attempt = 0; attempt < 2; attempt++) {
            if (attempt > 0) {
              await Future.delayed(Duration(milliseconds: 1200 * attempt));
            }

            try {
              final response = await http
                  .post(
                    Uri.parse(url),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({
                      "contents": [
                        {
                          "parts": [
                            {"text": prompt},
                            {
                              "inline_data": {
                                "mime_type": "image/jpeg",
                                "data": base64Image,
                              },
                            },
                          ],
                        },
                      ],
                      "generationConfig": {
                        "response_mime_type": "application/json",
                      },
                    }),
                  )
                  .timeout(const Duration(seconds: 30));

              if (response.statusCode == 200) {
                final data = jsonDecode(response.body);
                final rawText =
                    data['candidates'][0]['content']['parts'][0]['text']
                        .toString();

                final jsonMap = jsonDecode(_cleanJsonString(rawText));
                return IdentificationResult.fromJson(jsonMap);
              }

              final errBody = jsonDecode(response.body);
              final apiErrMsg =
                  errBody['error']?['message']?.toString() ??
                  'Status HTTP ${response.statusCode}';
              debugPrint(
                'Gemini [Key ${keyIdx + 1}] ($model, percobaan ${attempt + 1}) gagal [${response.statusCode}]: $apiErrMsg',
              );

              lastErrorMessage = apiErrMsg;

              // Ulangi hanya jika 503 (High Demand) atau 429 (Rate Limit). Jika 404, langsung pindah model.
              if (response.statusCode != 503 && response.statusCode != 429) {
                break;
              }
            } on TimeoutException {
              lastErrorMessage =
                  'Koneksi ke server AI habis waktu (timeout). Periksa sinyal internet.';
            } on SocketException {
              lastErrorMessage =
                  'Tidak ada koneksi internet atau jaringan terputus.';
            } on http.ClientException {
              lastErrorMessage =
                  'Koneksi jaringan terputus saat mengunggah gambar. Silakan coba lagi.';
            }
          }
        }
      }

      return IdentificationResult(
        isBird: false,
        isImageValid: false,
        rejectionReason: 'Gagal terhubung ke Gemini API: $lastErrorMessage',
      );
    } catch (e) {
      final cleanError = e.toString().replaceAll(
        RegExp(r'uri=https?:\/\/[^\s,]+'),
        '',
      );
      return IdentificationResult(
        isBird: false,
        isImageValid: false,
        rejectionReason: 'Terjadi kesalahan sistem: $cleanError',
      );
    }
  }
}
