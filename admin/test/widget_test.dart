import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_admin/admin_repository.dart';
import 'package:monerbondhu_admin/ai_admin_repository.dart';
import 'package:monerbondhu_admin/auth.dart';
import 'package:monerbondhu_admin/content_schema.dart';
import 'package:monerbondhu_admin/main.dart';
import 'package:monerbondhu_admin/media_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('unauthenticated users see login and no admin data', (
    tester,
  ) async {
    _setSize(tester, const Size(1200, 900));
    final gateway = FakeAuthGateway(initialAccount: null);
    addTearDown(gateway.dispose);
    await tester.pumpWidget(_app(gateway));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-submit')), findsOneWidget);
    expect(find.byKey(const Key('admin-shell')), findsNothing);
    expect(find.byKey(const Key('admin-nav-users')), findsNothing);
    expect(find.text('Public doctor profile'), findsNothing);
    expect(gateway.signOutCalls, 0);
  });

  testWidgets('ordinary users are denied and signed out before data loads', (
    tester,
  ) async {
    _setSize(tester, const Size(1200, 900));
    final gateway = FakeAuthGateway(
      initialAccount: const AuthAccount(
        uid: 'ordinary',
        email: 'user@test.dev',
      ),
      directoryEntry: const AdminDirectoryEntry(
        exists: false,
        active: false,
        roles: <AdminRole>{},
      ),
    );
    addTearDown(gateway.dispose);
    await tester.pumpWidget(_app(gateway));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-submit')), findsOneWidget);
    expect(find.byKey(const Key('admin-shell')), findsNothing);
    expect(find.byKey(const Key('login-message')), findsOneWidget);
    expect(find.textContaining('no privileged admin access'), findsOneWidget);
    expect(gateway.signOutCalls, 1);
  });

  testWidgets(
    'responsive desktop and mobile navigation reaches real sections',
    (tester) async {
      for (final size in const [Size(390, 844), Size(1200, 900)]) {
        _setSize(tester, size);
        final gateway = FakeAuthGateway.authorized({AdminRole.superAdmin});
        addTearDown(gateway.dispose);
        await tester.pumpWidget(_app(gateway));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin-shell')), findsOneWidget);

        if (size.width < 900) {
          expect(
            find.byKey(const Key('admin-navigation-drawer')),
            findsNothing,
          );
          await tester.tap(find.byTooltip('Open navigation menu'));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('admin-navigation-drawer')),
            findsOneWidget,
          );
        }
        await tester.ensureVisible(
          find.byKey(const Key('admin-nav-professionals')),
        );
        await tester.tap(find.byKey(const Key('admin-nav-professionals')));
        await tester.pumpAndSettle();

        expect(find.text('Public doctor profile'), findsOneWidget);
        expect(find.byKey(const Key('list-professionals')), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Navigation at $size');
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('content studio opens with real aggregate overview metrics', (
    tester,
  ) async {
    _setSize(tester, const Size(1400, 1000));
    final gateway = FakeAuthGateway.authorized({AdminRole.contentAdmin});
    addTearDown(gateway.dispose);
    final repository = FakeRepository();
    await tester.pumpWidget(_app(gateway, repository: repository));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('admin-nav-content-studio')),
    );
    await tester.tap(find.byKey(const Key('admin-nav-content-studio')));
    await tester.pumpAndSettle();

    expect(find.text('RelaxMet Content Studio'), findsOneWidget);
    expect(find.byKey(const Key('studio-new-series')), findsOneWidget);
    expect(find.byKey(const Key('studio-metric-Categories')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('content form validates bilingual fields, integers, and HTTPS', (
    tester,
  ) async {
    _setSize(tester, const Size(1200, 900));
    final gateway = FakeAuthGateway.authorized({AdminRole.contentAdmin});
    addTearDown(gateway.dispose);
    final repository = FakeRepository();
    await tester.pumpWidget(_app(gateway, repository: repository));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('admin-nav-audioContent')));
    await tester.tap(find.byKey(const Key('admin-nav-audioContent')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-audioContent')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('field-durationSeconds')),
      'not-a-number',
    );
    await tester.tap(find.byKey(const Key('save-content')));
    await tester.pumpAndSettle();

    expect(find.text('Title (Bangla) is required.'), findsOneWidget);
    expect(find.text('Title (English) is required.'), findsOneWidget);
    expect(find.text('Public audio file is required.'), findsOneWidget);
    expect(
      find.text('Duration (seconds) must be a whole number.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('field-audioUrl')),
      'http://example.test/insecure.mp3',
    );
    await tester.tap(find.byKey(const Key('save-content')));
    await tester.pumpAndSettle();
    expect(
      find.text('Public audio file must be a valid HTTPS URL.'),
      findsOneWidget,
    );
    expect(repository.writes, isEmpty);
    expect(find.byKey(const Key('save-success')), findsNothing);
  });

  testWidgets('unverified professionals cannot become public', (tester) async {
    _setSize(tester, const Size(1200, 1000));
    final gateway = FakeAuthGateway.authorized({AdminRole.superAdmin});
    addTearDown(gateway.dispose);
    final repository = FakeRepository();
    await tester.pumpWidget(_app(gateway, repository: repository));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('admin-nav-professionals')),
    );
    await tester.tap(find.byKey(const Key('admin-nav-professionals')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-professionals')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('field-nameBn')), 'ডাক্তার');
    await tester.enterText(
      find.byKey(const Key('field-nameEn')),
      'Doctor Test',
    );
    await tester.enterText(
      find.byKey(const Key('field-specialtyBn')),
      'মনোরোগ',
    );
    await tester.enterText(
      find.byKey(const Key('field-specialtyEn')),
      'Psychiatry',
    );
    tester
        .widget<SwitchListTile>(find.byKey(const Key('field-isPublic')))
        .onChanged!(true);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-content')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('editor-error')), findsOneWidget);
    expect(
      find.textContaining('Set verificationStatus=verified'),
      findsOneWidget,
    );
    expect(repository.writes, isEmpty);
    expect(find.byKey(const Key('save-success')), findsNothing);
  });

  testWidgets(
    'role restrictions hide super admin areas and disable verification',
    (tester) async {
      _setSize(tester, const Size(1200, 900));
      final gateway = FakeAuthGateway.authorized({AdminRole.contentAdmin});
      addTearDown(gateway.dispose);
      await tester.pumpWidget(_app(gateway));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('admin-nav-adminUsers')), findsNothing);
      expect(find.byKey(const Key('admin-nav-auditLogs')), findsNothing);
      expect(find.byKey(const Key('admin-nav-medicines')), findsNothing);
      expect(
        find.byKey(const Key('admin-nav-contentCategories')),
        findsNothing,
      );

      await tester.ensureVisible(
        find.byKey(const Key('admin-nav-professionals')),
      );
      await tester.tap(find.byKey(const Key('admin-nav-professionals')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('create-professionals')));
      await tester.pumpAndSettle();

      final verified = tester.widget<SwitchListTile>(
        find.byKey(const Key('field-verified')),
      );
      final verificationStatus = tester.widget<DropdownButtonFormField<String>>(
        find.byKey(const Key('field-verificationStatus')),
      );
      expect(verified.onChanged, isNull);
      expect(verificationStatus.onChanged, isNull);
    },
  );

  testWidgets('support admin has read-only orders and no admin role controls', (
    tester,
  ) async {
    _setSize(tester, const Size(1200, 900));
    final gateway = FakeAuthGateway.authorized({AdminRole.supportAdmin});
    addTearDown(gateway.dispose);
    await tester.pumpWidget(_app(gateway));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('admin-nav-adminUsers')), findsNothing);
    expect(find.byKey(const Key('admin-nav-auditLogs')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('admin-nav-orders')));
    await tester.tap(find.byKey(const Key('admin-nav-orders')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('role-read-only')), findsOneWidget);
    expect(find.byKey(const Key('create-orders')), findsNothing);
    await tester.tap(find.byKey(const Key('edit-order-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save-content')), findsNothing);
  });

  testWidgets('private fields stay hidden and support users are read-only', (
    tester,
  ) async {
    _setSize(tester, const Size(1200, 900));
    final gateway = FakeAuthGateway.authorized({AdminRole.supportAdmin});
    addTearDown(gateway.dispose);
    await tester.pumpWidget(_app(gateway));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('admin-nav-users')));
    await tester.tap(find.byKey(const Key('admin-nav-users')));
    await tester.pumpAndSettle();

    expect(find.text('Public User'), findsOneWidget);
    _expectNoSecrets(tester);
    await tester.tap(find.byKey(const Key('edit-user-1')));
    await tester.pumpAndSettle();
    _expectNoSecrets(tester);
    expect(find.byKey(const Key('field-accountStatus')), findsOneWidget);
    expect(find.byKey(const Key('save-content')), findsNothing);
    expect(find.byKey(const Key('field-moodEntries')), findsNothing);
    expect(find.byKey(const Key('field-aiConversations')), findsNothing);
    expect(find.byKey(const Key('field-privateJournal')), findsNothing);

    final accountStatus = tester.widget<DropdownButtonFormField<String>>(
      find.byKey(const Key('field-accountStatus')),
    );
    expect(accountStatus.onChanged, isNull);
    final collections = adminContentSchemas.map((schema) => schema.collection);
    expect(collections, isNot(contains('moodEntries')));
    expect(collections, isNot(contains('aiConversations')));
  });

  test('schema uses mobile field names and corrected role restrictions', () {
    final professionals = _schema('professionals');
    final professionalKeys = professionals.fields.map((field) => field.key);
    expect(
      professionalKeys,
      containsAll(<String>[
        'nameBn',
        'nameEn',
        'specialtyBn',
        'specialtyEn',
        'videoUrl',
        'consultationFeeCents',
        'isPublic',
      ]),
    );
    expect(professionalKeys, isNot(contains('name')));
    expect(professionalKeys, isNot(contains('published')));
    expect(professionals.titleField, 'nameBn');

    final slots = _schema('availabilitySlots');
    expect(slots.canWrite({AdminRole.contentAdmin}), isTrue);
    expect(slots.canWrite({AdminRole.supportAdmin}), isTrue);
    expect(slots.canRead({AdminRole.professionalVerifier}), isTrue);
    expect(slots.canWrite({AdminRole.professionalVerifier}), isFalse);
    expect(_schema('appointments').creatable, isFalse);
    expect(_schema('orders').creatable, isFalse);
    expect(_schema('users').canWrite({AdminRole.supportAdmin}), isFalse);
    expect(_schema('users').canWrite({AdminRole.superAdmin}), isTrue);
    expect(
      adminContentSchemas.map((schema) => schema.collection),
      isNot(contains('contentCategories')),
    );
    final premium = _schema('audioContent').field('premium')!;
    expect(premium.editable, isFalse);
    expect(premium.defaultValue, isFalse);
  });

  test('new verification overrides forged actor and timestamp', () {
    final result = FirebaseAdminRepository.prepareContentData(
      ContentWrite(
        schema: _schema('professionals'),
        documentId: 'doctor-new',
        values: _professionalValues(),
        actorUid: 'actual-verifier',
        roles: const {AdminRole.professionalVerifier},
        isNew: true,
      ),
      auditId: 'audit-new',
    );

    expect(result['verifiedBy'], 'actual-verifier');
    expect(result['verifiedAt'], isA<FieldValue>());
    expect(result['verifiedAt'], isNot(isA<Timestamp>()));
    expect(result['auditId'], 'audit-new');
    expect(result['updatedBy'], 'actual-verifier');
  });

  test(
    'unchanged verified profile preserves original verification metadata',
    () {
      final verifiedAt = DateTime.utc(2025, 2, 3, 4, 5);
      final original = <String, dynamic>{
        ..._professionalValues(),
        'verifiedBy': 'original-verifier',
        'verifiedAt': verifiedAt,
        'isPublic': false,
      };
      final result = FirebaseAdminRepository.prepareContentData(
        ContentWrite(
          schema: _schema('professionals'),
          documentId: 'doctor-existing',
          values: <String, dynamic>{
            ..._professionalValues(),
            'verifiedBy': 'forged-verifier',
            'verifiedAt': DateTime.utc(2000),
            'isPublic': false,
          },
          actorUid: 'different-verifier',
          roles: const {AdminRole.professionalVerifier},
          isNew: false,
          original: original,
        ),
        auditId: 'audit-existing',
      );

      expect(result['verifiedBy'], 'original-verifier');
      expect(result['verifiedAt'], isA<Timestamp>());
      expect((result['verifiedAt'] as Timestamp).toDate().toUtc(), verifiedAt);
    },
  );

  test('repository rejects inconsistent verification and role escalation', () {
    expect(
      () => FirebaseAdminRepository.prepareContentData(
        ContentWrite(
          schema: _schema('professionals'),
          documentId: 'doctor-invalid',
          values: <String, dynamic>{
            ..._professionalValues(),
            'verificationStatus': 'pending',
            'verified': true,
          },
          actorUid: 'verifier',
          roles: const {AdminRole.professionalVerifier},
          isNew: true,
        ),
        auditId: 'audit-invalid',
      ),
      throwsStateError,
    );
    expect(
      () => FirebaseAdminRepository.prepareContentData(
        ContentWrite(
          schema: _schema('professionals'),
          documentId: 'doctor-escalation',
          values: _professionalValues(),
          actorUid: 'content-admin',
          roles: const {AdminRole.contentAdmin},
          isNew: true,
        ),
        auditId: 'audit-escalation',
      ),
      throwsStateError,
    );
  });

  test('media validation enforces public file size and extension limits', () {
    expect(
      () => MediaValidation.validate(
        MediaKind.image,
        PickedMedia(name: 'photo.exe', bytes: Uint8List(1)),
      ),
      throwsA(isA<MediaValidationException>()),
    );
    expect(
      () => MediaValidation.validate(
        MediaKind.video,
        PickedMedia(name: 'video.mp4', bytes: Uint8List(50 * 1024 * 1024 + 1)),
      ),
      throwsA(isA<MediaValidationException>()),
    );
    expect(
      () => MediaValidation.validate(
        MediaKind.image,
        PickedMedia(name: 'photo.webp', bytes: Uint8List(1)),
      ),
      returnsNormally,
    );
    expect(
      () => MediaValidation.validate(
        MediaKind.audio,
        PickedMedia(name: 'empty.mp3', bytes: Uint8List(0)),
      ),
      throwsA(isA<MediaValidationException>()),
    );
    expect(MediaValidation.contentType(MediaKind.image, 'x.JPG'), 'image/jpeg');
    expect(
      MediaValidation.allowedPublicCollections,
      isNot(contains('professional-credentials')),
    );
  });

  test('website schemas and document uploads stay restricted', () {
    final articles = _schema('articles');
    expect(articles.documentIdRequired, isTrue);
    expect(articles.canWrite({AdminRole.contentAdmin}), isTrue);
    expect(articles.canRead({AdminRole.supportAdmin}), isFalse);
    expect(articles.field('bodyBn')!.required, isTrue);

    final resources = _schema('resources');
    final file = resources.field('fileUrl')!;
    expect(file.kind, FieldKind.document);
    expect(file.isMedia, isTrue);
    expect(mediaKindForField(file.kind), MediaKind.document);
    expect(resources.field('premium')!.editable, isFalse);
    expect(resources.field('downloads')!.editable, isFalse);

    for (final id in ['contactMessages', 'newsletterSubscribers']) {
      final schema = _schema(id);
      expect(schema.creatable, isFalse);
      expect(schema.canWrite({AdminRole.superAdmin}), isFalse);
      expect(schema.canRead({AdminRole.supportAdmin}), isTrue);
    }

    expect(
      MediaValidation.allowedPublicCollections,
      containsAll(<String>['articles', 'resources', 'videoContent']),
    );
    expect(
      () => MediaValidation.validate(
        MediaKind.document,
        PickedMedia(name: 'notes.pdf', bytes: Uint8List(16)),
      ),
      returnsNormally,
    );
    expect(
      () => MediaValidation.validate(
        MediaKind.document,
        PickedMedia(name: 'malware.exe', bytes: Uint8List(16)),
      ),
      throwsA(isA<MediaValidationException>()),
    );
    expect(
      () => MediaValidation.validate(
        MediaKind.document,
        PickedMedia(name: 'huge.pdf', bytes: Uint8List(25 * 1024 * 1024 + 1)),
      ),
      throwsA(isA<MediaValidationException>()),
    );
    expect(
      MediaValidation.contentType(MediaKind.document, 'book.EPUB'),
      'application/epub+zip',
    );
    expect(
      MediaValidation.contentType(MediaKind.document, 'slides.pptx'),
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    );

    final releases = _schema('appReleases');
    expect(releases.canDelete({AdminRole.contentAdmin}), isTrue);
    expect(releases.canDelete({AdminRole.supportAdmin}), isFalse);
    expect(releases.field('versionName')!.required, isTrue);
    expect(releases.field('apkUrl')!.required, isFalse);
    expect(_schema('siteSettings').canDelete({AdminRole.superAdmin}), isFalse);
    expect(_schema('articles').canDelete({AdminRole.superAdmin}), isFalse);
    expect(
      _schema('siteSettings').field('launchAt')!.kind,
      FieldKind.timestamp,
    );
  });

  test(
    'username login maps to a private alias without storing credentials',
    () {
      expect(
        resolveAdminLoginIdentifier(' superadmin '),
        'superadmin@monerbondhu.local',
      );
      expect(
        resolveAdminLoginIdentifier('owner@example.com'),
        'owner@example.com',
      );
      expect(isValidAdminLoginIdentifier('superadmin'), isTrue);
      expect(isValidAdminLoginIdentifier('owner@example.com'), isTrue);
      expect(isValidAdminLoginIdentifier('not valid'), isFalse);
      expect(isValidAdminLoginIdentifier('ab'), isFalse);
    },
  );

  testWidgets('Google OAuth login invokes the authentication gateway', (
    tester,
  ) async {
    _setSize(tester, const Size(1200, 900));
    final gateway = FakeAuthGateway(initialAccount: null);
    addTearDown(gateway.dispose);
    await tester.pumpWidget(_app(gateway));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login-google')));
    await tester.pump();

    expect(gateway.googleSignInCalls, 1);
  });

  testWidgets('authorized admin loads, saves, and tests AI settings', (
    tester,
  ) async {
    _setSize(tester, const Size(1200, 4000));
    final gateway = FakeAuthGateway.authorized({AdminRole.superAdmin});
    addTearDown(gateway.dispose);
    final aiRepository = FakeAiAdminRepository();
    await tester.pumpWidget(_app(gateway, aiRepository: aiRepository));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('admin-nav-ai-companion-settings')),
    );
    await tester.tap(find.byKey(const Key('admin-nav-ai-companion-settings')));
    await tester.pumpAndSettle();

    expect(find.text('AI COMPANION SETTINGS'), findsOneWidget);
    expect(find.byKey(const Key('ai-connection-status')), findsOneWidget);
    expect(find.text('42'), findsOneWidget);

    tester
        .widget<SwitchListTile>(
          find.descendant(
            of: find.byKey(const Key('ai-setting-enabled')),
            matching: find.byType(SwitchListTile),
          ),
        )
        .onChanged!(false);
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('ai-settings-save')));
    await tester.tap(find.byKey(const Key('ai-settings-save')));
    await tester.pumpAndSettle();

    expect(aiRepository.saved?.enabled, isFalse);
    expect(aiRepository.loadCalls, greaterThanOrEqualTo(2));

    await tester.ensureVisible(find.byKey(const Key('ai-test-connection')));
    await tester.tap(find.byKey(const Key('ai-test-connection')));
    await tester.pumpAndSettle();

    expect(aiRepository.testCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI settings render and scroll on mobile and desktop', (
    tester,
  ) async {
    for (final size in const [Size(390, 844), Size(1200, 1000)]) {
      _setSize(tester, size);
      final gateway = FakeAuthGateway.authorized({AdminRole.superAdmin});
      addTearDown(gateway.dispose);
      await tester.pumpWidget(
        _app(gateway, aiRepository: FakeAiAdminRepository()),
      );
      await tester.pumpAndSettle();

      if (size.width < 900) {
        await tester.tap(find.byTooltip('Open navigation menu'));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(
        find.byKey(const Key('admin-nav-ai-companion-settings')),
      );
      await tester.tap(
        find.byKey(const Key('admin-nav-ai-companion-settings')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('ai-companion-settings-page')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('ai-test-connection')), findsOneWidget);
      await tester.dragUntilVisible(
        find.byKey(const Key('ai-settings-save')),
        find.byKey(const Key('ai-companion-settings-page')),
        const Offset(0, -350),
      );
      expect(
        find.byKey(const Key('ai-setting-audio-recommendations')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('ai-settings-save')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'AI settings at $size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('AI settings navigation is restricted to super admins', (
    tester,
  ) async {
    _setSize(tester, const Size(1200, 900));
    final gateway = FakeAuthGateway.authorized({AdminRole.contentAdmin});
    addTearDown(gateway.dispose);
    await tester.pumpWidget(_app(gateway));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('admin-nav-ai-companion-settings')),
      findsNothing,
    );
  });

  testWidgets('temporary passwords must be changed before the console opens', (
    tester,
  ) async {
    _setSize(tester, const Size(1200, 900));
    final gateway = FakeAuthGateway(
      initialAccount: const AuthAccount(
        uid: 'admin-1',
        email: 'admin@test.dev',
      ),
      directoryEntry: const AdminDirectoryEntry(
        exists: true,
        active: true,
        roles: <AdminRole>{AdminRole.superAdmin},
        mustChangePassword: true,
      ),
    );
    addTearDown(gateway.dispose);
    await tester.pumpWidget(_app(gateway));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('change-password-submit')), findsOneWidget);
    expect(find.byKey(const Key('admin-shell')), findsNothing);

    await tester.enterText(find.byKey(const Key('new-password')), 'short');
    await tester.enterText(find.byKey(const Key('confirm-password')), 'short');
    await tester.tap(find.byKey(const Key('change-password-submit')));
    await tester.pump();
    expect(gateway.passwordChanges, isEmpty);

    await tester.enterText(
      find.byKey(const Key('new-password')),
      'a-private-passphrase',
    );
    await tester.enterText(
      find.byKey(const Key('confirm-password')),
      'a-private-passphrase',
    );
    await tester.tap(find.byKey(const Key('change-password-submit')));
    await tester.pumpAndSettle();
    expect(gateway.passwordChanges, <String>['admin-1:20']);
  });
}

