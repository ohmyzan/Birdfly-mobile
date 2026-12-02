import 'package:audioplayers/audioplayers.dart';

/// Stub untuk conditional import di platform non-web; pemutaran sebenarnya memakai pemutar native.
class BirdCallWebPlayer {
  Stream<PlayerState> get onPlayerStateChanged => const Stream.empty();
  Stream<Duration> get onDurationChanged => const Stream.empty();
  Stream<Duration> get onPositionChanged => const Stream.empty();
  Stream<void> get onPlayerComplete => const Stream.empty();
  Stream<Object> get onError => const Stream.empty();

  Future<void> play(String url) => Future.error(
    UnsupportedError('Browser audio playback is unavailable on this platform.'),
  );

  Future<void> pause() => Future.error(
    UnsupportedError('Browser audio playback is unavailable on this platform.'),
  );

  Future<void> stop() => Future.error(
    UnsupportedError('Browser audio playback is unavailable on this platform.'),
  );

  Future<void> dispose() async {}
}

BirdCallWebPlayer createBirdCallPlayer() => BirdCallWebPlayer();
