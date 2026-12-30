import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/doctor_credential.dart';
import '../models/doctor_profile.dart';

/// Reads and writes the doctor records the RelaxMet backend already uses.
///
/// The Doctor app deliberately reuses the `professionals` collection (one
/// document per doctor uid, owned by that uid) and the admin panel's existing
/// verification workflow. Nothing here can set `verificationStatus`, `verified`
/// or `isPublic`: the security rules reject that for the owning doctor.
class DoctorRepository {
  DoctorRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _professionals =>
      _db.collection('professionals');

  CollectionReference<Map<String, dynamic>> get _credentials =>
      _db.collection('doctorCredentials');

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
}
