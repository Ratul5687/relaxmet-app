import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_config.dart';
import 'remote_content.dart';

class FirebaseContentRepository implements RemoteContentRepository {
  FirebaseContentRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
  }) : _firestore = firestore,
       _auth = auth;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static Future<FirebaseContentRepository> initialize() async {
    final options = FirebaseConfig.options;
    if (options == null) throw StateError('Firebase is not configured');
    final hasDefaultApp = Firebase.apps.any(
      (app) => app.name == defaultFirebaseAppName,
    );
    final app = hasDefaultApp
        ? Firebase.app()
        : await Firebase.initializeApp(options: options);
    final firestore = FirebaseFirestore.instanceFor(app: app);
    if (!kIsWeb) {
      try {
        firestore.settings = const Settings(persistenceEnabled: true);
      } catch (_) {
        // Firestore can reject settings changes after startup; listeners work.
      }
    }
    return FirebaseContentRepository(
      firestore: firestore,
      auth: FirebaseAuth.instanceFor(app: app),
    );
  }

  @override
  bool get hasAuthenticatedUser => _auth.currentUser != null;

  @override
  Stream<RemoteSnapshot> watch(String collection) {
    return _publicQuery(collection).snapshots().map((snapshot) {
      return RemoteSnapshot(
        collection: collection,
        documents: [
          for (final document in snapshot.docs)
            RemoteDocument(document.id, _normalizeMap(document.data())),
        ],
        receivedAt: DateTime.now(),
        fromCache: snapshot.metadata.isFromCache,
      );
    });
  }

  @override
  Future<String> requestAppointment(RemoteAppointmentRequest request) async {
    final user = await _ensureUser();
    final uid = user.uid;
    final fields = request.appointmentFields();
    fields['scheduledAt'] = Timestamp.fromDate(request.scheduledAt);
    final appointmentRef = _firestore.collection('appointments').doc();
    final slotRef = _firestore
        .collection('availabilitySlots')
        .doc(request.slotId);
    // The appointment and the slot reservation are written in one transaction,
    // which is what prevents two patients from taking the same slot.
    await _firestore.runTransaction((transaction) async {
      final slotSnapshot = await transaction.get(slotRef);
      if (!slotSnapshot.exists) {
        throw StateError('slot-missing');
      }
      final slot = slotSnapshot.data() ?? const <String, dynamic>{};
      if (slot['active'] != true) {
        throw StateError('slot-inactive');
      }
      final booked = slot['bookedAppointmentId'];
      if (booked is String && booked.isNotEmpty) {
        throw StateError('slot-taken');
      }
      transaction.set(appointmentRef, {
        'userId': uid,
        'createdBy': uid,
        ...fields,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.update(slotRef, {
        'bookedAppointmentId': appointmentRef.id,
        'reservedUntil': Timestamp.fromDate(
          DateTime.now().add(const Duration(minutes: 15)),
        ),
      });
    });
    return appointmentRef.id;
  }

  @override
  Stream<List<RemoteAppointment>> watchMyAppointments() async* {
    final user = await _ensureUser();
    yield* _firestore
        .collection('appointments')
        .where('userId', isEqualTo: user.uid)
        .snapshots()
        .map((snapshot) {
          final items = [
            for (final document in snapshot.docs)
              _appointment(document.id, document.data()),
          ];
          items.sort((a, b) {
            final left =
                a.scheduledAt ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final right =
                b.scheduledAt ?? b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return right.compareTo(left);
          });
          return List<RemoteAppointment>.unmodifiable(items);
        });
  }

  @override
  Future<void> submitPaymentReference(
    String appointmentId,
    String reference,
  ) async {
    final trimmed = reference.trim();
    if (trimmed.isEmpty) throw StateError('reference-required');
    // Only the exact transition the security rules allow: the money is still
    // unverified until an admin checks the reference.
    await _firestore.collection('appointments').doc(appointmentId).update({
      'status': 'PAYMENT_RECEIVED',
      'paymentStatus': 'submitted',
      'paymentReference': trimmed,
      'paymentSubmittedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> cancelAppointment(String appointmentId) async {
    await _firestore
        .collection('appointments')
        .doc(appointmentId)
        .update({'status': 'CANCELLED'});
  }

  Future<User> _ensureUser() async {
    var user = _auth.currentUser;
    if (user == null) {
      try {
        user = (await _auth.signInAnonymously()).user;
      } on FirebaseAuthException catch (error) {
        if (error.code == 'operation-not-allowed' ||
            error.code == 'admin-restricted-operation') {
          throw const AnonymousAuthDisabledException();
        }
        rethrow;
      }
    }
    if (user == null) {
      throw StateError('Firebase sign-in did not return a user');
    }
    return user;
  }

  static RemoteAppointment _appointment(
    String id,
    Map<String, dynamic> data,
  ) {
    return RemoteAppointment(
      id: id,
      doctorId: data['doctorId'] is String ? data['doctorId'] as String : '',
      scheduledAt: _dateTime(data['scheduledAt']),
      status: data['status'] is String ? data['status'] as String : '',
      paymentStatus: data['paymentStatus'] is String
          ? data['paymentStatus'] as String
          : '',
      feeCents: data['feeCents'] is int ? data['feeCents'] as int : 0,
      currency: data['currency'] is String ? data['currency'] as String : 'BDT',
      consultationMethod: data['consultationMethod'] is String
          ? data['consultationMethod'] as String
          : '',
      patientName: data['patientName'] is String
          ? data['patientName'] as String
          : '',
      patientContact: data['patientContact'] is String
          ? data['patientContact'] as String
          : '',
      patientNote: data['patientNote'] is String
          ? data['patientNote'] as String
          : '',
      meetingUrl: data['meetingUrl'] is String
          ? data['meetingUrl'] as String
          : null,
      createdAt: _dateTime(data['createdAt']),
    );
  }

  static DateTime? _dateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Query<Map<String, dynamic>> _publicQuery(String collection) {
    final reference = _firestore.collection(collection);
    return switch (collection) {
      RemoteCollections.professionals =>
        reference
            .where('verificationStatus', isEqualTo: 'verified')
            .where('verified', isEqualTo: true)
            .where('isPublic', isEqualTo: true),
      RemoteCollections.availabilitySlots => reference.where(
        'active',
        isEqualTo: true,
      ),
      RemoteCollections.audioContent =>
        reference
            .where('published', isEqualTo: true)
            .where('premium', isEqualTo: false),
      RemoteCollections.wellnessActivities ||
      RemoteCollections.banners ||
      RemoteCollections.faqs ||
      RemoteCollections.audioSeries ||
      RemoteCollections.audioEpisodes ||
      RemoteCollections.audioPlaylists ||
      RemoteCollections.categories => reference.where(
        'published',
        isEqualTo: true,
      ),
      RemoteCollections.premiumPlans => reference.where(
        'active',
        isEqualTo: true,
      ),
      RemoteCollections.appSettings => reference.where(
        'isPublic',
        isEqualTo: true,
      ),
      // The two filters match the security rule, so Firestore can prove the
      // query only returns medicines the app is allowed to read.
      RemoteCollections.medicines => reference
          .where('active', isEqualTo: true)
          .where('published', isEqualTo: true),
      _ => throw ArgumentError.value(collection, 'collection', 'Not public'),
    };
  }

  static Map<String, dynamic> _normalizeMap(Map<String, dynamic> data) {
    return <String, dynamic>{
      for (final entry in data.entries) entry.key: _normalize(entry.value),
    };
  }

  static Object? _normalize(Object? value) {
    if (value == null || value is String || value is bool || value is int) {
      return value;
    }
    if (value is double) return value.isFinite ? value : null;
    if (value is Timestamp) return value.toDate().toUtc().toIso8601String();
    if (value is DateTime) return value.toUtc().toIso8601String();
    if (value is List) return value.map(_normalize).toList();
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries)
          if (entry.key is String) entry.key as String: _normalize(entry.value),
      };
    }
    return null;
  }
}
