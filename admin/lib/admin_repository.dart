import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'auth.dart';
import 'content_schema.dart';

@immutable
class ContentRecord {
  const ContentRecord({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;
}

@immutable
class ContentList {
  const ContentList({required this.records, required this.isFromCache});

  final List<ContentRecord> records;
  final bool isFromCache;
}

@immutable
class ContentPatch {
  const ContentPatch({
    required this.schema,
    required this.documentId,
    required this.values,
  });

  final ContentSchema schema;
  final String documentId;
  final Map<String, dynamic> values;
}

@immutable
class ContentWrite {
  const ContentWrite({
    required this.schema,
    required this.documentId,
    required this.values,
    required this.actorUid,
    required this.roles,
    required this.isNew,
    this.original = const <String, dynamic>{},
  });

  final ContentSchema schema;
  final String documentId;
  final Map<String, dynamic> values;
  final String actorUid;
  final Set<AdminRole> roles;
  final bool isNew;
  final Map<String, dynamic> original;
}

abstract interface class AdminRepository {
  Stream<ContentList> watchCollection(ContentSchema schema);

  Future<int> count(String collection);

  String newDocumentId(String collection);

  Future<void> saveContent(ContentWrite write);

  /// Writes partial field updates (publish, feature, reorder, bulk actions) in
  /// one atomic batch, each with its own audit log.
  Future<void> patchContentBatch({
    required List<ContentPatch> patches,
    required String actorUid,
    required Set<AdminRole> roles,
  });

  Future<void> patchContent({
    required ContentSchema schema,
    required String documentId,
    required Map<String, dynamic> patch,
    required String actorUid,
    required Set<AdminRole> roles,
  });

  Future<void> deleteContent({
    required ContentSchema schema,
    required String documentId,
    required Set<AdminRole> roles,
  });
}

class FirebaseAdminRepository implements AdminRepository {
  FirebaseAdminRepository(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Stream<ContentList> watchCollection(ContentSchema schema) {
    return _firestore
        .collection(schema.collection)
        .limit(schema.listLimit)
        .snapshots()
        .map((snapshot) {
          final records = snapshot.docs.map((doc) {
            final converted = _convertTimestamps(doc.data());
            final visibleData = <String, dynamic>{
              for (final field in schema.fields)
                if (converted.containsKey(field.key))
                  field.key: converted[field.key],
              for (final key in const [
                'auditId',
                'updatedAt',
                'updatedBy',
                'createdAt',
                'createdBy',
              ])
                if (converted.containsKey(key)) key: converted[key],
            };
            return ContentRecord(id: doc.id, data: visibleData);
          }).toList()..sort(_compareRecords);
          return ContentList(
            records: records,
            isFromCache: snapshot.metadata.isFromCache,
          );
        });
  }

  @override
  Future<int> count(String collection) async {
    final snapshot = await _firestore.collection(collection).count().get();
    final count = snapshot.count;
    if (count == null) {
      throw StateError('Firestore did not return an aggregate count.');
    }
    return count;
  }

  @override
  String newDocumentId(String collection) =>
      _firestore.collection(collection).doc().id;

  @override
  Future<void> saveContent(ContentWrite write) async {
    final documentId = write.documentId.trim();
    final contentRef = _firestore
        .collection(write.schema.collection)
        .doc(documentId);
    final auditRef = _firestore.collection('auditLogs').doc();
    final contentData = prepareContentData(write, auditId: auditRef.id);
    final changedFields =
        contentData.keys
            .where((key) => write.schema.field(key) != null)
            .toList()
          ..sort();
    final auditData = <String, dynamic>{
      'actorUid': write.actorUid,
      'action': write.isNew ? 'create' : 'update',
      'targetType': write.schema.collection,
      'targetId': documentId,
      'details': <String, dynamic>{
        'fields': changedFields,
        'newDocument': write.isNew,
      },
      'createdAt': FieldValue.serverTimestamp(),
    };

    final batch = _firestore.batch();
    batch.set(contentRef, contentData, SetOptions(merge: true));
    batch.set(auditRef, auditData);
    await batch.commit();
  }

  @override
  Future<void> patchContentBatch({
    required List<ContentPatch> patches,
    required String actorUid,
    required Set<AdminRole> roles,
  }) async {
    if (patches.isEmpty) return;
    if (patches.length > 200) {
      throw ArgumentError('At most 200 records can be updated at once.');
    }
    final batch = _firestore.batch();
    var scheduled = 0;
    for (final patch in patches) {
      final schema = patch.schema;
      if (!schema.canWrite(roles)) {
        throw StateError('Your role does not permit changes to this section.');
      }
      final id = patch.documentId.trim();
      if (id.isEmpty || id.contains('/')) {
        throw ArgumentError('A valid document ID is required.');
      }
      final values = <String, dynamic>{};
      for (final entry in patch.values.entries) {
        final field = schema.field(entry.key);
        if (field == null) continue;
        if (!schema.canEditField(field, roles)) {
          throw StateError('${field.label} cannot be changed in this console.');
        }
        values[entry.key] = _toFirestoreValue(entry.value);
      }
      if (values.isEmpty) continue;
      keepContentInvariants(schema, values);

      final auditRef = _firestore.collection('auditLogs').doc();
      batch.set(
        _firestore.collection(schema.collection).doc(id),
        <String, dynamic>{
          ...values,
          'auditId': auditRef.id,
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': actorUid,
        },
        SetOptions(merge: true),
      );
      batch.set(auditRef, <String, dynamic>{
        'actorUid': actorUid,
        'action': 'update',
        'targetType': schema.collection,
        'targetId': id,
        'details': <String, dynamic>{
          'fields': values.keys.toList()..sort(),
          'partial': true,
        },
        'createdAt': FieldValue.serverTimestamp(),
      });
      scheduled++;
    }
    if (scheduled == 0) return;
    await batch.commit();
  }

  @override
  Future<void> patchContent({
    required ContentSchema schema,
    required String documentId,
    required Map<String, dynamic> patch,
    required String actorUid,
    required Set<AdminRole> roles,
  }) => patchContentBatch(
    patches: [
      ContentPatch(schema: schema, documentId: documentId, values: patch),
    ],
    actorUid: actorUid,
    roles: roles,
  );

  /// Keeps publishing rules identical in the console and in Firestore rules:
  /// archived content is never public, and playlist counts always match items.
  @visibleForTesting
  static void keepContentInvariants(
    ContentSchema schema,
    Map<String, dynamic> values,
  ) {
    if (schema.collection == 'audioPlaylists') {
      final items = values['items'];
      if (items is List) values['itemCount'] = items.length;
    }
    if (values['archived'] == true && schema.field('published') != null) {
      values['published'] = false;
    }
  }

  @override
  Future<void> deleteContent({
    required ContentSchema schema,
    required String documentId,
    required Set<AdminRole> roles,
  }) async {
    if (!schema.canDelete(roles)) {
      throw StateError('This section does not allow deletion for your role.');
    }
    if (documentId.trim().isEmpty || documentId.contains('/')) {
      throw ArgumentError('A valid document ID is required.');
    }
    await _firestore.collection(schema.collection).doc(documentId).delete();
  }

  @visibleForTesting
  static Map<String, dynamic> prepareContentData(
    ContentWrite write, {
    required String auditId,
  }) {
    final schema = write.schema;
    final documentId = write.documentId.trim();
    if (documentId.isEmpty || documentId.contains('/')) {
      throw ArgumentError('A valid document ID without slashes is required.');
    }
    if (!schema.canWrite(write.roles)) {
      throw StateError('Your role does not permit changes to this section.');
    }
    if (write.isNew && !schema.canCreate(write.roles)) {
      throw StateError('New records cannot be created in this section.');
    }

    final candidate = Map<String, dynamic>.from(write.values);
    if (schema.documentIdField != null) {
      candidate[schema.documentIdField!] = documentId;
    }
    final sanitized = <String, dynamic>{};
    for (final entry in candidate.entries) {
      if (schema.field(entry.key) != null) {
        sanitized[entry.key] = _toFirestoreValue(entry.value);
      }
    }

    _validateRequiredFields(schema, sanitized);
    _validateProtectedFields(write, sanitized);
    _validateBusinessRules(write, sanitized);
    keepContentInvariants(schema, sanitized);
    _assignProfessionalVerification(write, sanitized);

    return <String, dynamic>{
      ...sanitized,
      'auditId': auditId,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': write.actorUid,
      if (write.isNew) ...<String, dynamic>{
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': write.actorUid,
      },
    };
  }

  static int _compareRecords(ContentRecord a, ContentRecord b) {
    final aDate = _recordDate(a.data);
    final bDate = _recordDate(b.data);
    if (aDate != null && bDate != null) return bDate.compareTo(aDate);
    if (aDate != null) return -1;
    if (bDate != null) return 1;
    return a.id.compareTo(b.id);
  }

  static DateTime? _recordDate(Map<String, dynamic> data) {
    final value = data['updatedAt'] ?? data['createdAt'];
    return value is DateTime ? value : null;
  }

  static Map<String, dynamic> _convertTimestamps(Map<String, dynamic> source) {
    return source.map((key, value) => MapEntry(key, _convertValue(value)));
  }

  static dynamic _convertValue(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is Map<String, dynamic>) return _convertTimestamps(value);
    if (value is Map) {
      return value.map(
        (key, nested) => MapEntry(key.toString(), _convertValue(nested)),
      );
    }
    if (value is Iterable) return value.map(_convertValue).toList();
    return value;
  }

  static dynamic _toFirestoreValue(dynamic value) {
    if (value is DateTime) return Timestamp.fromDate(value);
    if (value is Map) {
      return value.map(
        (key, nested) => MapEntry(key.toString(), _toFirestoreValue(nested)),
      );
    }
    if (value is Iterable) return value.map(_toFirestoreValue).toList();
    return value;
  }

  static void _validateRequiredFields(
    ContentSchema schema,
    Map<String, dynamic> values,
  ) {
    for (final field in schema.fields) {
      final value = values[field.key];
      if (field.required &&
          (value == null ||
              (value is String && value.trim().isEmpty) ||
              (value is Iterable && value.isEmpty))) {
        throw ArgumentError('${field.label} is required.');
      }
      if (value == null) continue;
      if (field.kind == FieldKind.integer && value is! int) {
        throw ArgumentError('${field.label} must be an integer.');
      }
      if (field.kind == FieldKind.boolean && value is! bool) {
        throw ArgumentError('${field.label} must be a boolean.');
      }
      if (field.kind == FieldKind.timestamp && value is! Timestamp) {
        throw ArgumentError('${field.label} must be a timestamp.');
      }
      if (field.kind == FieldKind.select &&
          field.options.isNotEmpty &&
          !field.options.contains(value)) {
        throw ArgumentError('${field.label} has an invalid selection.');
      }
      if (field.jsonMustBeList && value is! List) {
        throw ArgumentError('${field.label} must be a JSON list.');
      }
      if (field.jsonMustBeObject && value is! Map) {
        throw ArgumentError('${field.label} must be a JSON object.');
      }
      if (field.kind == FieldKind.integer &&
          field.minimum != null &&
          (value as num) < field.minimum!) {
        throw ArgumentError(
          '${field.label} must be at least ${field.minimum}.',
        );
      }
      if (field.isMedia && value is String) {
        final uri = Uri.tryParse(value);
        if (uri == null || !uri.hasAuthority || uri.scheme != 'https') {
          throw ArgumentError('${field.label} must be a valid HTTPS URL.');
        }
      }
    }
  }

  static void _validateProtectedFields(
    ContentWrite write,
    Map<String, dynamic> values,
  ) {
    final schema = write.schema;
    for (final field in schema.fields) {
      if (field.key == schema.documentIdField) continue;
      if (schema.collection == 'professionals' &&
          (field.key == 'verifiedBy' || field.key == 'verifiedAt')) {
        continue;
      }
      if (field.editable && !field.verificationField) continue;
      final mayEdit = schema.canEditField(field, write.roles);
      if (mayEdit) continue;
      final value = values[field.key];
      if (write.isNew) {
        final isSafeDefault =
            value == null ||
            value == '' ||
            _sameValue(value, field.defaultValue);
        if (!isSafeDefault) {
          throw StateError('${field.label} cannot be set by your role.');
        }
      } else if (!_sameValue(value, write.original[field.key])) {
        throw StateError('${field.label} cannot be changed in this console.');
      }
    }
  }

  static void _validateBusinessRules(
    ContentWrite write,
    Map<String, dynamic> values,
  ) {
    final merged = <String, dynamic>{...write.original, ...values};
    if (write.schema.collection == 'professionals') {
      final statusVerified = merged['verificationStatus'] == 'verified';
      final flagVerified = merged['verified'] == true;
      if (statusVerified != flagVerified) {
        throw StateError(
          'verificationStatus=verified and verified=true must be set together.',
        );
      }
      if (merged['isPublic'] == true && !flagVerified) {
        throw StateError('Only a fully verified professional can be public.');
      }
      if (_isVerified(write.original) &&
          _isVerified(merged) &&
          !_hasVerificationMetadata(write.original)) {
        throw StateError(
          'The existing verified professional is missing verifiedBy or verifiedAt.',
        );
      }
    }
    if (write.schema.collection == 'adminUsers') {
      final rawRoles = values['roles'];
      final roles = parseAdminRoles(rawRoles);
      if (rawRoles is! List ||
          roles.isEmpty ||
          roles.length != rawRoles.length) {
        throw ArgumentError('Assign at least one valid admin role.');
      }
    }
    if (write.schema.collection == 'availabilitySlots') {
      final start = merged['startAt'];
      final end = merged['endAt'];
      if (start is Timestamp &&
          end is Timestamp &&
          !end.toDate().isAfter(start.toDate())) {
        throw ArgumentError('The slot end must be after its start.');
      }
    }
  }

  static void _assignProfessionalVerification(
    ContentWrite write,
    Map<String, dynamic> values,
  ) {
    if (write.schema.collection != 'professionals') return;
    final merged = <String, dynamic>{...write.original, ...values};
    final wasVerified = _isVerified(write.original);
    final isVerified = _isVerified(merged);

    if (isVerified && !wasVerified) {
      values['verifiedBy'] = write.actorUid;
      values['verifiedAt'] = FieldValue.serverTimestamp();
      return;
    }
    if (write.isNew) {
      values['verifiedBy'] = null;
      values['verifiedAt'] = null;
      return;
    }

    values['verifiedBy'] = write.original['verifiedBy'];
    values['verifiedAt'] = _toFirestoreValue(write.original['verifiedAt']);
  }

  static bool _isVerified(Map<String, dynamic> data) =>
      data['verificationStatus'] == 'verified' && data['verified'] == true;

  static bool _hasVerificationMetadata(Map<String, dynamic> data) {
    final verifiedBy = data['verifiedBy'];
    return verifiedBy is String &&
        verifiedBy.trim().isNotEmpty &&
        data['verifiedAt'] != null;
  }

  static bool _sameValue(dynamic left, dynamic right) {
    try {
      return jsonEncode(_comparable(left)) == jsonEncode(_comparable(right));
    } on Object {
      return left == right;
    }
  }

  static dynamic _comparable(dynamic value) {
    if (value is Timestamp) return value.toDate().toUtc().toIso8601String();
    if (value is DateTime) return value.toUtc().toIso8601String();
    if (value is Map) {
      return value.map(
        (key, nested) => MapEntry(key.toString(), _comparable(nested)),
      );
    }
    if (value is Iterable) return value.map(_comparable).toList();
    return value;
  }
}
