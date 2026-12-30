import 'package:cloud_firestore/cloud_firestore.dart';

/// Doctor-side view of one appointment document.
///
/// Field names follow the existing patient booking flow; nothing is invented.
/// The doctor may only accept, reschedule or cancel through the transitions the
/// security rules allow, which [canAccept] / [canReject] mirror.
class DoctorAppointment {
  const DoctorAppointment({
    required this.id,
    required this.patientUserId,
    required this.doctorUserId,
    required this.patientName,
    required this.patientContact,
    required this.patientNote,
    required this.scheduledAt,
    required this.status,
    required this.paymentStatus,
    required this.consultationMethod,
    required this.feeCents,
    required this.currency,
    required this.meetingUrl,
    required this.doctorNote,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String patientUserId;
  final String doctorUserId;
  final String patientName;
  final String patientContact;
  final String patientNote;
  final DateTime? scheduledAt;
  final String status;
  final String paymentStatus;
  final String consultationMethod;
  final int feeCents;
  final String currency;
  final String? meetingUrl;
  final String doctorNote;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  static const awaitingDoctor = <String>{
    'ADMIN_APPROVED',
    'DOCTOR_NOTIFIED',
    'TIME_PENDING',
  };

  static const openStatuses = <String>{
    'PAYMENT_PENDING',
    'PAYMENT_RECEIVED',
    'PENDING_ADMIN_APPROVAL',
    'ADMIN_APPROVED',
    'DOCTOR_NOTIFIED',
    'TIME_PENDING',
    'TIME_CONFIRMED',
  };

  static DoctorAppointment fromDoc(String id, Map<String, dynamic> data) {
    return DoctorAppointment(
      id: id,
      patientUserId: _string(data['userId']),
      doctorUserId: _string(data['doctorUserId']),
      patientName: _string(data['patientName'], fallback: 'রোগী'),
      patientContact: _string(data['patientContact']),
      patientNote: _string(data['patientNote']),
      scheduledAt: _date(data['scheduledAt']),
      status: _string(data['status'], fallback: 'PAYMENT_PENDING'),
      paymentStatus: _string(data['paymentStatus'], fallback: 'unpaid'),
      consultationMethod: _string(
        data['consultationMethod'],
        fallback: 'online',
      ),
      feeCents: _int(data['feeCents']),
      currency: _string(data['currency'], fallback: 'BDT'),
      meetingUrl: _string(data['meetingUrl']).isEmpty
          ? null
          : _string(data['meetingUrl']),
      doctorNote: _string(data['doctorNote']),
      createdAt: _date(data['createdAt']),
      updatedAt: _date(data['updatedAt']),
    );
  }

  /// True while the booking is waiting for the doctor to confirm a time.
  bool get needsAction => awaitingDoctor.contains(status);

  bool get isConfirmed => status == 'TIME_CONFIRMED';

  bool get isCompleted => status == 'COMPLETED';

  bool get isCancelled =>
      status == 'CANCELLED' || status == 'REJECTED' || status == 'REFUNDED';

  bool get canAccept => needsAction;

  /// A doctor may decline a request or cancel a confirmed session.
  bool get canReject => needsAction || isConfirmed;

  bool get canComplete => isConfirmed;

  bool get canJoinVideo =>
      isConfirmed && (meetingUrl?.trim().isNotEmpty ?? false);

  bool get canChat => openStatuses.contains(status);

  bool get isOnline => consultationMethod == 'online';

  String get methodLabel =>
      isOnline ? 'অনলাইন ভিডিও কল' : 'চেম্বারে সরাসরি';

  String get methodShort => isOnline ? 'অনলাইন' : 'সরাসরি';

  String get statusLabel => switch (status) {
    'PAYMENT_PENDING' => 'পেমেন্ট অপেক্ষমাণ',
    'PAYMENT_RECEIVED' => 'পেমেন্ট জমা',
    'PENDING_ADMIN_APPROVAL' => 'অ্যাডমিন যাচাই',
    'ADMIN_APPROVED' => 'সময় নির্ধারণ করুন',
    'DOCTOR_NOTIFIED' => 'সময় নির্ধারণ করুন',
    'TIME_PENDING' => 'সময় নির্ধারণ বাকি',
    'TIME_CONFIRMED' => 'নিশ্চিত',
    'COMPLETED' => 'সম্পন্ন',
    'CANCELLED' => 'বাতিল',
    'REJECTED' => 'বাতিল',
    'REFUNDED' => 'রিফান্ড',
    _ => 'অজানা',
  };

  AppointmentTab get tab {
    if (isCompleted) return AppointmentTab.completed;
    if (isCancelled) return AppointmentTab.cancelled;
    return AppointmentTab.upcoming;
  }

  static String _string(Object? value, {String fallback = ''}) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return fallback;
  }

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.round();
    return 0;
  }

  static DateTime? _date(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}

enum AppointmentTab { upcoming, completed, cancelled }

/// Reads a Firestore timestamp (or ISO string) without leaking the plugin type
/// into the widget layer.
DateTime? parseFirestoreDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

/// One availability slot the doctor published.
class DoctorSlot {
  const DoctorSlot({
    required this.id,
    required this.startAt,
    required this.endAt,
    required this.active,
    required this.bookedAppointmentId,
  });

  final String id;
  final DateTime startAt;
  final DateTime endAt;
  final bool active;
  final String bookedAppointmentId;

  bool get isBooked => bookedAppointmentId.isNotEmpty;

  static DoctorSlot? fromDoc(String id, Map<String, dynamic> data) {
    final start = parseFirestoreDate(data['startAt']);
    final end = parseFirestoreDate(data['endAt']);
    if (start == null || end == null) return null;
    return DoctorSlot(
      id: id,
      startAt: start,
      endAt: end,
      active: data['active'] == true,
      bookedAppointmentId: data['bookedAppointmentId'] is String
          ? data['bookedAppointmentId'] as String
          : '',
    );
  }
}
