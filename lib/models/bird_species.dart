/// Data spesies burung yang dipakai fitur Katalog, Detail Spesies, dan Favorit.
class BirdSpecies {
  final int? id;
  final String commonName;
  final String? englishName;
  final String scientificName;
  final String? imageUrl;
  final String? conservationStatus;
  final String? wikipediaSummary;

  BirdSpecies({
    this.id,
    required this.commonName,
    this.englishName,
    required this.scientificName,
    this.imageUrl,
    this.conservationStatus,
    this.wikipediaSummary,
  });

  /// Mengubah respons taksonomi iNaturalist menjadi data untuk fitur-fitur tersebut.
  factory BirdSpecies.fromJson(Map<String, dynamic> json) {
    final defaultPhoto = json['default_photo'];
    String? photoUrl;
    if (defaultPhoto != null) {
      photoUrl = defaultPhoto['medium_url'] ?? defaultPhoto['url'];
      if (photoUrl != null && photoUrl.contains('square')) {
        photoUrl = photoUrl.replaceAll('square', 'medium');
      }
    }

    final conservation = json['conservation_status'];
    String? statusText;
    if (conservation != null) {
      final statusCode = conservation['status']?.toString().toUpperCase();
      final statusName = conservation['status_name']?.toString();
      if (statusCode != null && statusCode.isNotEmpty) {
        statusText = statusCode;
      } else if (statusName != null && statusName.isNotEmpty) {
        statusText = statusName;
      }
    }

    final rawCommon = json['preferred_common_name']?.toString().trim();
    final scientific = json['name']?.toString().trim() ?? 'Unknown';

    return BirdSpecies(
      id: json['id'] is int ? json['id'] : int.tryParse('${json['id']}'),
      commonName: (rawCommon != null && rawCommon.isNotEmpty)
          ? rawCommon
          : scientific,
      englishName: json['english_common_name']?.toString().trim(),
      scientificName: scientific,
      imageUrl: photoUrl,
      conservationStatus: statusText,
      wikipediaSummary: json['wikipedia_summary']?.toString(),
    );
  }
}
