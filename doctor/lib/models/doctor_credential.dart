import 'dart:convert';
import 'dart:typed_data';

/// BMDC (Bangladesh Medical & Dental Council) registration evidence submitted
/// by a doctor.
///
/// The RelaxMet Firebase project runs on the Spark plan and has no Cloud
/// Storage bucket, so the certificate is stored inside the Firestore document
/// as base64. The hard caps below keep a submission far away from the 1 MiB
/// document limit; a dedicated private upload will replace this once one is
/// available.
class DoctorCredential {
  const DoctorCredential({
    required this.userId,
    required this.bmdcNumber,
    this.bmdcCouncil = defaultCouncil,
    this.fullNameOnCertificate = '',
    this.documentName = '',
    this.documentType = '',
    this.documentData = '',
    this.documentSizeBytes = 0,
    this.submittedAt,
  });

  static const defaultCouncil = 'Bangladesh Medical & Dental Council';
  // Must stay at or below the caps enforced by validDoctorCredential() in
  // firestore.rules, otherwise a picker-accepted file is rejected on write.
  static const maxDocumentBytes = 400000;
  static const maxDocumentDataLength = 560000;
  static const allowedDocumentTypes = <String>[
    'application/pdf',
    'image/jpeg',
    'image/png',
  ];

  final String userId;
  final String bmdcNumber;
  final String bmdcCouncil;
  final String fullNameOnCertificate;
  final String documentName;
  final String documentType;
  final String documentData;
  final int documentSizeBytes;
  final DateTime? submittedAt;

  bool get hasDocument => documentData.isNotEmpty && documentSizeBytes > 0;

  /// Builds a credential with an attached file. Returns `null` when the file
  /// type or size is not acceptable so the caller can show a precise message.
  static DoctorCredential? withDocument({
    required String userId,
    required String bmdcNumber,
    String fullNameOnCertificate = '',
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
    DateTime? submittedAt,
  }) {
    if (!allowedDocumentTypes.contains(mimeType)) return null;
    if (bytes.isEmpty || bytes.length > maxDocumentBytes) return null;
    final encoded = base64Encode(bytes);
    if (encoded.length > maxDocumentDataLength) return null;
    return DoctorCredential(
      userId: userId,
      bmdcNumber: bmdcNumber.trim(),
      fullNameOnCertificate: fullNameOnCertificate.trim(),
      documentName: fileName,
      documentType: mimeType,
      documentData: encoded,
      documentSizeBytes: bytes.length,
      submittedAt: submittedAt,
    );
  }

  static DoctorCredential? fromMap(String userId, Map<String, dynamic> map) {
    final number = map['bmdcNumber'];
    if (number is! String || number.isEmpty) return null;
    final Object? submitted = map['submittedAt'];
    DateTime? submittedAt;
    if (submitted is DateTime) {
      submittedAt = submitted;
    } else if (submitted != null) {
      // Timestamp objects expose toDate(); keeping this dynamic avoids a
      // cloud_firestore import inside the model layer.
      try {
        final Object? converted = (submitted as dynamic).toDate() as Object?;
        if (converted is DateTime) submittedAt = converted;
      } catch (_) {
        submittedAt = null;
      }
    }
    return DoctorCredential(
      userId: userId,
      bmdcNumber: number,
      bmdcCouncil: map['bmdcCouncil'] is String
          ? map['bmdcCouncil'] as String
          : defaultCouncil,
      fullNameOnCertificate: map['fullNameOnCertificate'] is String
          ? map['fullNameOnCertificate'] as String
          : '',
      documentName: map['documentName'] is String
          ? map['documentName'] as String
          : '',
      documentType: map['documentType'] is String
          ? map['documentType'] as String
          : '',
      documentData: map['documentData'] is String
          ? map['documentData'] as String
          : '',
      documentSizeBytes: map['documentSizeBytes'] is int
          ? map['documentSizeBytes'] as int
          : 0,
      submittedAt: submittedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'userId': userId,
      'bmdcNumber': bmdcNumber,
      'bmdcCouncil': bmdcCouncil,
      'fullNameOnCertificate': fullNameOnCertificate,
      'documentName': documentName,
      'documentType': documentType,
      'documentData': documentData,
      'documentSizeBytes': documentSizeBytes,
    };
  }
}
