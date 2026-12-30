import 'package:flutter/foundation.dart';

import 'audio_catalog.dart';
import 'wellness_catalog.dart';

String formatMinorUnits(int cents, String currency) {
  final whole = cents ~/ 100;
  final remainder = cents.remainder(100);
  final amount = remainder == 0
      ? '$whole'
      : '$whole.${remainder.toString().padLeft(2, '0')}';
  return currency == 'BDT' ? '৳$amount' : '$currency $amount';
}

abstract final class RemoteCollections {
  static const professionals = 'professionals';
  static const availabilitySlots = 'availabilitySlots';
  static const audioContent = 'audioContent';
  static const audioSeries = 'audioSeries';
  static const audioEpisodes = 'audioEpisodes';
  static const audioPlaylists = 'audioPlaylists';
  static const categories = 'categories';
  static const premiumPlans = 'premiumPlans';
  static const wellnessActivities = 'wellnessActivities';
  static const banners = 'banners';
  static const faqs = 'faqs';
  static const appSettings = 'appSettings';
  static const medicines = 'medicines';

  static const all = [
    professionals,
    availabilitySlots,
    audioContent,
    audioSeries,
    audioEpisodes,
    audioPlaylists,
    categories,
    premiumPlans,
    wellnessActivities,
    banners,
    faqs,
    appSettings,
    medicines,
  ];
}

@immutable
class RemoteDocument {
  const RemoteDocument(this.id, this.data);

  final String id;
  final Map<String, dynamic> data;
}

@immutable
class RemoteSnapshot {
  const RemoteSnapshot({
    required this.collection,
    required this.documents,
    required this.receivedAt,
    this.fromCache = false,
  });

  final String collection;
  final List<RemoteDocument> documents;
  final DateTime receivedAt;
  final bool fromCache;
}

@immutable
class RemoteAppointmentRequest {
  const RemoteAppointmentRequest({
    required this.doctorId,
    required this.doctorUserId,
    required this.slotId,
    required this.scheduledAt,
    required this.feeCents,
    required this.currency,
    required this.consultationMethod,
    required this.patientContact,
    this.patientName,
    this.patientNote,
  });

  final String doctorId;
  final String doctorUserId;
  final String slotId;
  final DateTime scheduledAt;
  final int feeCents;
  final String currency;
  final String consultationMethod;
  final String patientContact;
  final String? patientName;
  final String? patientNote;

  /// Payment is not collected inside the app. The booking is created as
  /// PAYMENT_PENDING / unpaid and only an admin can confirm the money, so no
  /// fake payment success is ever written.
  Map<String, dynamic> appointmentFields() {
    final name = patientName?.trim();
    final note = patientNote?.trim();
    return {
      'doctorId': doctorId,
      'doctorUserId': doctorUserId,
      'slotId': slotId,
      'scheduledAt': scheduledAt,
      'status': 'PAYMENT_PENDING',
      'paymentStatus': 'unpaid',
      'consultationMethod': consultationMethod,
      'feeCents': feeCents,
      'currency': currency,
      'patientContact': patientContact.trim(),
      if (name != null && name.isNotEmpty) 'patientName': name,
      if (note != null && note.isNotEmpty) 'patientNote': note,
    };
  }
}

class AnonymousAuthDisabledException implements Exception {
  const AnonymousAuthDisabledException();
}

abstract interface class RemoteContentRepository {
  Stream<RemoteSnapshot> watch(String collection);

  /// Returns the id of the created appointment document so the app can show the
  /// real booking reference instead of an invented one.
  Future<String> requestAppointment(RemoteAppointmentRequest request);

  /// The signed-in patient's own appointments only; the security rules refuse
  /// anybody else's records.
  Stream<List<RemoteAppointment>> watchMyAppointments();

  Future<void> submitPaymentReference(String appointmentId, String reference);

  Future<void> cancelAppointment(String appointmentId);

  bool get hasAuthenticatedUser;
}

/// A doctor's live presence. Presence is separate from bookability: a doctor can
/// be online while every slot is taken, so the UI never derives one from the
/// other.
enum DoctorOnlineStatus {
  online('অনলাইনে', 'Online'),
  busy('ব্যস্ত', 'Busy'),
  unavailable('সাময়িকভাবে অনুপলব্ধ', 'Temporarily unavailable'),
  offline('অফলাইন', 'Offline'),
  unknown('অবস্থা জানানো হয়নি', 'Status not set');

