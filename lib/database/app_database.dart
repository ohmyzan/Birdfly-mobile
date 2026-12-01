import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/observation_journal.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;

  AppDatabase._init();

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

  Future<int> insertJournal(ObservationJournal journal) async {
    final db = await instance.database;
    return await db.insert('observation_journal', journal.toMap());
  }

  Future<List<ObservationJournal>> getAllJournals() async {
    final db = await instance.database;
    final result = await db.query('observation_journal', orderBy: 'id DESC');
    return result.map((json) => ObservationJournal.fromMap(json)).toList();
  }

  Future<int> updateJournalFieldNotes(
    int id,
    String location,
    String userNotes,
  ) async {
    final db = await instance.database;
    return await db.update(
      'observation_journal',
      {'location': location, 'user_notes': userNotes},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteJournal(int id) async {
    final db = await instance.database;
    return await db.delete(
      'observation_journal',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Map<String, dynamic>> getProfile() async {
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

  Future<int> updateProfile(
    String name,
    String role,
    String? avatarPath,
  ) async {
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
    final db = await instance.database;
    await db.close();
    _database = null;
  }
}
