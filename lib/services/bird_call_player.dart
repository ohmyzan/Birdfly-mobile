import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'bird_call_player_stub.dart'
    if (dart.library.js_interop) 'bird_call_player_web.dart'
    as platform;

/// Pemutar rekaman suara burung untuk fitur detail spesies dan detail jurnal.
///
/// Memilih pemutar browser saat aplikasi berjalan di web dan pemutar
/// `audioplayers` pada platform lain, dengan kontrol serta status yang seragam.
class BirdCallPlayer {
  BirdCallPlayer()
    : _nativePlayer = kIsWeb ? null : AudioPlayer(),
      _webPlayer = platform.createBirdCallPlayer();

  /// Pesan yang ditampilkan jika rekaman suara tidak dapat diputar.
  static const playbackErrorMessage =
      'Rekaman suara gagal diputar. Coba lagi atau gunakan rekaman lain.';

  final AudioPlayer? _nativePlayer;
  final platform.BirdCallWebPlayer _webPlayer;

  /// Memberi tahu layar saat status pemutaran berubah, seperti diputar atau jeda.
  Stream<PlayerState> get onPlayerStateChanged => kIsWeb
      ? _webPlayer.onPlayerStateChanged
      : _nativePlayer!.onPlayerStateChanged;

  /// Memberi tahu layar durasi total rekaman setelah tersedia.
  Stream<Duration> get onDurationChanged =>
      kIsWeb ? _webPlayer.onDurationChanged : _nativePlayer!.onDurationChanged;

  /// Memberi tahu layar posisi pemutaran untuk memperbarui indikator progres.
  Stream<Duration> get onPositionChanged =>
      kIsWeb ? _webPlayer.onPositionChanged : _nativePlayer!.onPositionChanged;

  /// Memberi tahu layar ketika rekaman selesai diputar.
  Stream<void> get onPlayerComplete =>
      kIsWeb ? _webPlayer.onPlayerComplete : _nativePlayer!.onPlayerComplete;

  /// Meneruskan kejadian error dari implementasi pemutar yang mendukungnya.
  Stream<Object> get onError =>
      kIsWeb ? _webPlayer.onError : const Stream.empty();

  /// Memutar rekaman burung dari URL yang diberikan.
  Future<void> play(String url) =>
      kIsWeb ? _webPlayer.play(url) : _nativePlayer!.play(UrlSource(url));

  /// Menjeda rekaman yang sedang diputar.
  Future<void> pause() => kIsWeb ? _webPlayer.pause() : _nativePlayer!.pause();

  /// Menghentikan rekaman yang sedang diputar.
  Future<void> stop() => kIsWeb ? _webPlayer.stop() : _nativePlayer!.stop();

  /// Melepas pemutar dan sumber daya audio saat layar tidak lagi menggunakannya.
  Future<void> dispose() async {
    await _webPlayer.dispose();
    await _nativePlayer?.dispose();
  }
}