  const DoctorOnlineStatus(this.labelBn, this.labelEn);

  final String labelBn;
  final String labelEn;

  bool get isOnline => this == DoctorOnlineStatus.online;
  bool get isKnown => this != DoctorOnlineStatus.unknown;

  String label(bool bengali) => bengali ? labelBn : labelEn;

  static DoctorOnlineStatus fromName(Object? value) {
    if (value is! String || value.trim().isEmpty) {
      return DoctorOnlineStatus.unknown;
    }
    final needle = value.trim().toLowerCase();
    for (final status in DoctorOnlineStatus.values) {
      if (status.name == needle) return status;
    }
    return DoctorOnlineStatus.unknown;
  }
}

/// Patient-side view of one appointment record. Every field comes from
/// Firestore; nothing here is derived from a local guess.
@immutable
class RemoteAppointment {
  const RemoteAppointment({
    required this.id,
    required this.doctorId,
    required this.scheduledAt,
    required this.status,
    required this.paymentStatus,
    required this.feeCents,
    required this.currency,
    required this.consultationMethod,
    required this.patientName,
    required this.patientContact,
    required this.patientNote,
    required this.meetingUrl,
    required this.createdAt,
  });

  final String id;
  final String doctorId;
  final DateTime? scheduledAt;
  final String status;
  final String paymentStatus;
  final int feeCents;
  final String currency;
  final String consultationMethod;
  final String patientName;
  final String patientContact;
  final String patientNote;
  final String? meetingUrl;
  final DateTime? createdAt;

  String get fee => formatMinorUnits(feeCents, currency);

  AppointmentGroup get group => appointmentGroupOf(status);

  bool get canSubmitPayment => status == 'PAYMENT_PENDING';

  bool get canCancel => const {
    'PAYMENT_PENDING',
    'PAYMENT_RECEIVED',
    'PENDING_ADMIN_APPROVAL',
    'ADMIN_APPROVED',
    'DOCTOR_NOTIFIED',
    'TIME_PENDING',
    'TIME_CONFIRMED',
  }.contains(status);

  /// A consultation room only opens for a doctor-confirmed time that carries a
  /// real meeting link. An old booking can never reopen a finished session.
  bool get canJoin =>
      status == 'TIME_CONFIRMED' && (meetingUrl?.trim().isNotEmpty ?? false);

  String statusLabel(bool bengali) => appointmentStatusLabel(status, bengali);

  String paymentLabel(bool bengali) => switch (paymentStatus) {
    'submitted' => bengali ? 'পেমেন্ট জমা হয়েছে' : 'Payment submitted',
    'paid' || 'verified' => bengali ? 'পেমেন্ট যাচাইকৃত' : 'Payment verified',
    'refunded' => bengali ? 'রিফান্ড হয়েছে' : 'Refunded',
    _ => bengali ? 'পেমেন্ট বাকি' : 'Payment due',
  };

  String methodLabel(bool bengali) => consultationMethod == 'online'
      ? (bengali ? 'অনলাইন ভিডিও কল' : 'Online video call')
      : (bengali ? 'চেম্বারে সরাসরি' : 'In person at the chamber');
}

enum AppointmentGroup {
  paymentPending('পেমেন্ট অপেক্ষমাণ', 'Pending payment'),
  verification('পেমেন্ট যাচাই', 'Payment verification'),
  waitingSchedule('সময় নির্ধারণের অপেক্ষায়', 'Waiting for schedule'),
  confirmed('নিশ্চিত', 'Confirmed'),
  completed('সম্পন্ন', 'Completed'),
  cancelled('বাতিল', 'Cancelled');

  const AppointmentGroup(this.labelBn, this.labelEn);

  final String labelBn;
  final String labelEn;

  String label(bool bengali) => bengali ? labelBn : labelEn;
}

