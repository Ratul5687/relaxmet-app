import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/audio_catalog.dart';
import 'package:monerbondhu_wellness/data/audio_controller.dart';
import 'package:monerbondhu_wellness/data/audio_playback.dart';
import 'package:monerbondhu_wellness/data/local_store.dart';

void main() {
  test('selecting a track loads its asset and starts playback', () async {
    final playback = FakeAudioPlayback();
    final controller = AudioController.preview(playback: playback);
    final track = demoAudioCatalog.first;

    final started = await controller.select(track);

    expect(started, isTrue);
    expect(playback.loadedAsset, track.assetPath);
    expect(playback.isPlaying, isTrue);
    expect(controller.isPlaying, isTrue);
    expect(controller.current?.id, track.id);
    expect(controller.recentTracks.first.id, track.id);
  });

  test(
    'network tracks load URLs and remote IDs override demo tracks',
    () async {
      final playback = FakeAudioPlayback();
      final controller = AudioController.preview(playback: playback);
      const remote = AudioTrack(
        id: 'calm_breeze',
        titleBn: 'প্রকাশিত শ্বাস',
        titleEn: 'Published breathing',
        descriptionBn: 'নেটওয়ার্ক অডিও',
        descriptionEn: 'Network audio',
        category: AudioCategory.relaxation,
        duration: Duration(minutes: 2),
        assetPath: '',
        audioUrl: 'https://cdn.example.com/breathing.mp3',
        demo: false,
      );
      controller.setRemoteTracks([remote]);

      expect(
        controller.tracks.where((track) => track.id == 'calm_breeze'),
        hasLength(1),
      );
      expect(
        controller.trackById('calm_breeze')?.titleEn,
        'Published breathing',
      );
      final started = await controller.select(remote);

      expect(started, isTrue);
      expect(playback.loadedUrl, remote.audioUrl);
      expect(playback.setUrlCalls, 1);
      expect(playback.setAssetCalls, 0);
      expect(controller.recentTracks.single.titleEn, 'Published breathing');

      controller.setRemoteTracks(const []);
      expect(controller.recentTracks.single.id, 'calm_breeze');
      expect(controller.recentTracks.single.demo, isTrue);
    },
  );

  test('rapid duplicate selections do not start duplicate playback', () async {
    final playback = FakeAudioPlayback();
    final gate = Completer<void>();
    playback.setAssetBarrier = gate.future;
    final controller = AudioController.preview(playback: playback);
    final track = demoAudioCatalog.first;

    final first = controller.select(track);
    await Future<void>.delayed(Duration.zero);
    expect(controller.isLoading, isTrue);

    final second = await controller.select(track);
    expect(second, isFalse);
    expect(playback.setAssetCalls, 1);

    gate.complete();
    expect(await first, isTrue);
    expect(controller.isLoading, isFalse);
    expect(playback.playCalls, 1);
  });

  test(
    'playback failures clear loading and expose a retryable notice',
    () async {
      final playback = FakeAudioPlayback()..error = StateError('unavailable');
      final controller = AudioController.preview(playback: playback);

      final started = await controller.select(demoAudioCatalog.first);

      expect(started, isFalse);
      expect(controller.isLoading, isFalse);
      expect(controller.isPlaying, isFalse);
      expect(controller.notice, isNotNull);
      expect(playback.playCalls, 0);
    },
  );

  test(
    'seek failures are contained and reported without a stack trace',
    () async {
      final playback = FakeAudioPlayback();
      final controller = AudioController.preview(playback: playback);
      await controller.select(demoAudioCatalog.first);
      playback.error = StateError('seek failed');

      await controller.seek(const Duration(seconds: 5));

      expect(controller.notice, isNotNull);
      expect(controller.isLoading, isFalse);
      expect(controller.position, const Duration(seconds: 5));
    },
  );

  test('playback toggles and recents stay unique and ordered', () async {
    final playback = FakeAudioPlayback();
    final controller = AudioController.preview(playback: playback);

    await controller.select(demoAudioCatalog[0]);
    await controller.togglePlayback();
    expect(controller.isPlaying, isFalse);
    expect(playback.isPlaying, isFalse);

    await controller.togglePlayback();
    expect(controller.isPlaying, isTrue);

    await controller.select(demoAudioCatalog[1]);
    await controller.select(demoAudioCatalog[0]);
    expect(controller.recentTracks.length, 2);
    expect(controller.recentTracks.first.id, demoAudioCatalog[0].id);
    expect(controller.recentTracks.last.id, demoAudioCatalog[1].id);
  });

  test('seek clamps to the track duration', () async {
    final controller = AudioController.preview();
    await controller.select(demoAudioCatalog.first);

    await controller.seek(const Duration(seconds: 90));
    expect(controller.position, const Duration(seconds: 20));

    await controller.seek(const Duration(seconds: -5));
    expect(controller.position, Duration.zero);

    await controller.skip(const Duration(seconds: 15));
    expect(controller.position, const Duration(seconds: 15));
  });

  test('favourites persist across controller restarts', () async {
    final store = MemoryStore();
    final first = AudioController.preview(store: store);
    final track = demoAudioCatalog[1];

    await first.toggleFavorite(track);
    expect(first.isFavorite(track), isTrue);

    final second = AudioController.preview(store: store);
    await second.initialize();
    expect(second.isFavorite(track), isTrue);

    await second.toggleFavorite(track);
    final third = AudioController.preview(store: store);
    await third.initialize();
    expect(third.isFavorite(track), isFalse);
  });

  test('premium audio stays locked without a payment provider', () async {
    final controller = AudioController.preview();
    const premium = AudioTrack(
      id: 'premium_speech',
      titleBn: 'প্রিমিয়াম স্পিচ',
      titleEn: 'Premium speech',
      descriptionBn: 'লাইসেন্সকৃত কনটেন্ট',
      descriptionEn: 'Licensed content',
      category: AudioCategory.motivation,
      duration: Duration(minutes: 5),
      assetPath: 'audio/premium.wav',
      premium: true,
    );

    final started = await controller.select(premium);

    expect(started, isFalse);
    expect(controller.current, isNull);
    expect(controller.notice, isNotNull);
  });

  testWidgets('audio tab lists tracks and opens the player', (tester) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState.preview();
    await state.setLanguage('en', markSelected: true);
    await state.completeOnboarding();
    await state.register(
      name: 'Amina Rahman',
      email: 'amina@example.com',
      password: 'safe123',
    );
    final audio = AudioController.preview();

    await tester.pumpWidget(MonerBondhuApp(state: state, audio: audio));
    await tester.tap(find.byKey(const Key('tab-audio')));
    await tester.pumpAndSettle();

    expect(find.text('Calm breeze'), findsOneWidget);
    expect(find.byKey(const Key('audio-search')), findsOneWidget);

    await tester.tap(find.byKey(const Key('audio-play-calm_breeze')));
    await tester.pumpAndSettle();

    expect(audio.current?.id, 'calm_breeze');
    expect(find.byKey(const Key('player-title')), findsOneWidget);
    expect(
      find.byKey(const Key('mini-player'), skipOffstage: false),
      findsOneWidget,
    );
  });
}
