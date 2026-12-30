import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:relaxmet_doctor/models/doctor_credential.dart';
import 'package:relaxmet_doctor/models/doctor_profile.dart';

void main() {
  group('DoctorProfile', () {
    const profile = DoctorProfile(
      userId: 'uid-1',
      nameBn: 'ডা. রহমান',
      specialtyBn: 'কার্ডিওলজি',
      consultationFeeCents: 50000,
      experienceYears: 8,
    );

    test('converts the fee between taka and stored cents', () {
      expect(profile.consultationFeeTaka, 500);
      expect(profile.toMap()['consultationFeeCents'], 50000);
    });

    test('serialises only fields the security rules allow a doctor to write', () {
      final editable = profile.toEditableMap();
      expect(editable.containsKey('verificationStatus'), isFalse);
      expect(editable.containsKey('verified'), isFalse);
      expect(editable.containsKey('isPublic'), isFalse);
      expect(editable.containsKey('userId'), isFalse);
      expect(editable['nameBn'], 'ডা. রহমান');
    });

    test('round-trips through a Firestore-style map', () {
      final restored = DoctorProfile.fromMap('uid-1', profile.toMap());
      expect(restored.nameBn, profile.nameBn);
      expect(restored.specialtyBn, profile.specialtyBn);
      expect(restored.consultationFeeCents, profile.consultationFeeCents);
      expect(restored.consultationMethods, profile.consultationMethods);
      expect(restored.verificationStatus, 'pending');
      expect(restored.isVerified, isFalse);
    });

    test('tolerates missing or malformed fields', () {
      final restored = DoctorProfile.fromMap('uid-2', <String, dynamic>{
        'nameBn': 'ডা. করিম',
        'specialtyBn': 'মেডিসিন',
        'experienceYears': 'five',
        'languages': <Object?>['বাংলা', 7, ''],
        'onlineStatus': 'unknown',
      });
      expect(restored.experienceYears, 0);
      expect(restored.languages, ['বাংলা']);
      expect(restored.onlineStatus, 'offline');
      expect(restored.currency, 'BDT');
      expect(restored.active, isTrue);
    });

    test('labels are Bangla and never empty', () {
      for (final status in DoctorProfile.onlineStatuses) {
        expect(DoctorProfile.onlineStatusLabelBn(status), isNotEmpty);
      }
      expect(DoctorProfile.verificationLabelBn('verified'), 'যাচাই সম্পন্ন');
    });
  });

  group('DoctorCredential', () {
    test('encodes a certificate inside the security-rule limits', () {
      final bytes = Uint8List(2048);
      final credential = DoctorCredential.withDocument(
        userId: 'uid-1',
        bmdcNumber: 'A-12345',
        fileName: 'bmdc.pdf',
        mimeType: 'application/pdf',
        bytes: bytes,
      );
      expect(credential, isNotNull);
      expect(credential!.documentSizeBytes, 2048);
      expect(credential.documentData, base64Encode(bytes));
      expect(
        credential.documentData.length <= DoctorCredential.maxDocumentDataLength,
        isTrue,
      );
      expect(credential.toMap()['bmdcNumber'], 'A-12345');
      expect(credential.hasDocument, isTrue);
    });

    test('rejects unsupported file types, empty and oversized files', () {
      expect(
        DoctorCredential.withDocument(
          userId: 'uid-1',
          bmdcNumber: 'A-12345',
          fileName: 'notes.txt',
          mimeType: 'text/plain',
          bytes: Uint8List(10),
        ),
        isNull,
      );
      expect(
        DoctorCredential.withDocument(
          userId: 'uid-1',
          bmdcNumber: 'A-12345',
          fileName: 'empty.pdf',
          mimeType: 'application/pdf',
          bytes: Uint8List(0),
        ),
        isNull,
      );
      expect(
        DoctorCredential.withDocument(
          userId: 'uid-1',
          bmdcNumber: 'A-12345',
          fileName: 'big.pdf',
          mimeType: 'application/pdf',
          bytes: Uint8List(DoctorCredential.maxDocumentBytes + 1),
        ),
        isNull,
      );
    });

    test('reads back a stored credential and ignores broken records', () {
      final restored = DoctorCredential.fromMap('uid-1', <String, dynamic>{
        'bmdcNumber': 'A-12345',
        'documentName': 'bmdc.jpg',
        'documentType': 'image/jpeg',
        'documentData': 'abc',
        'documentSizeBytes': 3,
      });
      expect(restored, isNotNull);
      expect(restored!.hasDocument, isTrue);
      expect(restored.bmdcCouncil, DoctorCredential.defaultCouncil);
      expect(DoctorCredential.fromMap('uid-1', <String, dynamic>{}), isNull);
    });
  });
}
