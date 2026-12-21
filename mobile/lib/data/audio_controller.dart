import 'dart:async';

import 'package:flutter/foundation.dart';

import 'audio_catalog.dart';
import 'audio_playback.dart';
import 'local_store.dart';

class AudioController extends ChangeNotifier {
  AudioController({required LocalStore store, required AudioPlayback playback})
    : _store = store,
      _playback = playback {
    _positionSub = _playback.positions.listen(_onPosition);
    _durationSub = _playback.durations.listen(_onDuration);
    _playingSub = _playback.playingChanges.listen(_onPlaying);
  }

  factory AudioController.preview({
    LocalStore? store,
    AudioPlayback? playback,
  }) {
    return AudioController(
      store: store ?? MemoryStore(),
      playback: playback ?? FakeAudioPlayback(),
    );
  }

  static const _favoritesKey = 'audio_favorites_v1';
  static const _recentsKey = 'audio_recents_v1';

  final LocalStore _store;
  final AudioPlayback _playback;

  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<Duration> _durationSub;
  late final StreamSubscription<bool> _playingSub;

  AudioTrack? _current;
  bool _isPlaying = false;
  bool _isLoading = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  String? _notice;
  final Set<String> _favorites = {};
  final List<String> _recents = [];
  List<AudioTrack> _remoteTracks = const [];
  String _remoteSignature = '';

  List<AudioTrack> get tracks {
    final merged = <String, AudioTrack>{
      for (final track in demoAudioCatalog) track.id: track,
    };
    for (final track in _remoteTracks) {
      merged[track.id] = track;
    }
    return List.unmodifiable(merged.values);
  }

  AudioTrack? get current => _current;
  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  Duration get position => _position;
  Duration get duration => _duration;
  String? get notice => _notice;
  Set<String> get favorites => Set.unmodifiable(_favorites);
  List<AudioTrack> get recentTracks =>
      _recents.map(_trackById).whereType<AudioTrack>().toList(growable: false);

  bool isFavorite(AudioTrack track) => _favorites.contains(track.id);

  /// Premium audio stays locked until a payment provider is approved.
  bool canPlay(AudioTrack track) => !track.premium;

  Future<void> initialize() async {
    _favorites.addAll(_split(_store.getString(_favoritesKey)));
    _recents.addAll(_split(_store.getString(_recentsKey)));
    notifyListeners();
  }

  void setRemoteTracks(Iterable<AudioTrack> remoteTracks) {
    final next = List<AudioTrack>.unmodifiable(remoteTracks);
    final signature = next.map(_signature).join('|');
    if (signature == _remoteSignature) return;
    _remoteTracks = next;
    _remoteSignature = signature;
    final current = _current;
    if (current != null) {
      _current = trackById(current.id) ?? current;
    }
    notifyListeners();
  }

  AudioTrack? trackById(String id) {
    for (final track in tracks) {
      if (track.id == id) return track;
    }
    return null;
  }

  AudioTrack? featuredTrack([String? preferredId]) {
    if (preferredId != null) {
      final preferred = trackById(preferredId);
      if (preferred != null) return preferred;
    }
    return trackById('night_rest') ?? (tracks.isEmpty ? null : tracks.first);
  }

  static String _signature(AudioTrack track) => Object.hash(
    track.id,
    track.titleBn,
    track.titleEn,
    track.descriptionBn,
    track.descriptionEn,
    track.category,
    track.duration,
    track.assetPath,
    track.audioUrl,
    track.premium,
    track.demo,
  ).toString();

  Future<bool> select(AudioTrack track, {bool autoPlay = true}) async {
    if (_isLoading) return false;
    if (!canPlay(track)) {
      _notice = 'প্রিমিয়াম অডিও লক করা আছে। পেমেন্ট সেবা চালু হলে আনলক হবে।';
      notifyListeners();
      return false;
    }
    _notice = null;
    _current = track;
    _position = Duration.zero;
    _duration = track.duration;
    _isLoading = true;
    notifyListeners();
    try {
      if (track.audioUrl case final url?) {
        await _playback.setUrl(url);
      } else {
        await _playback.setAsset(track.assetPath);
      }
      if (autoPlay) await _playback.play();
      await _remember(track);
      return true;
    } catch (_) {
      _notice = 'এই ডিভাইসে অডিও চালু করা যায়নি। আবার চেষ্টা করুন।';
      _isPlaying = false;
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> togglePlayback() async {
    final track = _current;
    if (track == null || _isLoading) return;
    _isLoading = true;
    notifyListeners();
    try {
      if (_isPlaying) {
        await _playback.pause();
      } else {
        await _playback.play();
      }
    } catch (_) {
      _notice = 'প্লেব্যাক নিয়ন্ত্রণ করা যায়নি। আবার চেষ্টা করুন।';
      notifyListeners();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> seek(Duration position) async {
    if (_isLoading) return;
    final bound = _duration == Duration.zero ? position : _duration;
    final clamped = Duration(
      milliseconds: position.inMilliseconds.clamp(0, bound.inMilliseconds),
    );
    _position = clamped;
    notifyListeners();
    try {
      await _playback.seek(clamped);
    } catch (_) {
      _notice = 'এই মুহূর্তে অডিওতে যাওয়া যায়নি। আবার চেষ্টা করুন।';
      notifyListeners();
    }
  }

  Future<void> skip(Duration delta) {
    return seek(
      Duration(milliseconds: _position.inMilliseconds + delta.inMilliseconds),
    );
  }

  Future<void> toggleFavorite(AudioTrack track) async {
    if (_favorites.contains(track.id)) {
      _favorites.remove(track.id);
    } else {
      _favorites.add(track.id);
    }
    notifyListeners();
    try {
      await _store.setString(_favoritesKey, _favorites.join(','));
    } catch (_) {
      _notice = 'পছন্দের তথ্য এই ডিভাইসে সংরক্ষণ করা যায়নি।';
      notifyListeners();
    }
  }

  void clearNotice() {
    if (_notice == null) return;
    _notice = null;
    notifyListeners();
  }

  void _onPosition(Duration value) {
    _position = value;
    notifyListeners();
  }

  void _onDuration(Duration value) {
    if (value > Duration.zero) {
      _duration = value;
      notifyListeners();
    }
  }

  void _onPlaying(bool value) {
    _isPlaying = value;
    notifyListeners();
  }

  Future<void> _remember(AudioTrack track) async {
    _recents
      ..remove(track.id)
      ..insert(0, track.id);
    if (_recents.length > 5) _recents.removeRange(5, _recents.length);
    notifyListeners();
    try {
      await _store.setString(_recentsKey, _recents.join(','));
    } catch (_) {
      _notice = 'সাম্প্রতিক অডিওর তথ্য সংরক্ষণ করা যায়নি।';
      notifyListeners();
    }
  }

  AudioTrack? _trackById(String id) => trackById(id);

  static Iterable<String> _split(String? value) {
    if (value == null || value.isEmpty) return const [];
    return value.split(',').where((item) => item.isNotEmpty);
  }

  @override
  void dispose() {
    _positionSub.cancel();
    _durationSub.cancel();
    _playingSub.cancel();
    _playback.dispose();
    super.dispose();
  }
}
