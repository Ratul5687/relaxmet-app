import 'package:cloud_firestore/cloud_firestore.dart';

/// A single message inside a doctor ↔ patient consultation thread.
class ConsultationMessage {
  const ConsultationMessage({
    required this.id,
    required this.senderId,
    required this.senderRole,
    required this.body,
    required this.createdAt,
    required this.attachmentName,
    required this.attachmentData,
    required this.attachmentType,
  });

  final String id;
  final String senderId;
  final String senderRole;
  final String body;
  final DateTime? createdAt;
  final String attachmentName;
  final String attachmentData;
  final String attachmentType;

  bool get isDoctor => senderRole == 'doctor';

  bool get hasAttachment =>
      attachmentData.isNotEmpty && attachmentName.isNotEmpty;

  static ConsultationMessage fromDoc(String id, Map<String, dynamic> data) {
    return ConsultationMessage(
      id: id,
      senderId: _text(data['senderId']),
      senderRole: _text(data['senderRole'], fallback: 'patient'),
      body: _text(data['body']),
      createdAt: _date(data['createdAt']),
      attachmentName: _text(data['attachmentName']),
      attachmentData: _text(data['attachmentData']),
      attachmentType: _text(data['attachmentType']),
    );
  }

  static String _text(Object? value, {String fallback = ''}) {
    if (value is String) return value;
    return fallback;
  }

  static DateTime? _date(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}

/// Header record of a thread: one per appointment so a doctor never mixes two
/// patients' conversations.
class ConsultationThread {
  const ConsultationThread({
    required this.appointmentId,
    required this.patientUserId,
    required this.patientName,
    required this.doctorUserId,
    required this.lastMessage,
    required this.lastSenderId,
    required this.updatedAt,
    required this.doctorUnread,
  });

  final String appointmentId;
  final String patientUserId;
  final String patientName;
  final String doctorUserId;
  final String lastMessage;
  final String lastSenderId;
  final DateTime? updatedAt;
  final int doctorUnread;

  static ConsultationThread? fromDoc(String id, Map<String, dynamic> data) {
    final doctorUserId = data['doctorUserId'];
    if (doctorUserId is! String || doctorUserId.isEmpty) return null;
    return ConsultationThread(
      appointmentId: data['appointmentId'] is String
          ? data['appointmentId'] as String
          : id,
      patientUserId: data['userId'] is String ? data['userId'] as String : '',
      patientName: data['patientName'] is String
          ? data['patientName'] as String
          : 'রোগী',
      doctorUserId: doctorUserId,
      lastMessage: data['lastMessage'] is String
          ? data['lastMessage'] as String
          : '',
      lastSenderId: data['lastSenderId'] is String
          ? data['lastSenderId'] as String
          : '',
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : null,
      doctorUnread: data['doctorUnread'] is int
          ? data['doctorUnread'] as int
          : 0,
    );
  }
}

/// Message in the verified-doctor community channel.
class CommunityMessage {
  const CommunityMessage({
    required this.id,
    required this.channel,
    required this.authorId,
    required this.authorName,
    required this.specialty,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String channel;
  final String authorId;
  final String authorName;
  final String specialty;
  final String body;
  final DateTime? createdAt;

  static CommunityMessage fromDoc(String id, Map<String, dynamic> data) {
    return CommunityMessage(
      id: id,
      channel: data['channel'] is String ? data['channel'] as String : 'doctors',
      authorId: data['authorId'] is String ? data['authorId'] as String : '',
      authorName: data['authorName'] is String
          ? data['authorName'] as String
          : 'ডাক্তার',
      specialty: data['specialty'] is String ? data['specialty'] as String : '',
      body: data['body'] is String ? data['body'] as String : '',
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
    );
  }
}

/// In-app inbox notification (the collection the backend already writes).
class InboxNotification {
  const InboxNotification({
    required this.id,
    required this.titleBn,
    required this.bodyBn,
    required this.type,
    required this.appointmentId,
    required this.read,
    required this.createdAt,
  });

  final String id;
  final String titleBn;
  final String bodyBn;
  final String type;
  final String appointmentId;
  final bool read;
  final DateTime? createdAt;

  static InboxNotification fromDoc(String id, Map<String, dynamic> data) {
    return InboxNotification(
      id: id,
      titleBn: data['titleBn'] is String
          ? data['titleBn'] as String
          : (data['title'] is String ? data['title'] as String : 'নোটিফিকেশন'),
      bodyBn: data['bodyBn'] is String
          ? data['bodyBn'] as String
          : (data['body'] is String ? data['body'] as String : ''),
      type: data['type'] is String ? data['type'] as String : 'general',
      appointmentId: data['appointmentId'] is String
          ? data['appointmentId'] as String
          : '',
      read: data['read'] == true,
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
    );
  }
}
