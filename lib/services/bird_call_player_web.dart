import 'dart:async';
import 'dart:js_interop';

import 'package:audioplayers/audioplayers.dart';
import 'package:web/web.dart' as web;

/// Implementasi fitur pemutar suara burung untuk web menggunakan elemen audio browser.
class BirdCallWebPlayer {
  final StreamController<PlayerState> _stateChanges =
      StreamController<PlayerState>.broadcast();
  final StreamController<Duration> _durationChanges =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _positionChanges =
      StreamController<Duration>.broadcast();
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();
  final List<({String type, JSFunction callback})> _listeners = [];

  web.HTMLAudioElement? _audio;
  Completer<void>? _playStarted;

  Stream<PlayerState> get onPlayerStateChanged => _stateChanges.stream;
  Stream<Duration> get onDurationChanged => _durationChanges.stream;
  Stream<Duration> get onPositionChanged => _positionChanges.stream;
  Stream<void> get onPlayerComplete => _completed.stream;
  Stream<Object> get onError => _errors.stream;

  /// Memuat rekaman, memasang listener audio, lalu menunggu event mulai diputar.
  Future<void> play(String url) async {
    var audio = _audio;
    if (audio == null || audio.src != url || audio.error != null) {
      _releaseAudio();
      audio = web.HTMLAudioElement()
        ..src = url
        ..preload = 'metadata';
      _audio = audio;
      _attachListeners(audio);
    } else if (audio.ended) {
      audio.currentTime = 0;
    }

    final playStarted = Completer<void>();
    _playStarted = playStarted;

    try {
      await Future.wait<void>([
        audio.play().toDart,
        playStarted.future,
      ]).timeout(const Duration(seconds: 20));
    } catch (_) {
      if (identical(_audio, audio)) {
        _releaseAudio();
      }
      rethrow;
    } finally {
      if (identical(_playStarted, playStarted)) {
        _playStarted = null;
      }
    }
  }

  Future<void> pause() async {
    _audio?.pause();
  }

  Future<void> stop() async {
    final audio = _audio;
    if (audio == null) return;
    audio.pause();
    if (audio.duration.isFinite) {
      audio.currentTime = 0;
    }
    _positionChanges.add(Duration.zero);
    _stateChanges.add(PlayerState.stopped);
  }

  Future<void> dispose() async {
    _releaseAudio();
    await _stateChanges.close();
    await _durationChanges.close();
    await _positionChanges.close();
    await _completed.close();
    await _errors.close();
  }

  void _attachListeners(web.HTMLAudioElement audio) {
    _listen(audio, 'playing', (_) {
      _stateChanges.add(PlayerState.playing);
      final completer = _playStarted;
      if (completer != null && !completer.isCompleted) {
        completer.complete();
      }
    });
    _listen(audio, 'pause', (_) {
      if (!audio.ended && audio.error == null) {
        _stateChanges.add(PlayerState.paused);
      }
    });
    _listen(audio, 'loadedmetadata', (_) => _publishDuration(audio));
    _listen(audio, 'durationchange', (_) => _publishDuration(audio));
    _listen(audio, 'timeupdate', (_) => _publishPosition(audio));
    _listen(audio, 'ended', (_) {
      _stateChanges.add(PlayerState.stopped);
      _positionChanges.add(Duration.zero);
      _completed.add(null);
    });
    _listen(audio, 'error', (_) {
      final error = StateError(
        'Browser media error (code ${audio.error?.code ?? 0}).',
      );
      _stateChanges.add(PlayerState.stopped);
      final completer = _playStarted;
      if (completer != null && !completer.isCompleted) {
        completer.completeError(error);
      } else {
        _errors.add(error);
      }
    });
  }

  void _listen(
    web.HTMLAudioElement audio,
    String type,
    void Function(web.Event) handler,
  ) {
    final callback = handler.toJS;
    audio.addEventListener(type, callback);
    _listeners.add((type: type, callback: callback));
  }

  void _publishDuration(web.HTMLAudioElement audio) {
    if (audio.duration.isFinite && audio.duration >= 0) {
      _durationChanges.add(
        Duration(microseconds: (audio.duration * 1000000).round()),
      );
    }
  }

  void _publishPosition(web.HTMLAudioElement audio) {
    if (audio.currentTime.isFinite && audio.currentTime >= 0) {
      _positionChanges.add(
        Duration(microseconds: (audio.currentTime * 1000000).round()),
      );
    }
  }

  void _releaseAudio() {
    final audio = _audio;
    if (audio == null) return;

    for (final listener in _listeners) {
      audio.removeEventListener(listener.type, listener.callback);
    }
    _listeners.clear();
    audio.pause();
    audio.removeAttribute('src');
    audio.load();
    audio.remove();
    _audio = null;
  }
}

BirdCallWebPlayer createBirdCallPlayer() => BirdCallWebPlayer();