AppointmentGroup appointmentGroupOf(String status) => switch (status) {
  'PAYMENT_PENDING' => AppointmentGroup.paymentPending,
  'PAYMENT_RECEIVED' || 'PENDING_ADMIN_APPROVAL' => AppointmentGroup.verification,
  'ADMIN_APPROVED' ||
  'DOCTOR_NOTIFIED' ||
  'TIME_PENDING' => AppointmentGroup.waitingSchedule,
  'TIME_CONFIRMED' => AppointmentGroup.confirmed,
  'COMPLETED' => AppointmentGroup.completed,
  _ => AppointmentGroup.cancelled,
};

String appointmentStatusLabel(String status, bool bengali) {
  final bn = bengali;
  return switch (status) {
    'PAYMENT_PENDING' => bn ? 'পেমেন্ট অপেক্ষমাণ' : 'Payment pending',
    'PAYMENT_RECEIVED' => bn ? 'পেমেন্ট জমা হয়েছে' : 'Payment submitted',
    'PENDING_ADMIN_APPROVAL' =>
      bn ? 'অ্যাডমিন যাচাইয়ের অপেক্ষায়' : 'Pending admin approval',
    'ADMIN_APPROVED' => bn ? 'অ্যাডমিন অনুমোদিত' : 'Admin approved',
    'DOCTOR_NOTIFIED' => bn ? 'ডাক্তারকে জানানো হয়েছে' : 'Doctor notified',
    'TIME_PENDING' => bn ? 'সময় নির্ধারণের অপেক্ষায়' : 'Time pending',
    'TIME_CONFIRMED' => bn ? 'সময় নিশ্চিত' : 'Time confirmed',
    'COMPLETED' => bn ? 'সম্পন্ন' : 'Completed',
    'CANCELLED' => bn ? 'বাতিল' : 'Cancelled',
    'REJECTED' => bn ? 'প্রত্যাখ্যাত' : 'Rejected',
    'REFUNDED' => bn ? 'রিফান্ড হয়েছে' : 'Refunded',
    _ => bn ? 'অবস্থা অজানা' : 'Unknown status',
  };
}

@immutable
class RemoteProfessional {
  const RemoteProfessional({
    required this.id,
    required this.userId,
    required this.nameBn,
    required this.nameEn,
    required this.specialtyBn,
    required this.specialtyEn,
    required this.qualificationsBn,
    required this.qualificationsEn,
    required this.bioBn,
    required this.bioEn,
    required this.photoUrl,
    required this.videoUrl,
    required this.consultationFeeCents,
    required this.currency,
    required this.experienceYears,
    required this.consultationMethods,
    required this.verifiedBy,
    required this.verifiedAt,
    this.subSpecialtyBn = '',
    this.subSpecialtyEn = '',
    this.hospitalBn = '',
    this.hospitalEn = '',
    this.languages = const [],
    this.onlineStatus = DoctorOnlineStatus.unknown,
    this.consultationDurationMinutes,
  });

  final String id;
  final String userId;
  final String nameBn;
  final String nameEn;
  final String specialtyBn;
  final String specialtyEn;
  final String qualificationsBn;
  final String qualificationsEn;
  final String bioBn;
  final String bioEn;
  final String? photoUrl;
  final String? videoUrl;
  final int consultationFeeCents;
  final String currency;
  final int experienceYears;
  final List<String> consultationMethods;
  final String verifiedBy;
  final DateTime verifiedAt;
  final String subSpecialtyBn;
  final String subSpecialtyEn;
  final String hospitalBn;
  final String hospitalEn;
  final List<String> languages;
  final DoctorOnlineStatus onlineStatus;

  /// Only shown when the doctor's profile really declares a duration.
  final int? consultationDurationMinutes;

  bool get canBeBooked => userId.isNotEmpty;

  bool get isOnline => onlineStatus.isOnline;

  String consultationMethod() => consultationMethods.contains('online')
      ? 'online'
      : 'inPerson';

  String get fee => formatMinorUnits(consultationFeeCents, currency);

  String name(bool bengali) => bengali ? nameBn : nameEn;
  String specialty(bool bengali) => bengali ? specialtyBn : specialtyEn;
  String qualifications(bool bengali) =>
      bengali ? qualificationsBn : qualificationsEn;
  String bio(bool bengali) => bengali ? bioBn : bioEn;

