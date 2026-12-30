import 'remote_content.dart';
import 'audio_catalog.dart';
import 'wellness_catalog.dart';

class RemoteParsedCollection {
  const RemoteParsedCollection({
    required this.items,
    required this.documents,
    required this.rejectedDocumentCount,
  });

  final List<Object?> items;
  final List<RemoteDocument> documents;
  final int rejectedDocumentCount;
}

abstract final class RemoteContentParser {
  static const _professionalFields = [
    'userId',
    'nameBn',
    'nameEn',
    'specialtyBn',
    'specialtyEn',
    'qualificationsBn',
    'qualificationsEn',
    'bioBn',
    'bioEn',
    'photoUrl',
    'videoUrl',
    'consultationFeeCents',
    'currency',
    'experienceYears',
    'consultationMethods',
    'verificationStatus',
    'verified',
    'isPublic',
    'verifiedBy',
    'verifiedAt',
    'subSpecialtyBn',
    'subSpecialtyEn',
    'hospitalBn',
    'hospitalEn',
    'languages',
    'onlineStatus',
    'consultationDurationMinutes',
  ];
  static const _slotFields = [
    'doctorId',
    'startAt',
    'endAt',
    'active',
    'bookedAppointmentId',
  ];
  static const _audioFields = [
    'titleBn',
    'titleEn',
    'descriptionBn',
    'descriptionEn',
    'category',
    'durationSeconds',
    'audioUrl',
    'premium',
    'published',
    'order',
  ];
  static const _seriesFields = [
    'titleBn',
    'titleEn',
    'descriptionBn',
    'descriptionEn',
    'category',
    'coverUrl',
    'narratorBn',
    'narratorEn',
    'premiumOnly',
    'episodeCount',
    'totalDurationSeconds',
    'published',
    'order',
  ];
  static const _episodeFields = [
    'seriesId',
    'episodeNo',
    'titleBn',
    'titleEn',
    'descriptionBn',
    'descriptionEn',
    'durationSeconds',
    'isFree',
    'audioUrl',
    'published',
    'order',
  ];
  static const _playlistFields = [
    'titleBn',
    'titleEn',
    'descriptionBn',
    'descriptionEn',
    'coverUrl',
    'items',
    'itemCount',
    'premiumOnly',
    'featured',
    'published',
    'order',
  ];
  static const _categoryFields = [
    'nameBn',
    'nameEn',
    'slug',
    'kind',
    'descriptionBn',
    'descriptionEn',
    'imageUrl',
    'featured',
    'active',
    'published',
    'order',
  ];
  static const _planFields = [
    'titleBn',
    'titleEn',
    'descriptionBn',
    'descriptionEn',
    'priceCents',
    'currency',
    'interval',
    'featuresBn',
    'featuresEn',
    'active',
    'order',
  ];
  static const _wellnessFields = [
    'titleBn',
    'titleEn',
    'descriptionBn',
    'descriptionEn',
    'kind',
    'cycles',
    'phases',
    'published',
    'order',
  ];
  static const _bannerFields = [
    'titleBn',
    'titleEn',
    'bodyBn',
    'bodyEn',
    'imageUrl',
    'actionRoute',
    'published',
    'startAt',
    'endAt',
    'order',
  ];
  static const _faqFields = [
    'questionBn',
    'questionEn',
    'answerBn',
    'answerEn',
    'published',
    'order',
  ];
  static const _settingsFields = [
    'isPublic',
    'categories',
    'announcements',
    'featuredAudioId',
    'featuredTrackId',
    'home',
  ];
  static const _medicineFields = [
    'nameBn',
    'nameEn',
    'genericName',
    'category',
    'priceCents',
    'currency',
    'prescriptionRequired',
    'packSize',
    'descriptionBn',
    'descriptionEn',
    'imageUrl',
  ];
  static const _routes = {
    '/audio',
    '/wellness',
    '/doctors',
    '/premium',
    '/faqs',
  };

