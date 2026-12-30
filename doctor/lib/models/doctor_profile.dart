/// Doctor domain models.
///
/// The field names and value ranges mirror `validProfessionalKeys()` in
/// `backend/firebase/firestore.rules`. Changing one without the other would be
/// rejected by the security rules, so keep them in sync.
library;

class DoctorProfile {
  const DoctorProfile({
    required this.userId,
    required this.nameBn,
    this.nameEn = '',
    required this.specialtyBn,
    this.specialtyEn = '',
    this.subSpecialtyBn = '',
    this.subSpecialtyEn = '',
    this.qualificationsBn = '',
    this.qualificationsEn = '',
    this.bioBn = '',
    this.bioEn = '',
    this.hospitalBn = '',
    this.hospitalEn = '',
    this.experienceYears = 0,
    this.consultationFeeCents = 0,
    this.currency = 'BDT',
    this.consultationMethods = const ['online'],
    this.languages = const ['বাংলা'],
    this.onlineStatus = 'offline',
    this.consultationDurationMinutes = 20,
    this.active = true,
    this.verificationStatus = 'pending',
    this.verified = false,
    this.isPublic = false,
  });

  final String userId;
  final String nameBn;
  final String nameEn;
  final String specialtyBn;
  final String specialtyEn;
  final String subSpecialtyBn;
  final String subSpecialtyEn;
  final String qualificationsBn;
  final String qualificationsEn;
  final String bioBn;
  final String bioEn;
  final String hospitalBn;
  final String hospitalEn;
  final int experienceYears;
  final int consultationFeeCents;
  final String currency;
  final List<String> consultationMethods;
  final List<String> languages;
  final String onlineStatus;
  final int consultationDurationMinutes;
  final bool active;
  final String verificationStatus;
  final bool verified;
  final bool isPublic;

  bool get isVerified => verificationStatus == 'verified' && verified;
  bool get isRejected => verificationStatus == 'rejected';
  bool get isPending => verificationStatus == 'pending';

  /// Consultation fee in whole taka, which is how doctors think about it.
  int get consultationFeeTaka => consultationFeeCents ~/ 100;

  static const onlineStatuses = <String>[
    'online',
    'busy',
    'unavailable',
    'offline',
  ];

  static String onlineStatusLabelBn(String status) {
    switch (status) {
      case 'online':
        return 'অনলাইন';
      case 'busy':
        return 'ব্যস্ত';
      case 'unavailable':
        return 'সাময়িক অনুপস্থিত';
      default:
        return 'অফলাইন';
    }
  }

  static String verificationLabelBn(String status) {
    switch (status) {
      case 'verified':
        return 'যাচাই সম্পন্ন';
      case 'rejected':
        return 'আবেদন গ্রহণ করা হয়নি';
      default:
        return 'যাচাই চলছে';
    }
  }

  static DoctorProfile fromMap(String userId, Map<String, dynamic> map) {
    return DoctorProfile(
      userId: userId,
      nameBn: _string(map['nameBn']),
      nameEn: _string(map['nameEn']),
      specialtyBn: _string(map['specialtyBn']),
      specialtyEn: _string(map['specialtyEn']),
      subSpecialtyBn: _string(map['subSpecialtyBn']),
      subSpecialtyEn: _string(map['subSpecialtyEn']),
      qualificationsBn: _string(map['qualificationsBn']),
      qualificationsEn: _string(map['qualificationsEn']),
      bioBn: _string(map['bioBn']),
      bioEn: _string(map['bioEn']),
      hospitalBn: _string(map['hospitalBn']),
      hospitalEn: _string(map['hospitalEn']),
      experienceYears: _int(map['experienceYears']),
      consultationFeeCents: _int(map['consultationFeeCents']),
      currency: map['currency'] is String && (map['currency'] as String).isNotEmpty
          ? map['currency'] as String
          : 'BDT',
      consultationMethods: _stringList(map['consultationMethods']),
      languages: _stringList(map['languages']),
      onlineStatus: onlineStatuses.contains(map['onlineStatus'])
          ? map['onlineStatus'] as String
          : 'offline',
      consultationDurationMinutes: _int(map['consultationDurationMinutes'], 20),
      active: map['active'] is bool ? map['active'] as bool : true,
      verificationStatus: map['verificationStatus'] is String
          ? map['verificationStatus'] as String
          : 'pending',
      verified: map['verified'] == true,
      isPublic: map['isPublic'] == true,
    );
  }

