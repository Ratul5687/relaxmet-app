import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// One appointment, professional, slot or notification document as it exists
/// in Firestore. The raw map is kept so new backend fields do not need a
/// release of this console.
@immutable
class BookingRecord {
  const BookingRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String text(String key) {
    final value = data[key];
    return value is String ? value : '';
  }

  int number(String key) {
    final value = data[key];
    if (value is int) return value;
    if (value is num) return value.round();
    return 0;
  }

  bool flag(String key, {bool fallback = false}) {
    final value = data[key];
    return value is bool ? value : fallback;
  }

  DateTime? date(String key) {
    final value = data[key];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  List<Map<String, dynamic>> maps(String key) {
    final value = data[key];
    if (value is! List) return const [];
    return value.whereType<Map>().map((item) {
      return item.map((key, value) => MapEntry(key.toString(), value));
    }).toList();
  }
}

/// Statuses in the exact case used by the Firestore rules.
abstract final class AppointmentStatus {
  static const paymentPending = 'PAYMENT_PENDING';
  static const paymentReceived = 'PAYMENT_RECEIVED';
  static const pendingAdminApproval = 'PENDING_ADMIN_APPROVAL';
  static const adminApproved = 'ADMIN_APPROVED';
  static const doctorNotified = 'DOCTOR_NOTIFIED';
  static const timePending = 'TIME_PENDING';
  static const timeConfirmed = 'TIME_CONFIRMED';
  static const completed = 'COMPLETED';
  static const cancelled = 'CANCELLED';
  static const refunded = 'REFUNDED';
  static const rejected = 'REJECTED';

  static const awaitingReview = <String>{
    paymentPending,
    paymentReceived,
    pendingAdminApproval,
  };

  static const open = <String>{
    paymentPending,
    paymentReceived,
    pendingAdminApproval,
    adminApproved,
    doctorNotified,
    timePending,
    timeConfirmed,
  };

  static const all = <String>[
    paymentPending,
    paymentReceived,
    pendingAdminApproval,
    adminApproved,
    doctorNotified,
    timePending,
    timeConfirmed,
    completed,
    cancelled,
    refunded,
    rejected,
  ];

  /// Mirrors the transition matrix enforced in firestore.rules so the console
  /// only offers transitions the backend will accept.
  static bool adminTransition(String from, String to) {
    if (from == to) return true;
    return switch (from) {
      paymentPending => const [paymentReceived, cancelled].contains(to),
      paymentReceived => const [pendingAdminApproval, adminApproved, rejected, cancelled].contains(to),
      pendingAdminApproval => const [adminApproved, rejected, cancelled].contains(to),
      adminApproved => const [doctorNotified, cancelled].contains(to),
      doctorNotified => const [timePending, timeConfirmed, cancelled].contains(to),
      timePending => const [timeConfirmed, cancelled].contains(to),
      timeConfirmed => const [completed, timePending, cancelled].contains(to),
      completed || cancelled || rejected => to == refunded,
      _ => false,
    };
  }

