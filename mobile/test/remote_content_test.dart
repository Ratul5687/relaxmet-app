import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/audio_controller.dart';
import 'package:monerbondhu_wellness/data/local_store.dart';
import 'package:monerbondhu_wellness/data/remote_content.dart';
import 'package:monerbondhu_wellness/data/remote_content_controller.dart';
import 'package:monerbondhu_wellness/data/remote_content_parser.dart';

class FakeRemoteRepository implements RemoteContentRepository {
  final streams = <String, StreamController<RemoteSnapshot>>{};
  final all = <StreamController<RemoteSnapshot>>[];
  final watches = <String, int>{};
  final appointmentPayloads = <Map<String, dynamic>>[];
  Object? appointmentError;
  Completer<void>? appointmentBarrier;
  @override
  bool hasAuthenticatedUser = false;

  @override
  Stream<RemoteSnapshot> watch(String collection) {
    watches[collection] = (watches[collection] ?? 0) + 1;
    final stream = StreamController<RemoteSnapshot>.broadcast();
    streams[collection] = stream;
    all.add(stream);
    return stream.stream;
  }

  @override
  Future<void> requestAppointment(RemoteAppointmentRequest request) async {
    appointmentPayloads.add(request.appointmentFields());
    final error = appointmentError;
    if (error != null) throw error;
    final barrier = appointmentBarrier;
    if (barrier != null) await barrier.future;
  }

  void emit(String collection, List<RemoteDocument> docs) {
    streams[collection]!.add(
      RemoteSnapshot(
        collection: collection,
        documents: docs,
        receivedAt: DateTime.utc(2026, 12, 20),
      ),
    );
  }

  Future<void> close() async {
    for (final stream in all) await stream.close();
  }
}

Map<String, dynamic> audio([String title = 'Remote calm']) => {
  'titleBn': 'শান্তি',
  'titleEn': title,
  'descriptionBn': '',
  'descriptionEn': '',
  'category': 'relaxation',
  'durationSeconds': 90,
  'audioUrl': 'https://cdn.example.com/calm.mp3',
  'premium': false,
  'published': true,
  'order': 1,
};

Map<String, dynamic> doctor() => {
  'userId': 'doctor-account',
  'nameBn': 'ডা. পরীক্ষা',
  'nameEn': 'Dr. Verified Example',
  'specialtyBn': 'মনোরোগ',
  'specialtyEn': 'Psychiatry',
  'qualificationsBn': '',
  'qualificationsEn': '',
  'bioBn': '',
  'bioEn': '',
  'photoUrl': null,
  'videoUrl': null,
  'consultationFeeCents': 120050,
  'currency': 'BDT',
  'verificationStatus': 'verified',
  'verified': true,
  'isPublic': true,
  'verifiedBy': 'verification-team',
  'verifiedAt': '2026-12-01T00:00:00Z',
};

Map<String, dynamic> plan() => {
  'titleBn': 'মাসিক',
  'titleEn': 'Monthly support',
  'descriptionBn': '',
  'descriptionEn': '',
  'priceCents': 49900,
  'currency': 'BDT',
  'interval': 'monthly',
  'featuresBn': ['অডিও'],
  'featuresEn': ['Audio'],
  'active': true,
  'order': 1,
};

Map<String, dynamic> faq() => {
  'questionBn': 'প্রশ্ন',
  'questionEn': 'What is this?',
  'answerBn': 'উত্তর',
  'answerEn': 'A published answer.',
  'published': true,
  'order': 1,
};

RemoteDocument remoteAudio([String title = 'Remote calm']) =>
    RemoteDocument('night_rest', audio(title));