  String subSpecialty(bool bengali) {
    final value = (bengali ? subSpecialtyBn : subSpecialtyEn).trim();
    if (value.isNotEmpty) return value;
    final fallback = (bengali ? subSpecialtyEn : subSpecialtyBn).trim();
    return fallback;
  }

  String hospital(bool bengali) {
    final value = (bengali ? hospitalBn : hospitalEn).trim();
    if (value.isNotEmpty) return value;
    return (bengali ? hospitalEn : hospitalBn).trim();
  }

  /// Case-insensitive match across name, specialty and sub-specialty, so search
  /// works in either language without extra indices.
  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    final haystack = [
      nameBn,
      nameEn,
      specialtyBn,
      specialtyEn,
      subSpecialtyBn,
      subSpecialtyEn,
      qualificationsBn,
      qualificationsEn,
      hospitalBn,
      hospitalEn,
    ].join(' ').toLowerCase();
    return haystack.contains(needle);
  }
}

@immutable
class RemoteAvailabilitySlot {
  const RemoteAvailabilitySlot({
    required this.id,
    required this.doctorId,
    required this.startAt,
    required this.endAt,
  });

  final String id;
  final String doctorId;
  final DateTime startAt;
  final DateTime endAt;
}

enum RemotePlanInterval { monthly, yearly }

@immutable
class RemotePremiumPlan {
  const RemotePremiumPlan({
    required this.id,
    required this.titleBn,
    required this.titleEn,
    required this.descriptionBn,
    required this.descriptionEn,
    required this.priceCents,
    required this.currency,
    required this.interval,
    required this.featuresBn,
    required this.featuresEn,
    required this.order,
  });

  final String id;
  final String titleBn;
  final String titleEn;
  final String descriptionBn;
  final String descriptionEn;
  final int priceCents;
  final String currency;
  final RemotePlanInterval interval;
  final List<String> featuresBn;
  final List<String> featuresEn;
  final int order;

  String title(bool bengali) => bengali ? titleBn : titleEn;
  String description(bool bengali) => bengali ? descriptionBn : descriptionEn;
  List<String> features(bool bengali) => bengali ? featuresBn : featuresEn;
}

@immutable
class RemoteBanner {
  const RemoteBanner({
    required this.id,
    required this.titleBn,
    required this.titleEn,
    required this.bodyBn,
    required this.bodyEn,
    required this.imageUrl,
    required this.actionRoute,
    required this.order,
  });

  final String id;
  final String titleBn;
  final String titleEn;
  final String bodyBn;
  final String bodyEn;
  final String? imageUrl;
  final String? actionRoute;
  final int order;

  String title(bool bengali) => bengali ? titleBn : titleEn;
  String body(bool bengali) => bengali ? bodyBn : bodyEn;
}

@immutable
class RemoteFaq {
  const RemoteFaq({
    required this.id,
    required this.questionBn,
    required this.questionEn,
    required this.answerBn,
    required this.answerEn,
    required this.order,
  });

  final String id;
  final String questionBn;
  final String questionEn;
  final String answerBn;
  final String answerEn;
  final int order;

  String question(bool bengali) => bengali ? questionBn : questionEn;
  String answer(bool bengali) => bengali ? answerBn : answerEn;
}

@immutable
class RemoteAnnouncement {
  const RemoteAnnouncement({
    required this.titleBn,
    required this.titleEn,
    required this.bodyBn,
    required this.bodyEn,
  });

  final String titleBn;
  final String titleEn;
  final String bodyBn;
  final String bodyEn;
}

@immutable
class RemoteAppSettings {
  const RemoteAppSettings({
    this.categories = const [],
    this.announcements = const [],
    this.featuredAudioId,
  });

  static const empty = RemoteAppSettings();

  final List<AudioCategory> categories;
  final List<RemoteAnnouncement> announcements;
  final String? featuredAudioId;
}

@immutable
class RemoteAudioSeries {
  const RemoteAudioSeries({
    required this.id,
    required this.titleBn,
    required this.titleEn,
    required this.category,
    required this.premiumOnly,
    required this.episodeCount,
    required this.order,
    this.descriptionBn,
    this.descriptionEn,
    this.coverUrl,
    this.narratorBn,
    this.narratorEn,
    this.totalDurationSeconds = 0,
  });

