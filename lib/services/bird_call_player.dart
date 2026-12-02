import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'bird_call_player_stub.dart'
    if (dart.library.js_interop) 'bird_call_player_web.dart'
    as platform;

class BirdCallPlayer {
  BirdCallPlayer()
    : _nativePlayer = kIsWeb ? null : AudioPlayer(),
      _webPlayer = platform.createBirdCallPlayer();

  static const playbackErrorMessage =
      'Rekaman suara gagal diputar. Coba lagi atau gunakan rekaman lain.';

  final AudioPlayer? _nativePlayer;
  final platform.BirdCallWebPlayer _webPlayer;

  Stream<PlayerState> get onPlayerStateChanged => kIsWeb
      ? _webPlayer.onPlayerStateChanged
      : _nativePlayer!.onPlayerStateChanged;

  Stream<Duration> get onDurationChanged =>
      kIsWeb ? _webPlayer.onDurationChanged : _nativePlayer!.onDurationChanged;

  Stream<Duration> get onPositionChanged =>
      kIsWeb ? _webPlayer.onPositionChanged : _nativePlayer!.onPositionChanged;

  Stream<void> get onPlayerComplete =>
      kIsWeb ? _webPlayer.onPlayerComplete : _nativePlayer!.onPlayerComplete;

  Stream<Object> get onError =>
      kIsWeb ? _webPlayer.onError : const Stream.empty();

  Future<void> play(String url) =>
      kIsWeb ? _webPlayer.play(url) : _nativePlayer!.play(UrlSource(url));

  Future<void> pause() => kIsWeb ? _webPlayer.pause() : _nativePlayer!.pause();

  Future<void> stop() => kIsWeb ? _webPlayer.stop() : _nativePlayer!.stop();

  Future<void> dispose() async {
    await _webPlayer.dispose();
    await _nativePlayer?.dispose();
  }
}
