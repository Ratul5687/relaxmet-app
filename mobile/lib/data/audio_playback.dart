import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

/// Playback boundary so UI and tests do not depend on a native plugin.
abstract interface class AudioPlayback {
  Stream<Duration> get positions;
  Stream<Duration> get durations;
  Stream<bool> get playingChanges;

  Future<void> setAsset(String assetPath);
  Future<void> setUrl(String url);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> dispose();
}

class AudioPlayersPlayback implements AudioPlayback {
  AudioPlayersPlayback() : _player = AudioPlayer();

  final AudioPlayer _player;

  @override
  Stream<Duration> get positions => _player.onPositionChanged;

  @override
  Stream<Duration> get durations => _player.onDurationChanged;

  @override
  Stream<bool> get playingChanges =>
      _player.onPlayerStateChanged.map((state) => state == PlayerState.playing);

  @override
  Future<void> setAsset(String assetPath) async {
    await _player.stop();
    await _player.setSource(AssetSource(assetPath));
  }

  @override
  Future<void> setUrl(String url) async {
    await _player.stop();
    await _player.setSource(UrlSource(url));
  }

  @override
  Future<void> play() => _player.resume();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> dispose() => _player.dispose();
}

/// In-memory playback used by tests and previews.
class FakeAudioPlayback implements AudioPlayback {
  FakeAudioPlayback({this.knownDuration = const Duration(seconds: 20)});

  final Duration knownDuration;
  final _positions = StreamController<Duration>.broadcast();
  final _durations = StreamController<Duration>.broadcast();
  final _playing = StreamController<bool>.broadcast();

  String? loadedAsset;
  String? loadedUrl;
  bool isPlaying = false;
  int setAssetCalls = 0;
  int setUrlCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int seekCalls = 0;
  Future<void>? setAssetBarrier;
  Future<void>? setUrlBarrier;
  Object? error;

  @override
  Stream<Duration> get positions => _positions.stream;

  @override
  Stream<Duration> get durations => _durations.stream;

  @override
  Stream<bool> get playingChanges => _playing.stream;

  @override
  Future<void> setAsset(String assetPath) async {
    setAssetCalls++;
    _throwIfError();
    final barrier = setAssetBarrier;
    if (barrier != null) await barrier;
    loadedAsset = assetPath;
    _durations.add(knownDuration);
  }

  @override
  Future<void> setUrl(String url) async {
    setUrlCalls++;
    _throwIfError();
    final barrier = setUrlBarrier;
    if (barrier != null) await barrier;
    loadedUrl = url;
    _durations.add(knownDuration);
  }

  @override
  Future<void> play() async {
    _throwIfError();
    playCalls++;
    isPlaying = true;
    _playing.add(true);
  }

  @override
  Future<void> pause() async {
    _throwIfError();
    pauseCalls++;
    isPlaying = false;
    _playing.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    _throwIfError();
    seekCalls++;
    _positions.add(position);
  }

  @override
  Future<void> dispose() async {
    await _positions.close();
    await _durations.close();
    await _playing.close();
  }

  void emitPosition(Duration position) => _positions.add(position);

  void emitPlaying(bool value) => _playing.add(value);

  void _throwIfError() {
    final failure = error;
    if (failure != null) throw failure;
  }
}