  static String labelBn(String status) => switch (status) {
    paymentPending => 'পেমেন্ট অপেক্ষমাণ',
    paymentReceived => 'পেমেন্ট জমা হয়েছে',
    pendingAdminApproval => 'অ্যাডমিন যাচাইয়ের অপেক্ষায়',
    adminApproved => 'অ্যাডমিন অনুমোদিত',
    doctorNotified => 'ডাক্তারকে জানানো হয়েছে',
    timePending => 'সময় নির্ধারণের অপেক্ষায়',
    timeConfirmed => 'সময় নিশ্চিত',
    completed => 'সম্পন্ন',
    cancelled => 'বাতিল',
    refunded => 'রিফান্ড হয়েছে',
    rejected => 'প্রত্যাখ্যাত',
    _ => status,
  };
}

class BookingException implements Exception {
  const BookingException(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract interface class BookingRepository {
  Stream<List<BookingRecord>> watchAppointments({String? doctorUserId});

  Stream<List<BookingRecord>> watchSlots({String? doctorId});

  Stream<List<BookingRecord>> watchNotifications(String userId);

  Stream<List<BookingRecord>> watchProfessionals();

  Stream<BookingRecord?> watchProfessional(String id);

  Stream<List<BookingRecord>> watchAppointmentNotifications(String appointmentId);

  Future<void> markNotificationRead(String id, {bool read = true});

  Future<void> adminTransition({
    required BookingRecord appointment,
    required String nextStatus,
    required String actorUid,
    DateTime? scheduledAt,
    String? adminNote,
    String? rejectionReason,
    String? meetingUrl,
    String? refundReference,
    bool releaseSlot = false,
  });

  Future<void> doctorSetTime({
    required BookingRecord appointment,
    required String actorUid,
    required DateTime scheduledAt,
    required bool confirm,
    String? doctorNote,
    String? meetingUrl,
  });

  Future<void> doctorCancel({
    required BookingRecord appointment,
    required String actorUid,
    String? reason,
  });

  Future<void> setProfessionalState({
    required BookingRecord professional,
    required String actorUid,
    required String verificationStatus,
    required bool active,
  });

  Future<void> createSlot({
    required String doctorId,
    required DateTime startAt,
    required DateTime endAt,
    String? auditActorUid,
  });

  Future<void> setSlotActive(String slotId, bool active, {String? auditActorUid});
  Future<void> deleteSlot(String slotId);
}

class FirebaseBookingRepository implements BookingRepository {
  FirebaseBookingRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _appointments =>
      _firestore.collection('appointments');

  CollectionReference<Map<String, dynamic>> get _slots =>
      _firestore.collection('availabilitySlots');

  @override
  Stream<List<BookingRecord>> watchAppointments({String? doctorUserId}) {
    Query<Map<String, dynamic>> query = _appointments;
    if (doctorUserId != null) {
      query = query.where('doctorUserId', isEqualTo: doctorUserId);
    }
    return query.limit(200).snapshots().map((snapshot) {
      final records = snapshot.docs
          .map((doc) => BookingRecord(id: doc.id, data: _convert(doc.data())))
          .toList()
        ..sort((a, b) {
          final left = a.date('scheduledAt') ?? a.date('createdAt');
          final right = b.date('scheduledAt') ?? b.date('createdAt');
          if (left == null && right == null) return 0;
          if (left == null) return 1;
          if (right == null) return -1;
          return right.compareTo(left);
        });
      return records;
    });
  }

  @override
  Stream<List<BookingRecord>> watchSlots({String? doctorId}) {
    Query<Map<String, dynamic>> query = _slots;
    if (doctorId != null) {
      query = query.where('doctorId', isEqualTo: doctorId);
    }
    return query.limit(300).snapshots().map((snapshot) {
      final records = snapshot.docs
          .map((doc) => BookingRecord(id: doc.id, data: _convert(doc.data())))
          .toList()
        ..sort((a, b) {
          final left = a.date('startAt');
          final right = b.date('startAt');
          if (left == null && right == null) return 0;
          if (left == null) return 1;
          if (right == null) return -1;
          return left.compareTo(right);
        });
      return records;
    });
  }

  @override
  Stream<List<BookingRecord>> watchNotifications(String userId) {
    return _firestore
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .limit(100)
        .snapshots()
        .map((snapshot) {
          final records = snapshot.docs
              .map((doc) => BookingRecord(id: doc.id, data: _convert(doc.data())))
              .toList()
            ..sort((a, b) {
              final left = a.date('createdAt');
              final right = b.date('createdAt');
              if (left == null && right == null) return 0;
              if (left == null) return 1;
              if (right == null) return -1;
              return right.compareTo(left);
            });
          return records;
        });
  }

  @override
  Stream<List<BookingRecord>> watchProfessionals() {
    return _firestore
        .collection('professionals')
        .limit(300)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => BookingRecord(id: doc.id, data: _convert(doc.data())))
            .toList());
  }

