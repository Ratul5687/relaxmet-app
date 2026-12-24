import 'dart:async';

import 'package:flutter/material.dart';

import 'app.dart';
import 'data/ai_companion_service.dart';
import 'data/app_state.dart';
import 'data/audio_controller.dart';
import 'data/audio_playback.dart';
import 'data/companion_controller.dart';
import 'data/firebase_content_repository.dart';
import 'data/local_store.dart';
import 'data/mood_controller.dart';
import 'data/pharmacy_controller.dart';
import 'data/remote_content_controller.dart';
import 'data/wellness_controller.dart';
import 'firebase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await SharedPreferencesStore.create();
  final state = AppState.local(store);
  final moods = MoodController(store: store);
  final audio = AudioController(store: store, playback: AudioPlayersPlayback());
  final companion = CompanionController(
    store: store,
    serviceLoader: AiCompanionService.instance,
    profileResetter: () => AiCompanionService.resetProfileScope(
      state.isGuest ? 'guest' : (state.email ?? 'guest'),
    ),
  );
  final wellness = WellnessController(store: store);
  final pharmacy = PharmacyController(store: store);
  final remote = FirebaseConfig.isConfigured
      ? RemoteContentController(
          store: store,
          repositoryLoader: FirebaseContentRepository.initialize,
        )
      : RemoteContentController.disabled();
  runApp(
    RelaxMetApp(
      state: state,
      moods: moods,
      audio: audio,
      companion: companion,
      wellness: wellness,
      pharmacy: pharmacy,
      remote: remote,
    ),
  );
  unawaited(state.initialize());
  unawaited(moods.initialize());
  unawaited(audio.initialize());
  unawaited(companion.initialize());
  unawaited(wellness.initialize());
  unawaited(pharmacy.initialize());
}