  final String id;
  final String titleBn;
  final String titleEn;
  final AudioCategory category;
  final bool premiumOnly;
  final int episodeCount;
  final int order;
  final String? descriptionBn;
  final String? descriptionEn;
  final String? coverUrl;
  final String? narratorBn;
  final String? narratorEn;
  final int totalDurationSeconds;

  Duration get totalDuration => Duration(seconds: totalDurationSeconds);
}

/// A listening category created in the Content Studio. Categories are display
/// metadata only; the app never derives access rights from them.
@immutable
class RemoteAudioCategory {
  const RemoteAudioCategory({
    required this.id,
    required this.slug,
    required this.nameBn,
    required this.nameEn,
    required this.order,
    this.descriptionBn,
    this.descriptionEn,
    this.imageUrl,
    this.featured = false,
  });

  final String id;
  final String slug;
  final String nameBn;
  final String nameEn;
  final int order;
  final String? descriptionBn;
  final String? descriptionEn;
  final String? imageUrl;
  final bool featured;

  String name(bool bengali) => bengali ? nameBn : nameEn;
}

/// A curated list of tracks and episodes. Items are "track:<id>" or
/// "episode:<id>" so ordering survives as a plain list.
@immutable
class RemoteAudioPlaylist {
  const RemoteAudioPlaylist({
    required this.id,
    required this.titleBn,
    required this.titleEn,
    required this.items,
    required this.order,
    this.descriptionBn,
    this.descriptionEn,
    this.coverUrl,
    this.premiumOnly = false,
    this.featured = false,
  });

  final String id;
  final String titleBn;
  final String titleEn;
  final List<String> items;
  final int order;
  final String? descriptionBn;
  final String? descriptionEn;
  final String? coverUrl;
  final bool premiumOnly;
  final bool featured;

  String title(bool bengali) =>
      bengali ? titleBn : (titleEn.isEmpty ? titleBn : titleEn);

  String? description(bool bengali) => bengali ? descriptionBn : descriptionEn;
}

/// One episode of a series. Premium episodes deliberately carry no public media
/// URL: the file never reaches the device until an entitlement check issues it.
@immutable
class RemoteAudioEpisode {
  const RemoteAudioEpisode({
    required this.id,
    required this.seriesId,
    required this.episodeNo,
    required this.titleBn,
    required this.titleEn,
    required this.duration,
    required this.isFree,
    required this.order,
    this.descriptionBn,
    this.descriptionEn,
    this.audioUrl,
  });

  final String id;
  final String seriesId;
  final int episodeNo;
  final String titleBn;
  final String titleEn;
  final Duration duration;
  final bool isFree;
  final int order;
  final String? descriptionBn;
  final String? descriptionEn;

  /// Present for free episodes only.
  final String? audioUrl;

  bool get requiresSubscription => !isFree;
}

/// Catalogue categories managed from the Admin Panel. Unknown values fall back
/// to [other] so a newly typed category never hides a published medicine.
enum MedicineCategory {
  painRelief('ব্যথা ও জ্বর', 'Pain & fever'),
  antibiotic('অ্যান্টিবায়োটিক', 'Antibiotics'),
  gastric('গ্যাস্ট্রিক ও হজম', 'Gastric & digestion'),
  respiratory('সর্দি, কাশি ও অ্যালার্জি', 'Cold, cough & allergy'),
  vitamin('ভিটামিন ও সাপ্লিমেন্ট', 'Vitamins & supplements'),
  diabetes('ডায়াবেটিস', 'Diabetes'),
  heart('হার্ট ও রক্তচাপ', 'Heart & blood pressure'),
  skin('ত্বক ও চুল', 'Skin & hair'),
  eyeEar('চোখ ও কান', 'Eye & ear'),
  neuro('স্নায়ু ও মানসিক স্বাস্থ্য', 'Neuro & mental health'),
  sexualHealth('পুরুষ স্বাস্থ্য', "Men's health"),
  firstAid('প্রাথমিক চিকিৎসা', 'First aid'),
  other('অন্যান্য', 'Other');

  const MedicineCategory(this.labelBn, this.labelEn);