  static RemoteParsedCollection parse(
    String collection,
    List<RemoteDocument> documents, {
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    return switch (collection) {
      RemoteCollections.professionals => _parseProfessionals(documents),
      RemoteCollections.availabilitySlots => _parseSlots(documents, clock),
      RemoteCollections.audioContent => _parseOrdered(
        collection,
        documents,
        _audioFields,
        _audio,
      ),
      RemoteCollections.audioSeries => _parseOrdered(
        collection,
        documents,
        _seriesFields,
        _series,
      ),
      RemoteCollections.audioEpisodes => _parseOrdered(
        collection,
        documents,
        _episodeFields,
        _episode,
      ),
      RemoteCollections.audioPlaylists => _parseOrdered(
        collection,
        documents,
        _playlistFields,
        _playlist,
      ),
      RemoteCollections.categories => _parseOrdered(
        collection,
        documents,
        _categoryFields,
        _category,
      ),
      RemoteCollections.premiumPlans => _parseOrdered(
        collection,
        documents,
        _planFields,
        _plan,
      ),
      RemoteCollections.wellnessActivities => _parseOrdered(
        collection,
        documents,
        _wellnessFields,
        _wellness,
      ),
      RemoteCollections.banners => _parseBanners(documents, clock),
      RemoteCollections.faqs => _parseOrdered(
        collection,
        documents,
        _faqFields,
        _faq,
      ),
      RemoteCollections.appSettings => _parseSettings(documents),
      RemoteCollections.medicines => _parseMedicines(documents),
      _ => const RemoteParsedCollection(
        items: [],
        documents: [],
        rejectedDocumentCount: 0,
      ),
    };
  }

  static RemoteParsedCollection _parseProfessionals(
    List<RemoteDocument> source,
  ) {
    final documents = [...source]..sort((a, b) => a.id.compareTo(b.id));
    final result = _parseDocuments(
      documents,
      _professionalFields,
      _professional,
    );
    result.items.sort(
      (a, b) => (a as RemoteProfessional).nameEn.toLowerCase().compareTo(
        (b as RemoteProfessional).nameEn.toLowerCase(),
      ),
    );
    return result;
  }

  static RemoteParsedCollection _parseSlots(
    List<RemoteDocument> documents,
    DateTime now,
  ) {
    final result = _parseDocuments(
      documents,
      _slotFields,
      (id, data) => _slot(id, data, now),
    );
    result.items.sort(
      (a, b) => (a as RemoteAvailabilitySlot).startAt.compareTo(
        (b as RemoteAvailabilitySlot).startAt,
      ),
    );
    return result;
  }

  static RemoteParsedCollection _parseOrdered(
    String collection,
    List<RemoteDocument> source,
    List<String> fields,
    Object? Function(String, Map<String, dynamic>) parser,
  ) {
    final documents = [...source]..sort(_orderThenId);
    return _parseDocuments(documents, fields, parser);
  }

  static RemoteParsedCollection _parseMedicines(
    List<RemoteDocument> source,
  ) {
    final documents = [...source]..sort((a, b) => a.id.compareTo(b.id));
    final result = _parseDocuments(
      documents,
      _medicineFields,
      _medicine,
    );
    result.items.sort((a, b) {
      final left = a as RemoteMedicine;
      final right = b as RemoteMedicine;
      final byName = left.nameEn.toLowerCase().compareTo(
        right.nameEn.toLowerCase(),
      );
      return byName != 0 ? byName : left.id.compareTo(right.id);
    });
    return result;
  }

  static RemoteMedicine? _medicine(String id, Map<String, dynamic> data) {
    if (data['active'] != true || data['published'] != true) return null;
    final nameEn = _text(data, 'nameEn');
    final nameBn = _text(data, 'nameBn');
    final displayName = nameEn ?? nameBn;
    final price = _int(data, 'priceCents');
    if (displayName == null ||
        price == null ||
        price < 0 ||
        !_optionalTextValid(data, 'genericName') ||
        !_optionalTextValid(data, 'packSize') ||
        !_optionalTextValid(data, 'descriptionBn') ||
        !_optionalTextValid(data, 'descriptionEn'))
      return null;
    return RemoteMedicine(
      id: id,
      nameBn: nameBn ?? displayName,
      nameEn: nameEn ?? displayName,
      genericName: _optionalText(data, 'genericName'),
      category: MedicineCategory.fromName(data['category']),
      priceCents: price,
      currency: _currency(data['currency']) ?? 'BDT',
      prescriptionRequired: data['prescriptionRequired'] == true,
      packSize: _optionalText(data, 'packSize'),
      descriptionBn: _optionalText(data, 'descriptionBn'),
      descriptionEn: _optionalText(data, 'descriptionEn'),
      // A malformed image URL falls back to the built-in placeholder rather
      // than hiding a published medicine from the catalogue.
      imageUrl: _optionalUrl(data, 'imageUrl'),
    );
  }

  static RemoteParsedCollection _parseBanners(
    List<RemoteDocument> source,
    DateTime now,
  ) {
    final documents = [...source]..sort(_orderThenId);
    return _parseDocuments(
      documents,
      _bannerFields,
      (id, data) => _banner(id, data, now),
    );
  }

  static RemoteParsedCollection _parseDocuments(
    List<RemoteDocument> source,
    List<String> fields,
    Object? Function(String, Map<String, dynamic>) parser,
  ) {
    final items = <Object?>[];
    final documents = <RemoteDocument>[];
    var rejected = 0;
    for (final document in source) {
      if (!_validId(document.id)) {
        rejected++;
        continue;
      }
      try {
        final item = parser(document.id, document.data);
        if (item == null) {
          rejected++;
          continue;
        }
        items.add(item);
        documents.add(
          RemoteDocument(document.id, _pick(document.data, fields)),
        );
      } catch (_) {
        rejected++;
      }
    }
    return RemoteParsedCollection(
      items: items,
      documents: documents,
      rejectedDocumentCount: rejected,
    );
  }

  static RemoteProfessional? _professional(
    String id,
    Map<String, dynamic> data,
  ) {
    if (data['verificationStatus'] != 'verified' ||
        data['verified'] != true ||
        data['isPublic'] != true)
      return null;
    final nameBn = _text(data, 'nameBn');
    final nameEn = _text(data, 'nameEn');
    final specialtyBn = _text(data, 'specialtyBn');
    final specialtyEn = _text(data, 'specialtyEn');
    final fee = _int(data, 'consultationFeeCents');
    final currency = _currency(data['currency']);
    final verifiedBy = _text(data, 'verifiedBy');
    final verifiedAt = _date(data['verifiedAt']);
    if (nameBn == null ||
        nameEn == null ||
        specialtyBn == null ||
        specialtyEn == null ||
        fee == null ||
        fee < 0 ||
        currency == null ||
        verifiedBy == null ||
        verifiedAt == null ||
        !_optionalTextValid(data, 'qualificationsBn') ||
        !_optionalTextValid(data, 'qualificationsEn') ||
        !_optionalTextValid(data, 'bioBn') ||
        !_optionalTextValid(data, 'bioEn') ||
        !_optionalUrlValid(data, 'photoUrl') ||
        !_optionalUrlValid(data, 'videoUrl'))
      return null;
    return RemoteProfessional(
      id: id,
      userId: _text(data, 'userId') ?? '',
      nameBn: nameBn,
      nameEn: nameEn,
      specialtyBn: specialtyBn,
      specialtyEn: specialtyEn,
      qualificationsBn: _optionalText(data, 'qualificationsBn'),
      qualificationsEn: _optionalText(data, 'qualificationsEn'),
      bioBn: _optionalText(data, 'bioBn'),
      bioEn: _optionalText(data, 'bioEn'),
      photoUrl: _optionalUrl(data, 'photoUrl'),
      videoUrl: _optionalUrl(data, 'videoUrl'),
      consultationFeeCents: fee,
      currency: currency,
      experienceYears: _int(data, 'experienceYears') ?? 0,
      consultationMethods: _methods(data['consultationMethods']),
      verifiedBy: verifiedBy,
      verifiedAt: verifiedAt,
      subSpecialtyBn: _optionalText(data, 'subSpecialtyBn'),
      subSpecialtyEn: _optionalText(data, 'subSpecialtyEn'),
      hospitalBn: _optionalText(data, 'hospitalBn'),
      hospitalEn: _optionalText(data, 'hospitalEn'),
      languages: _languages(data['languages']),
      onlineStatus: DoctorOnlineStatus.fromName(data['onlineStatus']),
      consultationDurationMinutes: _optionalDuration(
        data['consultationDurationMinutes'],
      ),
    );
  }

  static List<String> _languages(Object? value) {
    if (value is! List) return const [];
    final result = <String>[];
    for (final item in value) {
      if (item is! String) continue;
      final trimmed = item.trim();
      if (trimmed.isEmpty || trimmed.length > 60) continue;
      if (!result.contains(trimmed)) result.add(trimmed);
      if (result.length == 8) break;
    }
    return List<String>.unmodifiable(result);
  }

  /// Consultation length is optional and only rendered when it is a sane value.
  static int? _optionalDuration(Object? value) {
    if (value is! int || value < 5 || value > 240) return null;
    return value;
  }

  static List<String> _methods(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<String>()
        .where((item) => item == 'online' || item == 'inPerson')
        .toList(growable: false);
  }

  static RemoteAvailabilitySlot? _slot(
    String id,
    Map<String, dynamic> data,
    DateTime now,
  ) {
    if (data['active'] != true) return null;
    final doctorId = _text(data, 'doctorId');
    final startAt = _date(data['startAt']);
    final endAt = _date(data['endAt']);
    final booked = data['bookedAppointmentId'];
    if (doctorId == null ||
        startAt == null ||
        endAt == null ||
        !endAt.isAfter(startAt) ||
        !endAt.isAfter(now) ||
        (booked != null && (booked is! String || booked.trim().isNotEmpty))) {
      return null;
    }
    return RemoteAvailabilitySlot(
      id: id,
      doctorId: doctorId,
      startAt: startAt,
      endAt: endAt,
    );
  }

  static AudioTrack? _audio(String id, Map<String, dynamic> data) {
    if (data['published'] != true || data['premium'] != false) return null;
    final titleBn = _text(data, 'titleBn');
    final titleEn = _text(data, 'titleEn');
    final seconds = _int(data, 'durationSeconds');
    final audioUrl = _httpsUrl(data['audioUrl']);
    final order = _int(data, 'order');
    final category = _enumByName(AudioCategory.values, data['category']);
    if (titleBn == null ||
        titleEn == null ||
        seconds == null ||
        seconds <= 0 ||
        audioUrl == null ||
        order == null ||
        category == null ||
        !_optionalTextValid(data, 'descriptionBn') ||
        !_optionalTextValid(data, 'descriptionEn'))
      return null;
    return AudioTrack(
      id: id,
      titleBn: titleBn,
      titleEn: titleEn,
      descriptionBn: _optionalText(data, 'descriptionBn'),
      descriptionEn: _optionalText(data, 'descriptionEn'),
      category: category,
      duration: Duration(seconds: seconds),
      assetPath: '',
      audioUrl: audioUrl,
      premium: data['premium'] as bool,
      demo: false,
    );
  }

  static RemoteAudioSeries? _series(String id, Map<String, dynamic> data) {
    if (data['published'] != true) return null;
    final titleBn = _text(data, 'titleBn');
    final titleEn = _text(data, 'titleEn');
    final category = _enumByName(AudioCategory.values, data['category']);
    final episodeCount = _int(data, 'episodeCount');
    final order = _int(data, 'order');
    if (titleBn == null ||
        titleEn == null ||
        category == null ||
        episodeCount == null ||
        episodeCount < 0 ||
        order == null ||
        !_optionalTextValid(data, 'descriptionBn') ||
        !_optionalTextValid(data, 'descriptionEn') ||
        !_optionalTextValid(data, 'narratorBn') ||
        !_optionalTextValid(data, 'narratorEn'))
      return null;
    final coverUrl = data['coverUrl'] == null ? null : _httpsUrl(data['coverUrl']);
    if (data['coverUrl'] != null && coverUrl == null) return null;
    return RemoteAudioSeries(
      id: id,
      titleBn: titleBn,
      titleEn: titleEn,
      category: category,
      premiumOnly: data['premiumOnly'] == true,
      episodeCount: episodeCount,
      order: order,
      descriptionBn: _optionalText(data, 'descriptionBn'),
      descriptionEn: _optionalText(data, 'descriptionEn'),
      coverUrl: coverUrl,
      narratorBn: _optionalText(data, 'narratorBn'),
      narratorEn: _optionalText(data, 'narratorEn'),
      totalDurationSeconds: _int(data, 'totalDurationSeconds') ?? 0,
    );
  }

  static RemoteAudioEpisode? _episode(String id, Map<String, dynamic> data) {
    if (data['published'] != true) return null;
    final seriesId = _text(data, 'seriesId');
    final episodeNo = _int(data, 'episodeNo');
    final titleBn = _text(data, 'titleBn');
    final titleEn = _text(data, 'titleEn');
    final seconds = _int(data, 'durationSeconds');
    final isFree = data['isFree'];
    final order = _int(data, 'order');
    if (seriesId == null ||
        episodeNo == null ||
        episodeNo < 1 ||
        titleBn == null ||
        titleEn == null ||
        seconds == null ||
        seconds <= 0 ||
        isFree is! bool ||
        order == null ||
        !_optionalTextValid(data, 'descriptionBn') ||
        !_optionalTextValid(data, 'descriptionEn'))
      return null;
    // A premium episode must never ship a public URL to the device.
    final audioUrl = isFree ? _httpsUrl(data['audioUrl']) : null;
    if (isFree && audioUrl == null) return null;
    return RemoteAudioEpisode(
      id: id,
      seriesId: seriesId,
      episodeNo: episodeNo,
      titleBn: titleBn,
      titleEn: titleEn,
      duration: Duration(seconds: seconds),
      isFree: isFree,
      order: order,
      descriptionBn: _optionalText(data, 'descriptionBn'),
      descriptionEn: _optionalText(data, 'descriptionEn'),
      audioUrl: audioUrl,
    );
  }

  static RemoteAudioPlaylist? _playlist(
    String id,
    Map<String, dynamic> data,
  ) {
    if (data['published'] != true) return null;
    final titleBn = _text(data, 'titleBn');
    final order = _int(data, 'order');
    if (titleBn == null ||
        order == null ||
        !_optionalTextValid(data, 'titleEn') ||
        !_optionalTextValid(data, 'descriptionBn') ||
        !_optionalTextValid(data, 'descriptionEn'))
      return null;
    final coverUrl = data['coverUrl'] == null
        ? null
        : _httpsUrl(data['coverUrl']);
    if (data['coverUrl'] != null && coverUrl == null) return null;
    return RemoteAudioPlaylist(
      id: id,
      titleBn: titleBn,
      titleEn: _optionalText(data, 'titleEn'),
      items: _playlistItems(data['items']),
      order: order,
      descriptionBn: _optionalText(data, 'descriptionBn'),
      descriptionEn: _optionalText(data, 'descriptionEn'),
      coverUrl: coverUrl,
      premiumOnly: data['premiumOnly'] == true,
      featured: data['featured'] == true,
    );
  }

  static List<String> _playlistItems(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<String>()
        .where(
          (item) => item.startsWith('track:') || item.startsWith('episode:'),
        )
        .toList(growable: false);
  }

  static RemoteAudioCategory? _category(
    String id,
    Map<String, dynamic> data,
  ) {
    if (data['published'] != true ||
        data['kind'] != 'audio' ||
        data['active'] == false)
      return null;
    final slug = _text(data, 'slug');
    final nameBn = _text(data, 'nameBn');
    final nameEn = _text(data, 'nameEn');
    final order = _int(data, 'order');
    if (slug == null ||
        nameBn == null ||
        nameEn == null ||
        order == null ||
        !_optionalTextValid(data, 'descriptionBn') ||
        !_optionalTextValid(data, 'descriptionEn'))
      return null;
    final imageUrl = data['imageUrl'] == null
        ? null
        : _httpsUrl(data['imageUrl']);
    if (data['imageUrl'] != null && imageUrl == null) return null;
    return RemoteAudioCategory(
      id: id,
      slug: slug,
      nameBn: nameBn,
      nameEn: nameEn,
      order: order,
      descriptionBn: _optionalText(data, 'descriptionBn'),
      descriptionEn: _optionalText(data, 'descriptionEn'),
      imageUrl: imageUrl,
      featured: data['featured'] == true,
    );
  }

  static RemotePremiumPlan? _plan(String id, Map<String, dynamic> data) {
    if (data['active'] != true) return null;
    final titleBn = _text(data, 'titleBn');
    final titleEn = _text(data, 'titleEn');
    final price = _int(data, 'priceCents');
    final currency = _currency(data['currency']);
    final order = _int(data, 'order');
    final featuresBn = _stringList(data['featuresBn']);
    final featuresEn = _stringList(data['featuresEn']);
    final interval = _enumByName(RemotePlanInterval.values, data['interval']);
    if (titleBn == null ||
        titleEn == null ||
        price == null ||
        price < 0 ||
        currency == null ||
        order == null ||
        featuresBn == null ||
        featuresEn == null ||
        interval == null ||
        !_optionalTextValid(data, 'descriptionBn') ||
        !_optionalTextValid(data, 'descriptionEn'))
      return null;
    return RemotePremiumPlan(
      id: id,
      titleBn: titleBn,
      titleEn: titleEn,
      descriptionBn: _optionalText(data, 'descriptionBn'),
      descriptionEn: _optionalText(data, 'descriptionEn'),
      priceCents: price,
      currency: currency,
      interval: interval,
      featuresBn: featuresBn,
      featuresEn: featuresEn,
      order: order,
    );
  }

  static WellnessActivity? _wellness(String id, Map<String, dynamic> data) {
    if (data['published'] != true) return null;
    final titleBn = _text(data, 'titleBn');
    final titleEn = _text(data, 'titleEn');
    final kind = _enumByName(WellnessKind.values, data['kind']);
    final cycles = _int(data, 'cycles');
    final order = _int(data, 'order');
    final phases = _phases(data['phases']);
    if (titleBn == null ||
        titleEn == null ||
        kind == null ||
        cycles == null ||
        cycles <= 0 ||
        cycles > 100 ||
        order == null ||
        phases == null ||
        !_optionalTextValid(data, 'descriptionBn') ||
        !_optionalTextValid(data, 'descriptionEn'))
      return null;
    return WellnessActivity(
      id: id,
      titleBn: titleBn,
      titleEn: titleEn,
      descriptionBn: _optionalText(data, 'descriptionBn'),
      descriptionEn: _optionalText(data, 'descriptionEn'),
      kind: kind,
      cycles: cycles,
      phases: phases,
    );
  }

  static List<WellnessPhase>? _phases(Object? value) {
    if (value is! List || value.isEmpty || value.length > 50) return null;
    final phases = <WellnessPhase>[];
    for (final item in value) {
      if (item is! Map) return null;
      final data = <String, dynamic>{
        for (final entry in item.entries)
          if (entry.key is String) entry.key as String: entry.value,
      };
      final labelBn = _text(data, 'labelBn');
      final labelEn = _text(data, 'labelEn');
      final seconds = _int(data, 'seconds');
      final scale = data['breathScale'];
      if (labelBn == null ||
          labelEn == null ||
          seconds == null ||
          seconds <= 0 ||
          seconds > 3600 ||
          (scale != null &&
              (scale is! num || !scale.isFinite || scale <= 0 || scale > 2)) ||
          !_optionalTextValid(data, 'hintBn') ||
          !_optionalTextValid(data, 'hintEn'))
        return null;
      phases.add(
        WellnessPhase(
          labelBn: labelBn,
          labelEn: labelEn,
          hintBn: _optionalText(data, 'hintBn'),
          hintEn: _optionalText(data, 'hintEn'),
          seconds: seconds,
          breathScale: scale == null ? 1 : scale.toDouble(),
        ),
      );
    }
    return List.unmodifiable(phases);
  }

  static RemoteBanner? _banner(
    String id,
    Map<String, dynamic> data,
    DateTime now,
  ) {
    if (data['published'] != true) return null;
    final titleBn = _text(data, 'titleBn');
    final titleEn = _text(data, 'titleEn');
    final order = _int(data, 'order');
    final startAt = _date(data['startAt']);
    final endAt = _date(data['endAt']);
    final routeValue = data['actionRoute'];
    if (titleBn == null ||
        titleEn == null ||
        order == null ||
        (data['startAt'] != null && startAt == null) ||
        (data['endAt'] != null && endAt == null) ||
        (startAt != null && startAt.isAfter(now)) ||
        (endAt != null && !endAt.isAfter(now)) ||
        (startAt != null && endAt != null && !endAt.isAfter(startAt)) ||
        (routeValue != null && routeValue is! String) ||
        !_optionalTextValid(data, 'bodyBn') ||
        !_optionalTextValid(data, 'bodyEn') ||
        !_optionalUrlValid(data, 'imageUrl'))
      return null;
    final route = routeValue is String && _routes.contains(routeValue)
        ? routeValue
        : null;
    return RemoteBanner(
      id: id,
      titleBn: titleBn,
      titleEn: titleEn,
      bodyBn: _optionalText(data, 'bodyBn'),
      bodyEn: _optionalText(data, 'bodyEn'),
      imageUrl: _optionalUrl(data, 'imageUrl'),
      actionRoute: route,
      order: order,
    );
  }

  static RemoteFaq? _faq(String id, Map<String, dynamic> data) {
    if (data['published'] != true) return null;
    final questionBn = _text(data, 'questionBn');
    final questionEn = _text(data, 'questionEn');
    final answerBn = _text(data, 'answerBn');
    final answerEn = _text(data, 'answerEn');
    final order = _int(data, 'order');
    if (questionBn == null ||
        questionEn == null ||
        answerBn == null ||
        answerEn == null ||
        order == null)
      return null;
    return RemoteFaq(
      id: id,
      questionBn: questionBn,
      questionEn: questionEn,
      answerBn: answerBn,
      answerEn: answerEn,
      order: order,
    );
  }

  static RemoteParsedCollection _parseSettings(List<RemoteDocument> source) {
    final documents = <RemoteDocument>[];
    final categories = <AudioCategory>[];
    final announcements = <RemoteAnnouncement>[];
    String? featuredAudioId;
    var rejected = 0;
    final sorted = [...source]..sort((a, b) => a.id.compareTo(b.id));
    for (final document in sorted) {
      if (!_validId(document.id) || document.data['isPublic'] != true) {
        rejected++;
        continue;
      }
      final data = document.data;
      final rawCategories = data['categories'];
      if (rawCategories is List) {
        for (final value in rawCategories) {
          final category = _enumByName(AudioCategory.values, value);
          if (category != null && !categories.contains(category)) {
            categories.add(category);
          }
        }
      }
      final rawAnnouncements = data['announcements'];
      if (rawAnnouncements is List) {
        for (final value in rawAnnouncements.take(20)) {
          if (value is! Map || value['published'] == false) continue;
          final item = <String, dynamic>{
            for (final entry in value.entries)
              if (entry.key is String) entry.key as String: entry.value,
          };
          final titleBn = _text(item, 'titleBn');
          final titleEn = _text(item, 'titleEn');
          if (titleBn == null ||
              titleEn == null ||
              !_optionalTextValid(item, 'bodyBn') ||
              !_optionalTextValid(item, 'bodyEn'))
            continue;
          announcements.add(
            RemoteAnnouncement(
              titleBn: titleBn,
              titleEn: titleEn,
              bodyBn: _optionalText(item, 'bodyBn'),
              bodyEn: _optionalText(item, 'bodyEn'),
            ),
          );
        }
      }
      featuredAudioId =
          _safeIdValue(data['featuredAudioId']) ??
          _safeIdValue(data['featuredTrackId']) ??
          featuredAudioId;
      final home = data['home'];
      if (home is Map) {
        featuredAudioId =
            _safeIdValue(home['featuredAudioId']) ??
            _safeIdValue(home['featuredTrackId']) ??
            featuredAudioId;
      }
      documents.add(RemoteDocument(document.id, _sanitizeSettings(data)));
    }
    return RemoteParsedCollection(
      items: documents.isEmpty
          ? []
          : [
              RemoteAppSettings(
                categories: List.unmodifiable(categories),
                announcements: List.unmodifiable(announcements),
                featuredAudioId: featuredAudioId,
              ),
            ],
      documents: documents,
      rejectedDocumentCount: rejected,
    );
  }

  static Map<String, dynamic> _sanitizeSettings(Map<String, dynamic> data) {
    final sanitized = _pick(data, _settingsFields);
    final home = sanitized['home'];
    if (home is Map) {
      sanitized['home'] = {
        for (final key in ['featuredAudioId', 'featuredTrackId'])
          if (_safeIdValue(home[key]) case final id?) key: id,
      };
    }
    final announcements = sanitized['announcements'];
    if (announcements is List) {
      sanitized['announcements'] = [
        for (final item in announcements)
          if (item is Map)
            {
              for (final key in [
                'titleBn',
                'titleEn',
                'bodyBn',
                'bodyEn',
                'published',
              ])
                if (item.containsKey(key)) key: _jsonSafe(item[key]),
            },
      ];
    }
    return sanitized;
  }

  static int _orderThenId(RemoteDocument a, RemoteDocument b) {
    final left = a.data['order'];
    final right = b.data['order'];
    if (left is int && right is int && left != right) return left - right;
    if (left is int && right is! int) return -1;
    if (left is! int && right is int) return 1;
    return a.id.compareTo(b.id);
  }

  static String? _text(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! String) return null;
    final text = value.trim();
    if (text.isEmpty || text.length > 5000 || text.contains('\u0000')) {
      return null;
    }
    return text;
  }

