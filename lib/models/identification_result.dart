/// Data hasil fitur Identifikasi: validitas foto, kecocokan burung, dan informasi spesies.
class IdentificationResult {
  final bool isBird;
  final bool isImageValid;
  final String? commonName;
  final String? scientificName;
  final String? conservationStatus;
  final String? bodyLength;
  final String? habitat;
  final String? diet;
  final String? distribution;
  final String? description;
  final String? rejectionReason;

  IdentificationResult({
    required this.isBird,
    required this.isImageValid,
    this.commonName,
    this.scientificName,
    this.conservationStatus,
    this.bodyLength,
    this.habitat,
    this.diet,
    this.distribution,
    this.description,
    this.rejectionReason,
  });

  /// Mengubah JSON dari Gemini menjadi hasil yang ditampilkan fitur Identifikasi.
  factory IdentificationResult.fromJson(Map<String, dynamic> json) {
    return IdentificationResult(
      isBird: json['is_bird'] ?? false,
      isImageValid: json['is_image_valid'] ?? false,
      commonName: json['common_name'],
      scientificName: json['scientific_name'],
      conservationStatus: json['conservation_status'],
      bodyLength: json['body_length'],
      habitat: json['habitat'],
      diet: json['diet'],
      distribution: json['distribution'],
      description: json['description'],
      rejectionReason: json['rejection_reason'],
    );
  }
}
