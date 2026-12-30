import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/appointment.dart';
import '../models/consultation.dart';
import '../models/doctor_credential.dart';
import '../models/doctor_profile.dart';
import '../models/prescription.dart';

/// Reads and writes every record the Doctor app needs.
///
/// The app deliberately reuses the collections the RelaxMet backend already
/// owns (`professionals`, `doctorCredentials`, `appointments`,
/// `availabilitySlots`, `notifications`) and adds only the ones a consultation
/// needs (`consultationThreads`, `doctorPrescriptions`, `communityMessages`,
/// `doctorDevices`). Nothing here can set `verificationStatus`, `verified` or
/// `isPublic`: the security rules reject that for the owning doctor.
class DoctorRepository {
  DoctorRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _professionals =>
      _db.collection('professionals');

  CollectionReference<Map<String, dynamic>> get _credentials =>
      _db.collection('doctorCredentials');

  CollectionReference<Map<String, dynamic>> get _appointments =>
      _db.collection('appointments');

  CollectionReference<Map<String, dynamic>> get _slots =>
      _db.collection('availabilitySlots');

  CollectionReference<Map<String, dynamic>> get _threads =>
      _db.collection('consultationThreads');

  CollectionReference<Map<String, dynamic>> get _prescriptions =>
      _db.collection('doctorPrescriptions');

  CollectionReference<Map<String, dynamic>> get _community =>
      _db.collection('communityMessages');

  // ------------------------------------------------------------- profile

  Stream<DoctorProfile?> watchProfile(String userId) {
    return _professionals.doc(userId).snapshots().map((snapshot) {
      final data = snapshot.data();
      return data == null ? null : DoctorProfile.fromMap(userId, data);
    });
  }

  Future<void> createProfile(DoctorProfile profile, {String email = ''}) {
    final cleanEmail = email.trim();
    return _professionals.doc(profile.userId).set(<String, dynamic>{
      ...profile.toMap(),
      // Shown to the verifier so a request can be matched to the signed-in
      // Firebase Auth account. Allowed by validProfessionalKeys().
      if (cleanEmail.isNotEmpty) 'email': cleanEmail,
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': profile.userId,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': profile.userId,
    });
  }

  /// Updates only the fields a doctor is allowed to change.
  Future<void> saveProfile(DoctorProfile profile) {
    return _professionals.doc(profile.userId).update(<String, dynamic>{
      ...profile.toEditableMap(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': profile.userId,
    });
  }

  Future<void> setOnlineStatus(String userId, String status) {
    return _professionals.doc(userId).update(<String, dynamic>{
      'onlineStatus': status,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': userId,
    });
  }

  /// BMDC evidence for the verifier. The document id is the doctor uid so a
  /// doctor can only ever hold one credential record.
  Stream<DoctorCredential?> watchCredential(String userId) {
    return _credentials.doc(userId).snapshots().map((snapshot) {
      final data = snapshot.data();
      return data == null ? null : DoctorCredential.fromMap(userId, data);
    });
  }

  Future<void> submitCredential(DoctorCredential credential) {
    return _credentials.doc(credential.userId).set(<String, dynamic>{
      ...credential.toMap(),
      'submittedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // --------------------------------------------------------- appointments

  /// Every appointment assigned to this doctor. Sorting happens on the client
  /// so the query needs no composite index on the Spark plan.
  Stream<List<DoctorAppointment>> watchAppointments(String doctorUserId) {
    return _appointments
        .where('doctorUserId', isEqualTo: doctorUserId)
        .limit(200)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map((doc) => DoctorAppointment.fromDoc(doc.id, doc.data()))
              .toList();
          items.sort((a, b) {
            final left = a.scheduledAt ?? a.createdAt;
            final right = b.scheduledAt ?? b.createdAt;
            if (left == null && right == null) return 0;
            if (left == null) return 1;
            if (right == null) return -1;
            return right.compareTo(left);
          });
          return items;
        });
  }

  Stream<DoctorAppointment?> watchAppointment(String appointmentId) {
    return _appointments.doc(appointmentId).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (data == null) return null;
      return DoctorAppointment.fromDoc(snapshot.id, data);
    });
  }

