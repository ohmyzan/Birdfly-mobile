/// Data satu entri fitur Jurnal Observasi, termasuk foto, waktu, lokasi, dan catatan.
class ObservationJournal {
  final int? id;
  final String speciesName;
  final String scientificName;
  final String imagePath;
  final String date;
  final String? location;
  final String? notes;
  final String? userNotes;
  final String? conservationStatus;
  final String? bodyLength;
  final String? habitat;
  final String? diet;
  final String? distribution;

  ObservationJournal({
    this.id,
    required this.speciesName,
    required this.scientificName,
    required this.imagePath,
    required this.date,
    this.location,
    this.notes,
    this.userNotes,
    this.conservationStatus,
    this.bodyLength,
    this.habitat,
    this.diet,
    this.distribution,
  });

  /// Mengubah entri jurnal menjadi kolom-kolom yang dapat disimpan database lokal.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'species_name': speciesName,
      'scientific_name': scientificName,
      'image_path': imagePath,
      'date': date,
      'location': location,
      'notes': notes,
      'user_notes': userNotes,
      'conservation_status': conservationStatus,
      'body_length': bodyLength,
      'habitat': habitat,
      'diet': diet,
      'distribution': distribution,
    };
  }

  /// Memulihkan entri Jurnal Observasi dari satu baris hasil query database.
  factory ObservationJournal.fromMap(Map<String, dynamic> map) {
    return ObservationJournal(
      id: map['id'],
      speciesName: map['species_name'],
      scientificName: map['scientific_name'],
      imagePath: map['image_path'],
      date: map['date'],
      location: map['location'],
      notes: map['notes'],
      userNotes: map['user_notes'],
      conservationStatus: map['conservation_status'],
      bodyLength: map['body_length'],
      habitat: map['habitat'],
      diet: map['diet'],
      distribution: map['distribution'],
    );
  }
}