  @override
  Stream<BookingRecord?> watchProfessional(String id) {
    return _firestore.collection('professionals').doc(id).snapshots().map((doc) {
      if (!doc.exists) return null;
      return BookingRecord(id: doc.id, data: _convert(doc.data() ?? const {}));
    });
  }

  @override
  Stream<List<BookingRecord>> watchAppointmentNotifications(String appointmentId) {
    return _firestore
        .collection('notifications')
        .where('appointmentId', isEqualTo: appointmentId)
        .limit(50)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => BookingRecord(id: doc.id, data: _convert(doc.data())))
            .toList());
  }

  @override
  Future<void> markNotificationRead(String id, {bool read = true}) {
    return _firestore.collection('notifications').doc(id).update({
      'read': read,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> adminTransition({
    required BookingRecord appointment,
    required String nextStatus,
    required String actorUid,
    DateTime? scheduledAt,
    String? adminNote,
    String? rejectionReason,
    String? meetingUrl,
    String? refundReference,
    bool releaseSlot = false,
  }) async {
    final previous = appointment.text('status');
    if (!AppointmentStatus.adminTransition(previous, nextStatus)) {
      throw BookingException(
        'The backend rejects $previous → $nextStatus. Pick an allowed step.',
      );
    }
    final batch = _firestore.batch();
    final auditRef = _firestore.collection('auditLogs').doc();
    final historyEntry = <String, dynamic>{
      'status': nextStatus,
      'previousStatus': previous,
      'at': Timestamp.fromDate(DateTime.now().toUtc()),
      'by': actorUid,
      if (scheduledAt != null) 'scheduledAt': Timestamp.fromDate(scheduledAt),
    };
    batch.set(_appointments.doc(appointment.id), {
      'status': nextStatus,
      'scheduledAt': scheduledAt != null
          ? Timestamp.fromDate(scheduledAt)
          : appointment.data['scheduledAt'],
      if (adminNote != null) 'adminNote': adminNote,
      if (meetingUrl != null) 'meetingUrl': meetingUrl,
      if (rejectionReason != null) 'rejectionReason': rejectionReason,
      if (refundReference != null) 'refundReference': refundReference,
      if (nextStatus == AppointmentStatus.adminApproved) ...{
        'approvedBy': actorUid,
        'approvedAt': FieldValue.serverTimestamp(),
      },
      'history': FieldValue.arrayUnion([historyEntry]),
      'auditId': auditRef.id,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': actorUid,
    }, SetOptions(merge: true));
    batch.set(auditRef, {
      'actorUid': actorUid,
      'action': 'update',
      'targetType': 'appointments',
      'targetId': appointment.id,
      'details': {
        'fields': ['status', 'scheduledAt', 'history'],
        'previousStatus': previous,
        'nextStatus': nextStatus,
      },
      'createdAt': FieldValue.serverTimestamp(),
    });

    final patientId = appointment.text('userId');
    final doctorUserId = appointment.text('doctorUserId');
    if (nextStatus == AppointmentStatus.adminApproved) {
      if (doctorUserId.isNotEmpty) {
        _addNotification(batch, {
          'userId': doctorUserId,
          'appointmentId': appointment.id,
          'type': 'APPOINTMENT_APPROVED',
          'titleBn': 'নতুন অনুমোদিত অ্যাপয়েন্টমেন্ট',
          'titleEn': 'New approved appointment',
          'bodyBn': 'অ্যাডমিন একটি অ্যাপয়েন্টমেন্ট অনুমোদন করেছেন। ডাক্তার পোর্টালে সময় নিশ্চিত করুন।',
          'bodyEn': 'An admin approved an appointment. Confirm the consultation time in the doctor portal.',
        });
      }
      if (patientId.isNotEmpty) {
        _addNotification(batch, {
          'userId': patientId,
          'appointmentId': appointment.id,
          'type': 'ADMIN_APPROVED',
          'titleBn': 'আপনার অ্যাপয়েন্টমেন্ট অনুমোদিত হয়েছে',
          'titleEn': 'Your appointment was approved',
          'bodyBn': 'পেমেন্ট যাচাই হয়েছে। ডাক্তার সময় নিশ্চিত করলে আবার জানানো হবে।',
          'bodyEn': 'Your payment was verified. You will be notified again when the doctor confirms the time.',
        });
      }
    }
    if (nextStatus == AppointmentStatus.rejected && patientId.isNotEmpty) {
      _addNotification(batch, {
        'userId': patientId,
        'appointmentId': appointment.id,
        'type': 'REJECTED',
        'titleBn': 'অ্যাপয়েন্টমেন্ট অনুমোদিত হয়নি',
        'titleEn': 'Appointment not approved',
        'bodyBn': 'আপনার অনুরোধ প্রত্যাখ্যাত হয়েছে। বিস্তারিত জানতে সহায়তা কেন্দ্রে যোগাযোগ করুন।',
        'bodyEn': 'Your request was rejected. Contact support for details.',
      });
    }
    if (nextStatus == AppointmentStatus.timePending && patientId.isNotEmpty) {
      _addNotification(batch, {
        'userId': patientId,
        'appointmentId': appointment.id,
        'type': 'RESCHEDULED',
        'titleBn': 'অ্যাপয়েন্টমেন্টের সময় পরিবর্তন হয়েছে',
        'titleEn': 'Appointment time changed',
        'bodyBn': 'নতুন সময়ের জন্য আপনার নিশ্চিতকরণ প্রয়োজন।',
        'bodyEn': 'Your confirmation is required for the new time.',
      });
    }
    if (nextStatus == AppointmentStatus.cancelled && patientId.isNotEmpty) {
      _addNotification(batch, {
        'userId': patientId,
        'appointmentId': appointment.id,
        'type': 'CANCELLED',
        'titleBn': 'অ্যাপয়েন্টমেন্ট বাতিল হয়েছে',
        'titleEn': 'Appointment cancelled',
        'bodyBn': 'আপনার অ্যাপয়েন্টমেন্টটি বাতিল করা হয়েছে।',
        'bodyEn': 'Your appointment was cancelled.',
      });
      if (doctorUserId.isNotEmpty) {
        _addNotification(batch, {
          'userId': doctorUserId,
          'appointmentId': appointment.id,
          'type': 'CANCELLED',
          'titleBn': 'একটি অ্যাপয়েন্টমেন্ট বাতিল হয়েছে',
          'titleEn': 'An appointment was cancelled',
          'bodyBn': 'অ্যাডমিন একটি অ্যাপয়েন্টমেন্ট বাতিল করেছেন।',
          'bodyEn': 'An admin cancelled an appointment.',
        });
      }
    }

    if (releaseSlot) {
      _releaseSlotInBatch(batch, appointment, actorUid);
    }
    await batch.commit();
  }

  @override
  Future<void> doctorSetTime({
    required BookingRecord appointment,
    required String actorUid,
    required DateTime scheduledAt,
    required bool confirm,
    String? doctorNote,
    String? meetingUrl,
  }) async {
    final previous = appointment.text('status');
    final next = confirm ? AppointmentStatus.timeConfirmed : AppointmentStatus.timePending;
    final allowed = previous == AppointmentStatus.timeConfirmed ||
        previous == AppointmentStatus.timePending ||
        previous == AppointmentStatus.adminApproved ||
        previous == AppointmentStatus.doctorNotified;
    if (!allowed) {
      throw BookingException('The backend only lets a doctor set the time after admin approval.');
    }
    final previousAt = appointment.date('scheduledAt');
    final batch = _firestore.batch();
    batch.set(_appointments.doc(appointment.id), {
      'status': next,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      if (confirm) 'timeConfirmedAt': FieldValue.serverTimestamp(),
      if (doctorNote != null && doctorNote.trim().isNotEmpty) 'doctorNote': doctorNote.trim(),
      if (meetingUrl != null && meetingUrl.trim().isNotEmpty) 'meetingUrl': meetingUrl.trim(),
      'history': FieldValue.arrayUnion([
        {
          'status': next,
          'at': Timestamp.fromDate(DateTime.now().toUtc()),
          'by': actorUid,
          'scheduledAt': Timestamp.fromDate(scheduledAt),
          if (previousAt != null) 'previousScheduledAt': Timestamp.fromDate(previousAt),
        },
      ]),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': actorUid,
    }, SetOptions(merge: true));

    final patientId = appointment.text('userId');
    if (patientId.isNotEmpty) {
      final time = _formatTime(scheduledAt);
      final date = _formatDate(scheduledAt);
      final method = appointment.text('consultationMethod') == 'online'
          ? 'অনলাইন / Online'
          : 'সরাসরি (চেম্বারে) / In person';
      _addNotification(batch, {
        'userId': patientId,
        'appointmentId': appointment.id,
        'type': confirm ? 'TIME_CONFIRMED' : 'RESCHEDULED',
        'titleBn': confirm ? 'আপনার অ্যাপয়েন্টমেন্টের সময় নিশ্চিত হয়েছে' : 'সময় পরিবর্তনের প্রস্তাব',
        'titleEn': confirm ? 'Your appointment time is confirmed' : 'Appointment time changed',
        'bodyBn': 'তারিখ: $date\nসময়: $time\nপরামর্শের ধরন: $method\n'
            '${confirm ? 'নির্ধারিত সময়ে প্রস্তুত থাকুন।' : 'নতুন সময়টি নিশ্চিত করুন, প্রয়োজনে সহায়তা কেন্দ্রে জানান।'}',
        'bodyEn': 'Date: $date\nTime: $time\nConsultation: $method\n'
            '${confirm ? 'Please be ready at the scheduled time.' : 'Confirm the new time or contact support.'}',
      });
    }
    await batch.commit();
  }

  @override
  Future<void> doctorCancel({
    required BookingRecord appointment,
    required String actorUid,
    String? reason,
  }) async {
    final previous = appointment.text('status');
    if (previous != AppointmentStatus.timeConfirmed) {
      throw BookingException(
        'Only a confirmed appointment can be cancelled from the doctor portal.',
      );
    }
    final batch = _firestore.batch();
    batch.set(_appointments.doc(appointment.id), {
      'status': AppointmentStatus.cancelled,
      'doctorNote': (reason ?? '').trim(),
      'history': FieldValue.arrayUnion([
        {
          'status': AppointmentStatus.cancelled,
          'at': Timestamp.fromDate(DateTime.now().toUtc()),
          'by': actorUid,
        },
      ]),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': actorUid,
    }, SetOptions(merge: true));
    final patientId = appointment.text('userId');
    if (patientId.isNotEmpty) {
      _addNotification(batch, {
        'userId': patientId,
        'appointmentId': appointment.id,
        'type': 'CANCELLED',
        'titleBn': 'ডাক্তার অ্যাপয়েন্টমেন্টটি বাতিল করেছেন',
        'titleEn': 'The doctor cancelled the appointment',
        'bodyBn': 'অন্য সময় বেছে নিতে অথবা সহায়তার জন্য যোগাযোগ করুন।',
        'bodyEn': 'Please choose another time or contact support.',
      });
    }
    await batch.commit();
  }

  @override
  Future<void> setProfessionalState({
    required BookingRecord professional,
    required String actorUid,
    required String verificationStatus,
    required bool active,
  }) async {
    final verify = verificationStatus == 'verified';
    final auditRef = _firestore.collection('auditLogs').doc();
    final batch = _firestore.batch();
    batch.set(_firestore.collection('professionals').doc(professional.id), {
      'verificationStatus': verificationStatus,
      'verified': verify,
      'isPublic': verify,
      'active': active,
      if (verify) ...{
        'verifiedBy': actorUid,
        'verifiedAt': FieldValue.serverTimestamp(),
        'reviewedAt': FieldValue.serverTimestamp(),
      },
      'auditId': auditRef.id,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': actorUid,
    }, SetOptions(merge: true));
    batch.set(auditRef, {
      'actorUid': actorUid,
      'action': 'update',
      'targetType': 'professionals',
      'targetId': professional.id,
      'details': {
        'fields': ['verificationStatus', 'verified', 'isPublic', 'active'],
        'verificationStatus': verificationStatus,
        'active': active,
      },
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  @override
  Future<void> createSlot({
    required String doctorId,
    required DateTime startAt,
    required DateTime endAt,
    String? auditActorUid,
  }) async {
    if (!endAt.isAfter(startAt)) {
      throw const BookingException('The slot must end after it starts.');
    }
    final fields = <String, dynamic>{
      'doctorId': doctorId,
      'startAt': Timestamp.fromDate(startAt),
      'endAt': Timestamp.fromDate(endAt),
      'active': true,
      'bookedAppointmentId': '',
    };
    if (auditActorUid == null) {
      await _slots.add(fields);
      return;
    }
    final reference = _slots.doc();
    final auditRef = _firestore.collection('auditLogs').doc();
    final batch = _firestore.batch();
    batch.set(reference, {
      ...fields,
      'auditId': auditRef.id,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': auditActorUid,
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': auditActorUid,
    });
    batch.set(auditRef, {
      'actorUid': auditActorUid,
      'action': 'create',
      'targetType': 'availabilitySlots',
      'targetId': reference.id,
      'details': {'fields': ['doctorId', 'startAt', 'endAt', 'active']},
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  @override
  Future<void> setSlotActive(String slotId, bool active, {String? auditActorUid}) async {
    if (auditActorUid == null) {
      await _slots.doc(slotId).update({'active': active});
      return;
    }
    final auditRef = _firestore.collection('auditLogs').doc();
    final batch = _firestore.batch();
    batch.set(_slots.doc(slotId), {
      'active': active,
      'auditId': auditRef.id,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': auditActorUid,
    }, SetOptions(merge: true));
    batch.set(auditRef, {
      'actorUid': auditActorUid,
      'action': 'update',
      'targetType': 'availabilitySlots',
      'targetId': slotId,
      'details': {'fields': ['active'], 'active': active},
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  @override
  Future<void> deleteSlot(String slotId) {
    return _slots.doc(slotId).delete();
  }

  void _releaseSlotInBatch(
    WriteBatch batch,
    BookingRecord appointment,
    String actorUid,
  ) {
    final slotId = appointment.text('slotId');
    if (slotId.isEmpty) return;
    final auditRef = _firestore.collection('auditLogs').doc();
    batch.set(_slots.doc(slotId), {
      'bookedAppointmentId': '',
      'reservedUntil': null,
      'active': true,
      'auditId': auditRef.id,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': actorUid,
    }, SetOptions(merge: true));
    batch.set(auditRef, {
      'actorUid': actorUid,
      'action': 'update',
      'targetType': 'availabilitySlots',
      'targetId': slotId,
      'details': {
        'fields': ['bookedAppointmentId', 'active'],
        'releasedFrom': appointment.id,
      },
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  void _addNotification(WriteBatch batch, Map<String, dynamic> fields) {
    final reference = _firestore.collection('notifications').doc();
    batch.set(reference, {
      ...fields,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static String _formatDate(DateTime value) {
    const months = [
      'জানু', 'ফেব', 'মার্চ', 'এপ্রি', 'মে', 'জুন',
      'জুলা', 'আগ', 'সেপ্ট', 'অক্টো', 'নভে', 'ডিসে',
    ];
    return '${value.day} ${months[value.month - 1]} ${value.year}';
  }

  static String _formatTime(DateTime value) {
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    final suffix = value.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $suffix';
  }

  static Map<String, dynamic> _convert(Map<String, dynamic> source) {
    return source.map((key, value) => MapEntry(key, _convertValue(value)));
  }

  static dynamic _convertValue(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is Map<String, dynamic>) return _convert(value);
    if (value is Map) {
      return value.map((key, nested) => MapEntry(key.toString(), _convertValue(nested)));
    }
    if (value is Iterable) return value.map(_convertValue).toList();
    return value;
  }
}
