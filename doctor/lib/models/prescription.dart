import 'package:cloud_firestore/cloud_firestore.dart';

/// One prescribed medicine line.
class MedicineLine {
  const MedicineLine({
    required this.name,
    required this.dosage,
    required this.duration,
    required this.instruction,
  });

  final String name;
  final String dosage;
  final String duration;
  final String instruction;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'name': name,
    'dosage': dosage,
    'duration': duration,
    'instruction': instruction,
  };

  static MedicineLine fromMap(Map<String, dynamic> map) => MedicineLine(
    name: map['name'] is String ? map['name'] as String : '',
    dosage: map['dosage'] is String ? map['dosage'] as String : '',
    duration: map['duration'] is String ? map['duration'] as String : '',
    instruction: map['instruction'] is String
        ? map['instruction'] as String
        : '',
  );

  bool get isEmpty =>
      name.trim().isEmpty &&
      dosage.trim().isEmpty &&
      duration.trim().isEmpty &&
      instruction.trim().isEmpty;
}

/// A prescription written during a consultation. It is stored under
/// `doctorPrescriptions` (the pharmacy module keeps its own collection) and is
/// readable by the patient it belongs to and by the prescribing doctor.
class PrescriptionRecord {
  const PrescriptionRecord({
    this.id = '',
    required this.appointmentId,
    required this.userId,
    required this.patientName,
    required this.doctorUserId,
    required this.doctorName,
    required this.diagnosis,
    required this.advice,
    required this.medicines,
    this.followUpDate,
    this.createdAt,
  });

  final String id;
  final String appointmentId;
  final String userId;
  final String patientName;
  final String doctorUserId;
  final String doctorName;
  final String diagnosis;
  final String advice;
  final List<MedicineLine> medicines;
  final DateTime? followUpDate;
  final DateTime? createdAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'appointmentId': appointmentId,
    'userId': userId,
    'patientName': patientName,
    'doctorUserId': doctorUserId,
    'doctorName': doctorName,
    'diagnosis': diagnosis.trim(),
    'advice': advice.trim(),
    'medicines': medicines
        .where((line) => !line.isEmpty)
        .map((line) => line.toMap())
        .toList(),
    if (followUpDate != null)
      'followUpDate': Timestamp.fromDate(followUpDate!),
    'status': 'active',
    'createdAt': FieldValue.serverTimestamp(),
  };

  static PrescriptionRecord fromDoc(String id, Map<String, dynamic> data) {
    final raw = data['medicines'];
    final medicines = raw is List
        ? raw
              .whereType<Map>()
              .map(
                (item) => MedicineLine.fromMap(
                  item.map((key, value) => MapEntry(key.toString(), value)),
                ),
              )
              .toList()
        : <MedicineLine>[];
    return PrescriptionRecord(
      id: id,
      appointmentId: data['appointmentId'] is String
          ? data['appointmentId'] as String
          : '',
      userId: data['userId'] is String ? data['userId'] as String : '',
      patientName: data['patientName'] is String
          ? data['patientName'] as String
          : 'রোগী',
      doctorUserId: data['doctorUserId'] is String
          ? data['doctorUserId'] as String
          : '',
      doctorName: data['doctorName'] is String
          ? data['doctorName'] as String
          : 'ডাক্তার',
      diagnosis: data['diagnosis'] is String ? data['diagnosis'] as String : '',
      advice: data['advice'] is String ? data['advice'] as String : '',
      medicines: medicines,
      followUpDate: data['followUpDate'] is Timestamp
          ? (data['followUpDate'] as Timestamp).toDate()
          : null,
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
    );
  }
}
