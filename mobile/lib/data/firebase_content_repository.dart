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
  Future<void> requestAppointment(RemoteAppointmentRequest request) async {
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
    final fields = request.appointmentFields();
    fields['scheduledAt'] = Timestamp.fromDate(request.scheduledAt);
    await _firestore.collection('appointments').add({
      'userId': user.uid,
      ...fields,
      'createdAt': FieldValue.serverTimestamp(),
    });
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
      RemoteCollections.faqs => reference.where('published', isEqualTo: true),
      RemoteCollections.premiumPlans => reference.where(
        'active',
        isEqualTo: true,
      ),
      RemoteCollections.appSettings => reference.where(
        'isPublic',
        isEqualTo: true,
      ),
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
