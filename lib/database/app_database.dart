import 'dart:async';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/observation_journal.dart';

/// Penyimpanan lokal untuk fitur Jurnal Observasi dan Profil pengguna.
/// Di web, data sesi disimpan sementara di memori karena SQLite tidak digunakan.
class AppDatabase {
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;

  static const bool _isWeb = bool.fromEnvironment('dart.library.js_util');

  // Penyimpanan fallback in-memory khusus Flutter Web (Chrome)
  final List<ObservationJournal> _webJournals = [];
  int _webAutoIncrementId = 1;
  Map<String, dynamic> _webProfile = {
    'id': 1,
    'name': 'Pengguna BirdFly',
    'role': 'Pengamat Burung Pemula',
    'avatar_path': null,
  };

  AppDatabase._init();

  /// Membuka koneksi SQLite saat fitur jurnal atau profil perlu mengakses data.
  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initDB('birdfly.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 3,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  /// Menyiapkan tabel Jurnal Observasi beserta tabel Profil pengguna saat instalasi awal.
  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE observation_journal (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        species_name TEXT NOT NULL,
        scientific_name TEXT NOT NULL,
        image_path TEXT NOT NULL,
        date TEXT NOT NULL,
        location TEXT,
        notes TEXT,
        user_notes TEXT,
        conservation_status TEXT,
        body_length TEXT,
        habitat TEXT,
        diet TEXT,
        distribution TEXT
      )
    ''');

    await _ensureProfile(db);
  }

  /// Memperbarui skema jurnal agar catatan lama tetap kompatibel setelah versi aplikasi berubah.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    final columnsInfo = await db.rawQuery(
      'PRAGMA table_info(observation_journal)',
    );
    final existingColumns = columnsInfo
        .map((col) => col['name'] as String)
        .toSet();

    final requiredColumns = <String, String>{
      'location': 'TEXT',
      'notes': 'TEXT',
      'user_notes': 'TEXT',
      'conservation_status': 'TEXT',
      'body_length': 'TEXT',
      'habitat': 'TEXT',
      'diet': 'TEXT',
      'distribution': 'TEXT',
    };

    for (final entry in requiredColumns.entries) {
      if (!existingColumns.contains(entry.key)) {
        await db.execute(
          'ALTER TABLE observation_journal ADD COLUMN ${entry.key} ${entry.value}',
        );
      }
    }

    await _ensureProfile(db);
  }

  /// Menyiapkan data Profil pengguna dan membuat profil bawaan jika belum ada.
  Future<void> _ensureProfile(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        name TEXT NOT NULL,
        role TEXT NOT NULL,
        avatar_path TEXT
      )
    ''');
    await db.insert('user_profile', {
      'id': 1,
      'name': 'Pengguna BirdFly',
      'role': 'Pengamat Burung Pemula',
      'avatar_path': null,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// Fitur Jurnal Observasi: menyimpan hasil identifikasi baru beserta detail pengamatannya.
  Future<int> insertJournal(ObservationJournal journal) async {
    if (_isWeb) {
      final newId = _webAutoIncrementId++;
      final map = journal.toMap();
      map['id'] = newId;
      _webJournals.insert(0, ObservationJournal.fromMap(map));
      return newId;
    }

    final db = await instance.database;
    return await db.insert('observation_journal', journal.toMap());
  }

  /// Fitur Jurnal Observasi: memuat semua catatan dengan data terbaru di urutan pertama.
  Future<List<ObservationJournal>> getAllJournals() async {
    if (_isWeb) {
      return List<ObservationJournal>.from(_webJournals);
    }

    final db = await instance.database;
    final result = await db.query('observation_journal', orderBy: 'id DESC');
    return result.map((json) => ObservationJournal.fromMap(json)).toList();
  }

  /// Fitur Jurnal Observasi: menyimpan perubahan lokasi dan catatan lapangan pengguna.
  Future<int> updateJournalFieldNotes(
    int id,
    String location,
    String userNotes,
  ) async {
    if (_isWeb) {
      final idx = _webJournals.indexWhere((j) => j.id == id);
      if (idx != -1) {
        final map = _webJournals[idx].toMap();
        map['id'] = id;
        map['location'] = location;
        map['user_notes'] = userNotes;
        _webJournals[idx] = ObservationJournal.fromMap(map);
        return 1;
      }
      return 0;
    }

    final db = await instance.database;
    return await db.update(
      'observation_journal',
      {'location': location, 'user_notes': userNotes},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Fitur Jurnal Observasi: menghapus satu catatan berdasarkan ID lokalnya.
  Future<int> deleteJournal(int id) async {
    if (_isWeb) {
      final initialLength = _webJournals.length;
      _webJournals.removeWhere((j) => j.id == id);
      return initialLength == _webJournals.length ? 0 : 1;
    }

    final db = await instance.database;
    return await db.delete(
      'observation_journal',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Fitur Profil: memuat nama, peran, dan foto pengguna dari penyimpanan lokal.
  Future<Map<String, dynamic>> getProfile() async {
    if (_isWeb) {
      return Map<String, dynamic>.from(_webProfile);
    }

    final db = await instance.database;
    await _ensureProfile(db);
    final result = await db.query(
      'user_profile',
      where: 'id = ?',
      whereArgs: [1],
    );

    if (result.isNotEmpty) {
      return result.first;
    }

    return {
      'id': 1,
      'name': 'Pengguna BirdFly',
      'role': 'Pengamat Burung Pemula',
      'avatar_path': null,
    };
  }

  /// Fitur Profil: menyimpan perubahan nama, peran, dan lokasi foto profil.
  Future<int> updateProfile(
    String name,
    String role,
    String? avatarPath,
  ) async {
    if (_isWeb) {
      _webProfile = {
        'id': 1,
        'name': name,
        'role': role,
        'avatar_path': avatarPath,
      };
      return 1;
    }

    final db = await instance.database;
    await _ensureProfile(db);
    return await db.update(
      'user_profile',
      {'name': name, 'role': role, 'avatar_path': avatarPath},
      where: 'id = ?',
      whereArgs: [1],
    );
  }

  Future<void> close() async {
    if (_isWeb) return;
    final db = await instance.database;
    await db.close();
    _database = null;
  }
}