ContentSchema _schema(String id) =>
    adminContentSchemas.firstWhere((schema) => schema.id == id);

Map<String, dynamic> _professionalValues() => <String, dynamic>{
  'nameBn': 'ডাক্তার',
  'nameEn': 'Doctor',
  'specialtyBn': 'মনোরোগ',
  'specialtyEn': 'Psychiatry',
  'qualificationsBn': 'যোগ্যতা',
  'qualificationsEn': 'Qualifications',
  'bioBn': 'পরিচয়',
  'bioEn': 'Biography',
  'photoUrl': 'https://example.test/photo.jpg',
  'videoUrl': 'https://example.test/video.mp4',
  'consultationFeeCents': 1000,
  'currency': 'BDT',
  'verificationStatus': 'verified',
  'verified': true,
  'isPublic': true,
  'verifiedBy': 'forged-verifier',
  'verifiedAt': DateTime.utc(2000),
};

Widget _app(
  FakeAuthGateway gateway, {
  FakeRepository? repository,
  AiAdminRepository? aiRepository,
}) {
  return AdminApp(
    authGateway: gateway,
    repository: repository ?? FakeRepository(),
    aiAdminRepository: aiRepository,
    mediaPicker: FakeMediaPicker(),
    mediaUploader: FakeMediaUploader(),
  );
}