  /// Confirms the consultation time. Mirrors doctorTransition() in the rules:
  /// ADMIN_APPROVED / DOCTOR_NOTIFIED / TIME_PENDING → TIME_CONFIRMED.
  Future<void> acceptAppointment({
    required DoctorAppointment appointment,
    required String doctorUserId,
    required DateTime scheduledAt,
    String? meetingUrl,
    String? doctorNote,
  }) async {
    await _appointments.doc(appointment.id).update(<String, dynamic>{
      'status': 'TIME_CONFIRMED',
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      if (meetingUrl != null && meetingUrl.trim().isNotEmpty)
        'meetingUrl': meetingUrl.trim(),
      if (doctorNote != null && doctorNote.trim().isNotEmpty)
        'doctorNote': doctorNote.trim(),
      'timeConfirmedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': doctorUserId,
    });
  }

  /// Declines a request or cancels a confirmed session.
  Future<void> cancelAppointment({
    required DoctorAppointment appointment,
    required String doctorUserId,
    String? reason,
  }) async {
    await _appointments.doc(appointment.id).update(<String, dynamic>{
      'status': 'CANCELLED',
      if (appointment.scheduledAt != null)
        'scheduledAt': Timestamp.fromDate(appointment.scheduledAt!),
      if (reason != null && reason.trim().isNotEmpty)
        'doctorNote': reason.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': doctorUserId,
    });
  }

  /// Marks a confirmed consultation as completed so it moves into earnings.
  Future<void> completeAppointment({
    required DoctorAppointment appointment,
    required String doctorUserId,
  }) async {
    await _appointments.doc(appointment.id).update(<String, dynamic>{
      'status': 'COMPLETED',
      if (appointment.scheduledAt != null)
        'scheduledAt': Timestamp.fromDate(appointment.scheduledAt!),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': doctorUserId,
    });
  }

  // ----------------------------------------------------------- availability