Map<String, dynamic> medicine({
  String name = 'Napa 500',
  int priceCents = 2525,
  bool active = true,
  bool published = true,
  bool prescriptionRequired = false,
  Object? category = 'painRelief',
  Object? imageUrl,
}) => {
  'nameBn': name,
  'nameEn': name,
  'genericName': 'Paracetamol',
  'category': category,
  'priceCents': priceCents,
  'currency': 'BDT',
  'prescriptionRequired': prescriptionRequired,
  'active': active,
  'published': published,
  'imageUrl': imageUrl,
};

Future<void> flush() => Future<void>.delayed(Duration.zero);

Future<AppState> signedIn() async {
  final state = AppState.preview();
  await state.setLanguage('en', markSelected: true);
  await state.completeOnboarding();
  await state.register(
    name: 'Amina Rahman',
    email: 'amina@example.com',
    password: 'safe123',
  );
  return state;
}

void main() {
  test('only active and published medicines reach the app', () {
    final parsed = RemoteContentParser.parse(RemoteCollections.medicines, [
      RemoteDocument('napa', medicine()),
      RemoteDocument('inactive', medicine(name: 'Hidden inactive', active: false)),
      RemoteDocument('draft', medicine(name: 'Hidden draft', published: false)),
      RemoteDocument(
        'insecure-image',
        medicine(name: 'Insecure image', imageUrl: 'http://cdn.example.com/a.jpg'),
      ),
      RemoteDocument(
        'unknown-category',
        medicine(name: 'Unknown category', category: 'madeUp', prescriptionRequired: true),
      ),
      RemoteDocument('negative-price', medicine(name: 'Negative', priceCents: -1)),
    ]);

    final items = parsed.items.cast<RemoteMedicine>();
    expect(items, hasLength(3));
    expect(
      items.map((item) => item.id),
      containsAll(<String>['napa', 'insecure-image', 'unknown-category']),
    );

    final napa = items.firstWhere((item) => item.id == 'napa');
    expect(napa.price, '৳25.25');
    expect(napa.category, MedicineCategory.painRelief);
    expect(napa.prescriptionRequired, isFalse);

    // A broken image URL must not hide a published medicine.
    expect(
      items.firstWhere((item) => item.id == 'insecure-image').imageUrl,
      isNull,
    );
    expect(
      items.firstWhere((item) => item.id == 'unknown-category').category,
      MedicineCategory.other,
    );
    expect(parsed.rejectedDocumentCount, 3);
  });

  test('parsers enforce verification, publication, and valid values', () {
    final doctors = RemoteContentParser.parse(RemoteCollections.professionals, [
      RemoteDocument('valid', doctor()),
      RemoteDocument('unverified', {...doctor(), 'verified': false}),
      RemoteDocument('unaudited', {...doctor(), 'verifiedBy': ''}),
    ]);
    expect(doctors.items, hasLength(1));
    expect(doctors.rejectedDocumentCount, 2);
    final tracks = RemoteContentParser.parse(RemoteCollections.audioContent, [
      remoteAudio(),
      RemoteDocument('category', {...audio(), 'category': 'unknown'}),
      RemoteDocument('draft', {...audio(), 'published': false}),
      RemoteDocument('premium-public-leak', {...audio(), 'premium': true}),
    ]);
    expect(tracks.items, hasLength(1));
    expect(tracks.rejectedDocumentCount, 3);
    final plans = RemoteContentParser.parse(RemoteCollections.premiumPlans, [
      RemoteDocument('active', plan()),
      RemoteDocument('inactive', {...plan(), 'active': false}),
    ]);
    expect((plans.items.single as RemotePremiumPlan).priceCents, 49900);
  });

  test('series episodes never ship a premium media URL', () {
    Map<String, dynamic> series({bool published = true}) => {
      'titleBn': 'Overthinking থেকে মুক্তির পথ',
      'titleEn': 'Freedom from overthinking',
      'category': 'overthinking',
      'premiumOnly': false,
      'episodeCount': 2,
      'totalDurationSeconds': 120,
      'published': published,
      'order': 1,
    };
    Map<String, dynamic> episode({required bool free, String? url}) => {
      'seriesId': 'overthinking_series',
      'episodeNo': 1,
      'titleBn': 'কেন আমরা অতিরিক্ত চিন্তা করি?',
      'titleEn': 'Why do we overthink?',
      'durationSeconds': 20,
      'isFree': free,
      'published': true,
      'order': 1,
      if (url != null) 'audioUrl': url,
    };

    final parsedSeries = RemoteContentParser.parse(
      RemoteCollections.audioSeries,
      [
        RemoteDocument('overthinking_series', series()),
        RemoteDocument('draft', series(published: false)),
      ],
    );
    expect(parsedSeries.items, hasLength(1));

    final parsedEpisodes = RemoteContentParser.parse(
      RemoteCollections.audioEpisodes,
      [
        RemoteDocument(
          'free',
          episode(free: true, url: 'https://example.com/free.wav'),
        ),
        RemoteDocument(
          'premium',
          episode(free: false, url: 'https://example.com/leak.wav'),
        ),
        RemoteDocument('free-without-url', episode(free: true)),
      ],
    );
    final episodes = parsedEpisodes.items.whereType<RemoteAudioEpisode>().toList();
    expect(episodes, hasLength(2));
    final free = episodes.singleWhere((item) => item.isFree);
    final premium = episodes.singleWhere((item) => !item.isFree);
    expect(free.audioUrl, 'https://example.com/free.wav');
    expect(free.requiresSubscription, isFalse);
    // Even when a document wrongly contains a URL, it never reaches the device.
    expect(premium.audioUrl, isNull);
    expect(premium.requiresSubscription, isTrue);
  });

  test('activity, banner, and public settings validation is safe', () {
    final activity = {
      'titleBn': 'শ্বাস',
      'titleEn': 'Remote breathing',
      'descriptionBn': '',
      'descriptionEn': '',
      'kind': 'breathing',
      'cycles': 2,
      'phases': [
        {'labelBn': 'নিন', 'labelEn': 'Breathe in', 'seconds': 4},
      ],
      'published': true,
      'order': 1,
    };
    final activities = RemoteContentParser.parse(
      RemoteCollections.wellnessActivities,
      [
        RemoteDocument('valid', activity),
        RemoteDocument('bad', {
          ...activity,
          'phases': [
            {'labelBn': 'নিন', 'labelEn': 'Breathe in', 'seconds': 0},
          ],
        }),
      ],
    );
    expect(activities.items, hasLength(1));
    final banner = {
      'titleBn': 'শিরোনাম',
      'titleEn': 'Current banner',
      'bodyBn': '',
      'bodyEn': '',
      'imageUrl': null,
      'actionRoute': '/audio',
      'published': true,
      'startAt': '2026-12-19T00:00:00Z',
      'endAt': '2026-12-21T00:00:00Z',
      'order': 1,
    };
    final banners = RemoteContentParser.parse(RemoteCollections.banners, [
      RemoteDocument('current', banner),
      RemoteDocument('expired', {...banner, 'endAt': '2026-12-19T00:00:00Z'}),
      RemoteDocument('unsafe', {...banner, 'actionRoute': '/admin'}),
    ], now: DateTime.utc(2026, 12, 20));
    expect(banners.items, hasLength(2));
    expect((banners.items.last as RemoteBanner).actionRoute, isNull);
    final settings = RemoteContentParser.parse(RemoteCollections.appSettings, [
      RemoteDocument('public', {
        'isPublic': true,
        'categories': ['sleep', 'unsafe'],
        'home': {'featuredAudioId': 'night_rest', 'adminEnabled': true},
        'announcements': [
          {
            'titleBn': 'ঘোষণা',
            'titleEn': 'Announcement',
            'bodyBn': '',
            'bodyEn': '',
            'published': true,
            'adminUrl': 'ignored',
          },
        ],
        'privateValue': 'ignored',
      }),
      RemoteDocument('private', {'isPublic': false}),
    ]);
    expect(settings.rejectedDocumentCount, 1);
    final value = settings.items.single as RemoteAppSettings;
    expect(value.featuredAudioId, 'night_rest');
    expect(value.categories.single.name, 'sleep');
    final cached = settings.documents.single.data;
    expect(cached.containsKey('privateValue'), isFalse);
    expect((cached['home'] as Map).containsKey('adminEnabled'), isFalse);
    expect(
      ((cached['announcements'] as List).single as Map).containsKey('adminUrl'),
      isFalse,
    );
  });

  test('valid snapshots cache and restore before live updates', () async {
    final store = MemoryStore();
    final firstRepo = FakeRemoteRepository();
    final first = RemoteContentController(store: store, repository: firstRepo);
    await first.initialize();
    firstRepo.emit(RemoteCollections.audioContent, [remoteAudio()]);
    await flush();
    await flush();
    expect(first.content.audio.single.titleEn, 'Remote calm');
    expect(
      store.getString(
        RemoteContentController.cacheKeyFor(RemoteCollections.audioContent),
      ),
      isNotNull,
    );
    first.dispose();
    final secondRepo = FakeRemoteRepository();
    final second = RemoteContentController(
      store: store,
      repository: secondRepo,
    );
    await second.initialize();
    expect(second.content.audio.single.titleEn, 'Remote calm');
    expect(second.isUsingCachedContent, isTrue);
    secondRepo.emit(RemoteCollections.audioContent, [
      remoteAudio('Live update'),
    ]);
    await flush();
    expect(second.content.audio.single.titleEn, 'Live update');
    expect(
      second.metadataFor(RemoteCollections.audioContent)?.fromCache,
      isFalse,
    );
    second.dispose();
    await firstRepo.close();
    await secondRepo.close();
  });

  test('listener errors retain content and retry resubscribes', () async {
    final repo = FakeRemoteRepository();
    final controller = RemoteContentController(
      store: MemoryStore(),
      repository: repo,
    );
    await controller.initialize();
    repo.emit(RemoteCollections.audioContent, [remoteAudio()]);
    await flush();
    repo.streams[RemoteCollections.audioContent]!.addError(
      StateError('offline'),
    );
    await flush();
    expect(controller.error, isNotNull);
    expect(controller.content.audio, hasLength(1));
    await controller.retry();
    expect(repo.watches[RemoteCollections.audioContent], 2);
    expect(controller.error, isNull);
    repo.emit(RemoteCollections.audioContent, [remoteAudio('Reconnected')]);
    await flush();
    expect(controller.content.audio.single.titleEn, 'Reconnected');
    controller.dispose();
    await repo.close();
  });

  testWidgets('remote audio overrides demos and updates home live', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = FakeRemoteRepository();
    final remote = RemoteContentController(
      store: MemoryStore(),
      repository: repo,
    );
    final audioController = AudioController.preview();
    await tester.pumpWidget(
      RelaxMetApp(
        state: await signedIn(),
        audio: audioController,
        remote: remote,
      ),
    );
    repo.emit(RemoteCollections.audioContent, [remoteAudio()]);
    await tester.pump();
    expect(find.text('Remote calm'), findsWidgets);
    expect(audioController.trackById('night_rest')?.demo, isFalse);
    repo.emit(RemoteCollections.audioContent, [
      remoteAudio('Updated live title'),
    ]);
    await tester.pump();
    expect(find.text('Updated live title'), findsWidgets);
    repo.emit(RemoteCollections.audioContent, []);
    await tester.pump();
    expect(audioController.trackById('night_rest')?.demo, isTrue);
    expect(find.text('Night rest'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    remote.dispose();
    await repo.close();
  });

  testWidgets('errors expose retry while local audio stays visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = FakeRemoteRepository();
    final remote = RemoteContentController(
      store: MemoryStore(),
      repository: repo,
    );
    await tester.pumpWidget(
      RelaxMetApp(state: await signedIn(), remote: remote),
    );
    repo.streams[RemoteCollections.audioContent]!.addError(
      StateError('offline'),
    );
    await tester.pump();
    expect(find.byKey(const Key('remote-content-status')), findsOneWidget);
    expect(
      find.textContaining('Cached and local content are still available'),
      findsOneWidget,
    );
    expect(find.text('Night rest'), findsWidgets);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Retry'))
          .onPressed,
      isNotNull,
    );
    await tester.pumpWidget(const SizedBox());
    remote.dispose();
    await repo.close();
  });

  testWidgets(
    'real doctors submit only selected pending appointment requests',
    (tester) async {
      tester.view.physicalSize = const Size(900, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = FakeRemoteRepository();
      final remote = RemoteContentController(
        store: MemoryStore(),
        repository: repo,
        clock: () => DateTime.utc(2026, 12, 20),
      );
      await tester.pumpWidget(
        RelaxMetApp(state: await signedIn(), remote: remote),
      );
      repo.emit(RemoteCollections.professionals, [
        RemoteDocument('doctor', doctor()),
      ]);
      repo.emit(RemoteCollections.availabilitySlots, []);
      repo.emit(RemoteCollections.premiumPlans, [
        RemoteDocument('plan', plan()),
      ]);
      repo.emit(RemoteCollections.faqs, [RemoteDocument('faq', faq())]);
      for (final collection in [
        RemoteCollections.audioContent,
        RemoteCollections.audioSeries,
        RemoteCollections.audioEpisodes,
        RemoteCollections.audioPlaylists,
        RemoteCollections.categories,
        RemoteCollections.wellnessActivities,
        RemoteCollections.banners,
        RemoteCollections.appSettings,
        RemoteCollections.medicines,
      ])
        repo.emit(collection, []);
      await tester.pump();
      await tester.tap(find.byKey(const Key('home-doctors-tile')));
      await tester.pumpAndSettle();
      expect(find.text('Dr. Verified Example'), findsOneWidget);
      expect(find.textContaining('৳1200.50'), findsOneWidget);
      expect(find.text('Live availability'), findsOneWidget);
      expect(find.text('No current availability.'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('doctor-book-doctor')))
            .onPressed,
        isNull,
      );

      repo.emit(RemoteCollections.availabilitySlots, [
        RemoteDocument('slot-one', {
          'doctorId': 'doctor',
          'startAt': '2026-12-21T10:00:00Z',
          'endAt': '2026-12-21T10:30:00Z',
          'active': true,
          'bookedAppointmentId': null,
        }),
        RemoteDocument('slot-two', {
          'doctorId': 'doctor',
          'startAt': '2026-12-21T11:00:00Z',
          'endAt': '2026-12-21T11:30:00Z',
          'active': true,
          'bookedAppointmentId': null,
        }),
      ]);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('doctor-book-doctor')))
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.byKey(const Key('doctor-slot-doctor-slot-two')));
      await tester.enterText(
        find.byKey(const Key('doctor-contact-doctor')),
        '01700000000',
      );
      await tester.enterText(
        find.byKey(const Key('doctor-note-doctor')),
        'Evening works best.',
      );
      final commit = Completer<void>();
      repo.appointmentBarrier = commit;
      await tester.tap(find.byKey(const Key('doctor-book-doctor')));
      await tester.pump();
      expect(repo.appointmentPayloads, hasLength(1));
      expect(
        find.byKey(const Key('doctor-request-progress-doctor')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('doctor-request-success-doctor')),
        findsNothing,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('doctor-book-doctor')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const Key('doctor-book-doctor')));
      await tester.pump();
      expect(repo.appointmentPayloads, hasLength(1));

      commit.complete();
      await tester.pump();
      expect(
        find.byKey(const Key('doctor-request-progress-doctor')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('doctor-request-success-doctor')),
        findsOneWidget,
      );
      expect(find.textContaining('PAYMENT_PENDING'), findsOneWidget);
      expect(repo.appointmentPayloads.single, {
        'doctorId': 'doctor',
        'doctorUserId': 'doctor-account',
        'slotId': 'slot-two',
        'scheduledAt': DateTime.utc(2026, 12, 21, 11),
        'status': 'PAYMENT_PENDING',
        'paymentStatus': 'unpaid',
        'consultationMethod': 'inPerson',
        'feeCents': 120050,
        'currency': 'BDT',
        'patientContact': '01700000000',
        'patientName': 'Amina Rahman',
        'patientNote': 'Evening works best.',
      });
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('doctor-book-doctor')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const Key('doctor-book-doctor')));
      await tester.pump();
      expect(repo.appointmentPayloads, hasLength(1));
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tab-profile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-premium-tile')));
      await tester.pumpAndSettle();
      expect(find.text('Monthly support'), findsOneWidget);
      expect(find.text('৳499'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('premium-subscribe')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile-faq-tile')),
        180,
        scrollable: find.descendant(
          of: find.byKey(const Key('profile-scroll-view')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.byKey(const Key('profile-faq-tile')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('What is this?'));
      await tester.pumpAndSettle();
      expect(find.text('A published answer.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      remote.dispose();
      await repo.close();
    },
  );

  testWidgets('appointment errors are visible and never report success', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = FakeRemoteRepository();
    final remote = RemoteContentController(
      store: MemoryStore(),
      repository: repo,
      clock: () => DateTime.utc(2026, 12, 20),
    );
    await tester.pumpWidget(
      RelaxMetApp(state: await signedIn(), remote: remote),
    );
    for (final collection in RemoteCollections.all) {
      repo.emit(collection, []);
    }
    repo.emit(RemoteCollections.professionals, [
      RemoteDocument('doctor', doctor()),
    ]);
    repo.emit(RemoteCollections.availabilitySlots, [
      RemoteDocument('slot', {
        'doctorId': 'doctor',
        'startAt': '2026-12-21T10:00:00Z',
        'endAt': '2026-12-21T10:30:00Z',
        'active': true,
        'bookedAppointmentId': null,
      }),
    ]);
    await tester.pump();
    await tester.tap(find.byKey(const Key('home-doctors-tile')));
    await tester.pumpAndSettle();

    repo.appointmentError = const AnonymousAuthDisabledException();
    await tester.enterText(
      find.byKey(const Key('doctor-contact-doctor')),
      '01700000000',
    );
    await tester.tap(find.byKey(const Key('doctor-book-doctor')));
    await tester.pump();
    expect(
      find.byKey(const Key('doctor-request-error-doctor')),
      findsOneWidget,
    );
    expect(
      find.textContaining('Anonymous sign-in is disabled'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('doctor-request-success-doctor')),
      findsNothing,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('doctor-book-doctor')))
          .onPressed,
      isNotNull,
    );

    repo.appointmentError = StateError('offline');
    await tester.tap(find.byKey(const Key('doctor-book-doctor')));
    await tester.pump();
    expect(
      find.textContaining('The request could not be sent'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('doctor-request-success-doctor')),
      findsNothing,
    );

    repo.appointmentError = null;
    await tester.tap(find.byKey(const Key('doctor-book-doctor')));
    await tester.pump();
    expect(find.byKey(const Key('doctor-request-error-doctor')), findsNothing);
    expect(
      find.byKey(const Key('doctor-request-success-doctor')),
      findsOneWidget,
    );
    expect(repo.appointmentPayloads, hasLength(3));
    expect(repo.appointmentPayloads.last.containsKey('patientNote'), isFalse);
    await tester.pumpWidget(const SizedBox());
    remote.dispose();
    await repo.close();
  });
}