void _expectNoSecrets(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(find.byType(Text))
      .map((widget) => widget.data ?? '')
      .join(' ');
  expect(texts, isNot(contains('I feel secretly unwell')));
  expect(texts, isNot(contains('private assistant transcript')));
  expect(texts, isNot(contains('secret journal body')));
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class FakeAuthGateway implements AdminAuthGateway {
  FakeAuthGateway({
    required this.initialAccount,
    this.claimRoles = const <AdminRole>{},
    AdminDirectoryEntry? directoryEntry,
  }) : directoryEntry =
           directoryEntry ??
           const AdminDirectoryEntry(
             exists: false,
             active: false,
             roles: <AdminRole>{},
           );

  factory FakeAuthGateway.authorized(Set<AdminRole> roles) {
    return FakeAuthGateway(
      initialAccount: const AuthAccount(
        uid: 'admin-1',
        email: 'admin@test.dev',
      ),
      directoryEntry: AdminDirectoryEntry(
        exists: true,
        active: true,
        roles: roles,
      ),
    );
  }

  final AuthAccount? initialAccount;
  final Set<AdminRole> claimRoles;
  final AdminDirectoryEntry directoryEntry;
  final _accounts = StreamController<AuthAccount?>.broadcast();
  int signOutCalls = 0;
  int resetCalls = 0;

  @override
  Stream<AuthAccount?> get accounts async* {
    yield initialAccount;
    yield* _accounts.stream;
  }

  @override
  Future<Set<AdminRole>> readClaimRoles(AuthAccount account) async =>
      claimRoles;

  @override
  Stream<AdminDirectoryEntry?> watchAdminUser(String uid) async* {
    yield directoryEntry;
  }

  @override
  Future<bool> hasDoctorProfile(String uid) async => false;

  @override
  Future<void> signIn(String email, String password) async {}

  int googleSignInCalls = 0;

  @override
  Future<void> signInWithGoogle() async {
    googleSignInCalls++;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    resetCalls++;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _accounts.add(null);
  }

  final passwordChanges = <String>[];

  @override
  Future<void> changePassword(AuthAccount account, String newPassword) async {
    passwordChanges.add('${account.uid}:${newPassword.length}');
  }

  Future<void> dispose() => _accounts.close();
}

class FakeRepository implements AdminRepository {
  final writes = <ContentWrite>[];

  static final _records = <String, List<ContentRecord>>{
    'professionals': [
      ContentRecord(
        id: 'doctor-1',
        data: <String, dynamic>{
          'nameBn': 'Public doctor profile',
          'nameEn': 'Public doctor',
          'specialtyBn': 'Psychiatry',
          'specialtyEn': 'Psychiatry',
          'verificationStatus': 'verified',
          'verified': true,
          'isPublic': true,
          'verifiedBy': 'verifier-1',
          'verifiedAt': DateTime.utc(2025),
        },
      ),
    ],
    'orders': [
      ContentRecord(
        id: 'order-1',
        data: <String, dynamic>{
          'orderNumber': 'ORDER-100',
          'userId': 'user-1',
          'items': <Object?>[],
          'totalCents': 1000,
          'currency': 'BDT',
          'paymentStatus': 'pending',
          'status': 'pending',
          'deliveryStatus': 'pending',
        },
      ),
    ],
    'users': [
      ContentRecord(
        id: 'user-1',
        data: <String, dynamic>{
          'displayName': 'Public User',
          'accountStatus': 'active',
          'moodEntries': 'I feel secretly unwell',
          'aiConversations': 'private assistant transcript',
          'privateJournal': 'secret journal body',
        },
      ),
    ],
  };

  @override
  Stream<ContentList> watchCollection(ContentSchema schema) {
    return Stream.value(
      ContentList(
        records: _records[schema.collection] ?? const <ContentRecord>[],
        isFromCache: false,
      ),
    );
  }

  @override
  Future<int> count(String collection) async =>
      _records[collection]?.length ?? 0;

  @override
  String newDocumentId(String collection) => 'generated-id';

  @override
  Future<void> saveContent(ContentWrite write) async {
    writes.add(write);
  }

  final patches = <ContentPatch>[];

  @override
  Future<void> patchContent({
    required ContentSchema schema,
    required String documentId,
    required Map<String, dynamic> patch,
    required String actorUid,
    required Set<AdminRole> roles,
  }) async {
    patches.add(
      ContentPatch(schema: schema, documentId: documentId, values: patch),
    );
  }

  @override
  Future<void> patchContentBatch({
    required List<ContentPatch> patches,
    required String actorUid,
    required Set<AdminRole> roles,
  }) async {
    this.patches.addAll(patches);
  }

  final deletes = <String>[];

  @override
  Future<void> deleteContent({
    required ContentSchema schema,
    required String documentId,
    required Set<AdminRole> roles,
  }) async {
    if (!schema.canDelete(roles)) {
      throw StateError('Deletion is not permitted for this role.');
    }
    deletes.add('${schema.collection}/$documentId');
  }
}

class FakeAiAdminRepository implements AiAdminRepository {
  FakeAiAdminRepository() {
    _data = <String, dynamic>{
      'config': const AiCompanionConfig(
        enabled: true,
        textChatEnabled: true,
        voiceCallEnabled: true,
        model: 'gemini-3.5-flash-lite',
        dailyRequestLimit: 20,
        monthlyRequestLimit: 200,
        perMinuteRequestLimit: 5,
        maxVoiceDurationSeconds: 300,
        audioRecommendationsEnabled: true,
        maintenanceMode: false,
        monthlyBudgetUsd: 25,
      ).toMap(),
      'hasApiKey': true,
      'connection': <String, dynamic>{
        'status': 'untested',
        'message': 'Not tested',
        'testedAt': null,
      },
      'supportedModels': const <String>[
        'gemini-3.5-flash-lite',
        'gemini-2.5-flash-lite',
      ],
      'usage': <String, dynamic>{
        'totalTextRequests': 42,
        'totalVoiceRequests': 3,
        'totalVoiceSeconds': 180,
        'estimatedCostUsd': 0.125,
        'dailyRequests': 5,
        'monthlyRequests': 20,
        'monthlyEstimatedCostUsd': 0.1,
        'remainingBudgetUsd': 24.9,
      },
      'recentErrors': const <Object?>[],
    };
  }

  late Map<String, dynamic> _data;
  AiCompanionConfig? saved;
  int loadCalls = 0;
  int testCalls = 0;

  @override
  Future<AiAdminDashboard> loadDashboard() async {
    loadCalls++;
    return AiAdminDashboard.fromMap(_data);
  }

  @override
  Future<AiAdminDashboard> saveConfig(AiCompanionConfig config) async {
    saved = config;
    _data['config'] = config.toMap();
    return loadDashboard();
  }

  @override
  Future<String> testConnection() async {
    testCalls++;
    _data['connection'] = <String, dynamic>{
      'status': 'connected',
      'message': 'Gemini connection succeeded.',
      'testedAt': '2026-12-23T00:00:00.000Z',
    };
    return 'Connected to Gemini.';
  }
}

class FakeMediaPicker implements MediaPicker {
  @override
  Future<PickedMedia?> pick(MediaKind kind) async => null;
}

class FakeMediaUploader implements MediaUploader, PremiumAudioUploader {
  @override
  Future<UploadedMedia> upload({
    required String collection,
    required String documentId,
    required MediaKind kind,
    required PickedMedia file,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(1);
    return const UploadedMedia(
      downloadUrl: 'https://example.test/public-file',
      path: 'media/public/test/file',
    );
  }

  @override
  Future<String> uploadPremiumAudio({
    required String episodeId,
    required PickedMedia file,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(1);
    return 'media/private/audioEpisodeAssets/$episodeId/file.wav';
  }

  @override
  Future<void> delete(UploadedMedia upload) async {}
}