  Stream<List<DoctorSlot>> watchSlots(String doctorUserId) {
    return _slots
        .where('doctorId', isEqualTo: doctorUserId)
        .limit(300)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map((doc) => DoctorSlot.fromDoc(doc.id, doc.data()))
              .whereType<DoctorSlot>()
              .toList();
          items.sort((a, b) => a.startAt.compareTo(b.startAt));
          return items;
        });
  }

  Future<void> createSlot({
    required String doctorUserId,
    required DateTime startAt,
    required DateTime endAt,
  }) {
    return _slots.add(<String, dynamic>{
      'doctorId': doctorUserId,
      'startAt': Timestamp.fromDate(startAt),
      'endAt': Timestamp.fromDate(endAt),
      'active': true,
      'bookedAppointmentId': '',
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': doctorUserId,
    });
  }

  Future<void> setSlotActive(String slotId, bool active) {
    return _slots.doc(slotId).update(<String, dynamic>{'active': active});
  }

  Future<void> deleteSlot(String slotId) => _slots.doc(slotId).delete();

  // ---------------------------------------------------------- notifications

  Stream<List<InboxNotification>> watchNotifications(String userId) {
    return _db
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .limit(100)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map((doc) => InboxNotification.fromDoc(doc.id, doc.data()))
              .toList();
          items.sort((a, b) {
            final left = a.createdAt;
            final right = b.createdAt;
            if (left == null && right == null) return 0;
            if (left == null) return 1;
            if (right == null) return -1;
            return right.compareTo(left);
          });
          return items;
        });
  }

  Future<void> markNotificationRead(String id) {
    return _db.collection('notifications').doc(id).update(<String, dynamic>{
      'read': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  // ------------------------------------------------------------------ chat

  Stream<List<ConsultationThread>> watchThreads(String doctorUserId) {
    return _threads
        .where('doctorUserId', isEqualTo: doctorUserId)
        .limit(100)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map((doc) => ConsultationThread.fromDoc(doc.id, doc.data()))
              .whereType<ConsultationThread>()
              .toList();
          items.sort((a, b) {
            final left = a.updatedAt;
            final right = b.updatedAt;
            if (left == null && right == null) return 0;
            if (left == null) return 1;
            if (right == null) return -1;
            return right.compareTo(left);
          });
          return items;
        });
  }

  Stream<List<ConsultationMessage>> watchMessages(String appointmentId) {
    return _threads
        .doc(appointmentId)
        .collection('messages')
        .limit(200)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map((doc) => ConsultationMessage.fromDoc(doc.id, doc.data()))
              .toList();
          items.sort((a, b) {
            final left = a.createdAt;
            final right = b.createdAt;
            if (left == null && right == null) return 0;
            if (left == null) return -1;
            if (right == null) return 1;
            return left.compareTo(right);
          });
          return items;
        });
  }

  /// Creates the thread header on first use, then appends the message. Both
  /// writes carry only ids the rules can verify against the appointment.
  Future<void> sendMessage({
    required DoctorAppointment appointment,
    required String doctorUserId,
    required String doctorName,
    required String body,
    String attachmentName = '',
    String attachmentData = '',
    String attachmentType = '',
  }) async {
    final thread = _threads.doc(appointment.id);
    final summary = body.isEmpty ? 'সংযুক্তি' : body;
    final existing = await thread.get();
    if (!existing.exists) {
      await thread.set(<String, dynamic>{
        'appointmentId': appointment.id,
        'userId': appointment.patientUserId,
        'patientName': appointment.patientName,
        'doctorUserId': doctorUserId,
        'doctorName': doctorName,
        'lastMessage': summary,
        'lastSenderId': doctorUserId,
        'doctorUnread': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await thread.update(<String, dynamic>{
        'lastMessage': summary,
        'lastSenderId': doctorUserId,
        'doctorUnread': 0,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await thread.collection('messages').add(<String, dynamic>{
      'senderId': doctorUserId,
      'senderRole': 'doctor',
      'senderName': doctorName,
      'body': body,
      if (attachmentName.isNotEmpty) 'attachmentName': attachmentName,
      if (attachmentData.isNotEmpty) 'attachmentData': attachmentData,
      if (attachmentType.isNotEmpty) 'attachmentType': attachmentType,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markThreadRead(String appointmentId) {
    return _threads.doc(appointmentId).update(<String, dynamic>{
      'doctorUnread': 0,
    });
  }

  // --------------------------------------------------------- prescriptions

  Stream<List<PrescriptionRecord>> watchPrescriptions({
    required String doctorUserId,
    String? patientUserId,
  }) {
    Query<Map<String, dynamic>> query = _prescriptions.where(
      'doctorUserId',
      isEqualTo: doctorUserId,
    );
    if (patientUserId != null) {
      query = query.where('userId', isEqualTo: patientUserId);
    }
    return query.limit(100).snapshots().map((snapshot) {
      final items = snapshot.docs
          .map((doc) => PrescriptionRecord.fromDoc(doc.id, doc.data()))
          .toList();
      items.sort((a, b) {
        final left = a.createdAt;
        final right = b.createdAt;
        if (left == null && right == null) return 0;
        if (left == null) return 1;
        if (right == null) return -1;
        return right.compareTo(left);
      });
      return items;
    });
  }

  Future<String> savePrescription(PrescriptionRecord record) async {
    final doc = await _prescriptions.add(record.toMap());
    return doc.id;
  }

  // ----------------------------------------------------------- community

  Stream<List<CommunityMessage>> watchCommunity(String channel) {
    return _community
        .where('channel', isEqualTo: channel)
        .limit(100)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs
              .map((doc) => CommunityMessage.fromDoc(doc.id, doc.data()))
              .toList();
          items.sort((a, b) {
            final left = a.createdAt;
            final right = b.createdAt;
            if (left == null && right == null) return 0;
            if (left == null) return 1;
            if (right == null) return -1;
            return right.compareTo(left);
          });
          return items;
        });
  }

  Future<void> postCommunityMessage({
    required String channel,
    required String authorId,
    required String authorName,
    required String specialty,
    required String body,
  }) {
    return _community.add(<String, dynamic>{
      'channel': channel,
      'authorId': authorId,
      'authorName': authorName,
      'specialty': specialty,
      'body': body,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ------------------------------------------------------------- devices

  /// Stores the FCM registration token so the Cloudflare Worker can push a real
  /// Android notification for new appointments.
  Future<void> registerDeviceToken({
    required String userId,
    required String token,
    required String platform,
  }) {
    return _db.collection('doctorDevices').doc(userId).set(<String, dynamic>{
      'userId': userId,
      'tokens': FieldValue.arrayUnion(<String>[token]),
      'lastToken': token,
      'platform': platform,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> unregisterDeviceToken({
    required String userId,
    required String token,
  }) {
    return _db.collection('doctorDevices').doc(userId).set(<String, dynamic>{
      'tokens': FieldValue.arrayRemove(<String>[token]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