  final String labelBn;
  final String labelEn;

  String label(bool bengali) => bengali ? labelBn : labelEn;

  static MedicineCategory fromName(Object? value) {
    if (value is! String) return MedicineCategory.other;
    for (final category in MedicineCategory.values) {
      if (category.name == value.trim()) return category;
    }
    return MedicineCategory.other;
  }
}

/// One medicine published by the pharmacy partner. Prices are always taken from
/// Firestore; the app never writes or adjusts them locally.
@immutable
class RemoteMedicine {
  const RemoteMedicine({
    required this.id,
    required this.nameBn,
    required this.nameEn,
    required this.genericName,
    required this.category,
    required this.priceCents,
    required this.currency,
    required this.prescriptionRequired,
    required this.packSize,
    required this.descriptionBn,
    required this.descriptionEn,
    required this.imageUrl,
  });

  final String id;
  final String nameBn;
  final String nameEn;
  final String genericName;
  final MedicineCategory category;
  final int priceCents;
  final String currency;
  final bool prescriptionRequired;
  final String packSize;
  final String descriptionBn;
  final String descriptionEn;
  final String? imageUrl;

  String name(bool bengali) {
    if (bengali && nameBn.trim().isNotEmpty) return nameBn.trim();
    return nameEn.trim().isNotEmpty ? nameEn.trim() : nameBn.trim();
  }

  String get price => formatMinorUnits(priceCents, currency);

  String? description(bool bengali) {
    final value = (bengali ? descriptionBn : descriptionEn).trim();
    return value.isEmpty ? null : value;
  }

  /// Case-insensitive match used by the pharmacy search field.
  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return nameBn.toLowerCase().contains(needle) ||
        nameEn.toLowerCase().contains(needle) ||
        genericName.toLowerCase().contains(needle);
  }
}

@immutable
class RemoteContentData {
  const RemoteContentData(this.collections);

  static const empty = RemoteContentData({});

  final Map<String, List<Object?>> collections;

  List<RemoteProfessional> get professionals =>
      _typed(RemoteCollections.professionals);
  List<RemoteAvailabilitySlot> get availabilitySlots =>
      _typed(RemoteCollections.availabilitySlots);
  List<AudioTrack> get audio => _typed(RemoteCollections.audioContent);
  List<RemoteAudioSeries> get audioSeries =>
      _typed(RemoteCollections.audioSeries);
  List<RemoteAudioEpisode> get audioEpisodes =>
      _typed(RemoteCollections.audioEpisodes);
  List<RemoteAudioPlaylist> get audioPlaylists =>
      _typed(RemoteCollections.audioPlaylists);
  List<RemoteAudioCategory> get audioCategories =>
      _typed(RemoteCollections.categories);

  RemoteAudioSeries? seriesById(String id) {
    for (final series in audioSeries) {
      if (series.id == id) return series;
    }
    return null;
  }

  /// Episodes of one series in playback order.
  List<RemoteAudioEpisode> episodesOf(String seriesId) {
    final items = audioEpisodes.where((item) => item.seriesId == seriesId).toList()
      ..sort((a, b) => a.episodeNo.compareTo(b.episodeNo));
    return List<RemoteAudioEpisode>.unmodifiable(items);
  }

  List<RemotePremiumPlan> get premiumPlans =>
      _typed(RemoteCollections.premiumPlans);
  List<WellnessActivity> get wellnessActivities =>
      _typed(RemoteCollections.wellnessActivities);
  List<RemoteBanner> get banners => _typed(RemoteCollections.banners);
  List<RemoteFaq> get faqs => _typed(RemoteCollections.faqs);

  /// Active + published medicines from the Admin Panel catalogue.
  List<RemoteMedicine> get medicines => _typed(RemoteCollections.medicines);

  RemoteAppSettings get settings {
    final items = collections[RemoteCollections.appSettings];
    if (items == null || items.isEmpty) return RemoteAppSettings.empty;
    final first = items.first;
    return first is RemoteAppSettings ? first : RemoteAppSettings.empty;
  }

  List<T> _typed<T>(String collection) {
    final items = collections[collection];
    if (items == null) return const [];
    return List<T>.unmodifiable(items.whereType<T>());
  }
}