  static bool _optionalTextValid(Map<String, dynamic> data, String key) {
    final value = data[key];
    return value == null ||
        (value is String && value.length <= 5000 && !value.contains('\u0000'));
  }

  static String _optionalText(Map<String, dynamic> data, String key) {
    final value = data[key];
    return value is String ? value.trim() : '';
  }

  static int? _int(Map<String, dynamic> data, String key) {
    final value = data[key];
    return value is int ? value : null;
  }

  static String? _currency(Object? value) {
    if (value is! String) return null;
    final currency = value.trim().toUpperCase();
    return RegExp(r'^[A-Z]{3}$').hasMatch(currency) ? currency : null;
  }

  static DateTime? _date(Object? value) {
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  static T? _enumByName<T extends Enum>(List<T> values, Object? name) {
    if (name is! String) return null;
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }

  static List<String>? _stringList(Object? value) {
    if (value is! List || value.length > 100) return null;
    final result = <String>[];
    for (final item in value) {
      if (item is! String || item.trim().isEmpty || item.length > 1000) {
        return null;
      }
      result.add(item.trim());
    }
    return List.unmodifiable(result);
  }

  static bool _optionalUrlValid(Map<String, dynamic> data, String key) {
    final value = data[key];
    return value == null ||
        (value is String && (value.trim().isEmpty || _httpsUrl(value) != null));
  }

  static String? _optionalUrl(Map<String, dynamic> data, String key) {
    final value = data[key];
    return value is String && value.trim().isNotEmpty ? _httpsUrl(value) : null;
  }

  static String? _httpsUrl(Object? value) {
    if (value is! String || value.length > 2048) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty)
      return null;
    return uri.toString();
  }

  static bool _validId(String id) =>
      id.isNotEmpty && id.length <= 128 && !id.contains('/');

  static String? _safeIdValue(Object? value) {
    if (value is! String) return null;
    final id = value.trim();
    return _validId(id) ? id : null;
  }

  static Map<String, dynamic> _pick(
    Map<String, dynamic> data,
    List<String> fields,
  ) {
    return {
      for (final field in fields)
        if (data.containsKey(field)) field: _jsonSafe(data[field]),
    };
  }

  static Object? _jsonSafe(Object? value) {
    if (value == null || value is String || value is bool || value is int) {
      return value;
    }
    if (value is double) return value.isFinite ? value : null;
    if (value is DateTime) return value.toUtc().toIso8601String();
    if (value is List) return value.map(_jsonSafe).toList();
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries)
          if (entry.key is String) entry.key as String: _jsonSafe(entry.value),
      };
    }
    return null;
  }
}