  /// Document body without server-managed fields (timestamps and audit keys
  /// are added by the repository).
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'userId': userId,
      'nameBn': nameBn,
      'nameEn': nameEn,
      'specialtyBn': specialtyBn,
      'specialtyEn': specialtyEn,
      'subSpecialtyBn': subSpecialtyBn,
      'subSpecialtyEn': subSpecialtyEn,
      'qualificationsBn': qualificationsBn,
      'qualificationsEn': qualificationsEn,
      'bioBn': bioBn,
      'bioEn': bioEn,
      'hospitalBn': hospitalBn,
      'hospitalEn': hospitalEn,
      'experienceYears': experienceYears,
      'consultationFeeCents': consultationFeeCents,
      'currency': currency,
      'consultationMethods': consultationMethods,
      'languages': languages,
      'onlineStatus': onlineStatus,
      'consultationDurationMinutes': consultationDurationMinutes,
      'active': active,
      'verificationStatus': verificationStatus,
      'verified': verified,
      'isPublic': isPublic,
    };
  }

  /// Fields a doctor may change on their own document. Verification fields are
  /// intentionally absent: only the admin panel may touch them.
  Map<String, dynamic> toEditableMap() {
    return <String, dynamic>{
      'nameBn': nameBn,
      'nameEn': nameEn,
      'specialtyBn': specialtyBn,
      'specialtyEn': specialtyEn,
      'subSpecialtyBn': subSpecialtyBn,
      'subSpecialtyEn': subSpecialtyEn,
      'qualificationsBn': qualificationsBn,
      'qualificationsEn': qualificationsEn,
      'bioBn': bioBn,
      'bioEn': bioEn,
      'hospitalBn': hospitalBn,
      'hospitalEn': hospitalEn,
      'experienceYears': experienceYears,
      'consultationFeeCents': consultationFeeCents,
      'currency': currency,
      'consultationMethods': consultationMethods,
      'languages': languages,
      'onlineStatus': onlineStatus,
      'consultationDurationMinutes': consultationDurationMinutes,
      'active': active,
    };
  }

  DoctorProfile copyWith({
    String? nameBn,
    String? nameEn,
    String? specialtyBn,
    String? specialtyEn,
    String? subSpecialtyBn,
    String? qualificationsBn,
    String? qualificationsEn,
    String? bioBn,
    String? hospitalBn,
    String? hospitalEn,
    int? experienceYears,
    int? consultationFeeCents,
    List<String>? consultationMethods,
    List<String>? languages,
    String? onlineStatus,
    int? consultationDurationMinutes,
    bool? active,
  }) {
    return DoctorProfile(
      userId: userId,
      nameBn: nameBn ?? this.nameBn,
      nameEn: nameEn ?? this.nameEn,
      specialtyBn: specialtyBn ?? this.specialtyBn,
      specialtyEn: specialtyEn ?? this.specialtyEn,
      subSpecialtyBn: subSpecialtyBn ?? this.subSpecialtyBn,
      subSpecialtyEn: subSpecialtyEn,
      qualificationsBn: qualificationsBn ?? this.qualificationsBn,
      qualificationsEn: qualificationsEn ?? this.qualificationsEn,
      bioBn: bioBn ?? this.bioBn,
      bioEn: bioEn,
      hospitalBn: hospitalBn ?? this.hospitalBn,
      hospitalEn: hospitalEn ?? this.hospitalEn,
      experienceYears: experienceYears ?? this.experienceYears,
      consultationFeeCents: consultationFeeCents ?? this.consultationFeeCents,
      currency: currency,
      consultationMethods: consultationMethods ?? this.consultationMethods,
      languages: languages ?? this.languages,
      onlineStatus: onlineStatus ?? this.onlineStatus,
      consultationDurationMinutes:
          consultationDurationMinutes ?? this.consultationDurationMinutes,
      active: active ?? this.active,
      verificationStatus: verificationStatus,
      verified: verified,
      isPublic: isPublic,
    );
  }

  static String _string(Object? value) => value is String ? value : '';

  static int _int(Object? value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.round();
    return fallback;
  }

  static List<String> _stringList(Object? value) {
    if (value is List) {
      return value.whereType<String>().where((item) => item.isNotEmpty).toList();
    }
    return const [];
  }
}
