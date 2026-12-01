import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../models/bird_species.dart';

class FavoriteBird {
  final String scientificName;
  final String commonName;
  final String? imageUrl;
  final String? conservationStatus;

  const FavoriteBird({
    required this.scientificName,
    required this.commonName,
    this.imageUrl,
    this.conservationStatus,
  });

  Map<String, dynamic> toJson() => {
    'scientificName': scientificName,
    'commonName': commonName,
    'imageUrl': imageUrl,
    'conservationStatus': conservationStatus,
  };

  factory FavoriteBird.fromJson(Map<String, dynamic> json) {
    return FavoriteBird(
      scientificName: (json['scientificName'] ?? '').toString(),
      commonName: (json['commonName'] ?? '').toString(),
      imageUrl: json['imageUrl']?.toString(),
      conservationStatus: json['conservationStatus']?.toString(),
    );
  }
}

class FavoriteService {
  FavoriteService._();
  static final FavoriteService instance = FavoriteService._();

  final ValueNotifier<List<FavoriteBird>> favoritesNotifier =
      ValueNotifier<List<FavoriteBird>>([]);

  bool _isInitialized = false;

  Future<File> _getStorageFile() async {
    final dbDir = await getDatabasesPath();
    return File('$dbDir/favorite_species.json');
  }

  Future<void> init() async {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      final file = await _getStorageFile();
      if (await file.exists()) {
        final raw = await file.readAsString();
        final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
        favoritesNotifier.value = decoded
            .map((e) => FavoriteBird.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      favoritesNotifier.value = [];
    }
  }

  Future<void> _persist() async {
    try {
      final file = await _getStorageFile();
      final encoded = jsonEncode(
        favoritesNotifier.value.map((e) => e.toJson()).toList(),
      );
      await file.writeAsString(encoded);
    } catch (_) {}
  }

  bool isFavorite(String scientificName) {
    return favoritesNotifier.value.any(
      (item) => item.scientificName == scientificName,
    );
  }

  Future<bool> toggleFavorite(BirdSpecies bird) async {
    await init();
    final current = List<FavoriteBird>.from(favoritesNotifier.value);
    final index = current.indexWhere(
      (item) => item.scientificName == bird.scientificName,
    );

    final bool added;
    if (index >= 0) {
      current.removeAt(index);
      added = false;
    } else {
      current.insert(
        0,
        FavoriteBird(
          scientificName: bird.scientificName,
          commonName: bird.commonName,
          imageUrl: bird.imageUrl,
          conservationStatus: bird.conservationStatus,
        ),
      );
      added = true;
    }

    favoritesNotifier.value = current;
    await _persist();
    return added;
  }

  Future<void> removeFavorite(String scientificName) async {
    await init();
    final current = List<FavoriteBird>.from(favoritesNotifier.value)
      ..removeWhere((item) => item.scientificName == scientificName);
    favoritesNotifier.value = current;
    await _persist();
  }
}
