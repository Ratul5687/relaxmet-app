import 'package:flutter_test/flutter_test.dart';
import 'package:relaxmet_doctor/models/appointment.dart';
import 'package:relaxmet_doctor/models/prescription.dart';

void main() {
  Map<String, dynamic> baseFields() => <String, dynamic>{
    'userId': 'patient-1',
    'doctorUserId': 'doctor-1',
    'patientName': 'করিম আহমেদ',
    'patientContact': '01700000000',
    'patientNote': 'দুই দিন ধরে জ্বর',
    'scheduledAt': DateTime(2026, 1, 20, 11, 30),
    'status': 'ADMIN_APPROVED',
    'paymentStatus': 'paid',
    'consultationMethod': 'online',
    'feeCents': 80000,
    'currency': 'BDT',
    'meetingUrl': 'https://meet.google.com/abc-defg-hij',
    'doctorNote': '',
    'createdAt': DateTime(2026, 1, 18, 9),
  };

  group('DoctorAppointment', () {
    test('reads every field the doctor screens use', () {
      final appointment = DoctorAppointment.fromDoc('appt-1', baseFields());
      expect(appointment.id, 'appt-1');
      expect(appointment.patientUserId, 'patient-1');
      expect(appointment.doctorUserId, 'doctor-1');
      expect(appointment.patientName, 'করিম আহমেদ');
      expect(appointment.feeCents, 80000);
      expect(appointment.isOnline, isTrue);
      expect(appointment.methodLabel, 'অনলাইন ভিডিও কল');
    });

    test('marks an admin approved booking as waiting for the doctor', () {
      final appointment = DoctorAppointment.fromDoc('appt-1', baseFields());
      expect(appointment.needsAction, isTrue);
      expect(appointment.canAccept, isTrue);
      expect(appointment.canChat, isTrue);
      expect(appointment.tab, AppointmentTab.upcoming);
      expect(appointment.statusLabel, 'সময় নির্ধারণ করুন');
    });

    test('only opens the consultation room for a confirmed link', () {
      final confirmed = DoctorAppointment.fromDoc(
        'appt-1',
        baseFields()..['status'] = 'TIME_CONFIRMED',
      );
      expect(confirmed.canJoinVideo, isTrue);
      expect(confirmed.isConfirmed, isTrue);
      expect(confirmed.canComplete, isTrue);

      final withoutLink = DoctorAppointment.fromDoc(
        'appt-2',
        baseFields()
          ..['status'] = 'TIME_CONFIRMED'
          ..['meetingUrl'] = '',
      );
      expect(withoutLink.canJoinVideo, isFalse);
    });

    test('groups completed and cancelled bookings into their tabs', () {
      expect(
        DoctorAppointment.fromDoc(
          'a',
          baseFields()..['status'] = 'COMPLETED',
        ).tab,
        AppointmentTab.completed,
      );
      expect(
        DoctorAppointment.fromDoc(
          'b',
          baseFields()..['status'] = 'CANCELLED',
        ).tab,
        AppointmentTab.cancelled,
      );
      expect(
        DoctorAppointment.fromDoc(
          'c',
          baseFields()..['status'] = 'REFUNDED',
        ).tab,
        AppointmentTab.cancelled,
      );
    });

    test('survives missing or malformed fields', () {
      final appointment = DoctorAppointment.fromDoc('x', const {});
      expect(appointment.patientName, 'রোগী');
      expect(appointment.status, 'PAYMENT_PENDING');
      expect(appointment.feeCents, 0);
      expect(appointment.scheduledAt, isNull);
      expect(appointment.tab, AppointmentTab.upcoming);
    });
  });

  group('DoctorSlot', () {
    test('parses a published slot', () {
      final slot = DoctorSlot.fromDoc('slot-1', <String, dynamic>{
        'startAt': DateTime(2026, 1, 20, 10),
        'endAt': DateTime(2026, 1, 20, 10, 30),
        'active': true,
        'bookedAppointmentId': '',
      });
      expect(slot, isNotNull);
      expect(slot!.isBooked, isFalse);
      expect(slot.active, isTrue);
    });

    test('is dropped when the timestamps are missing', () {
      expect(DoctorSlot.fromDoc('slot-2', const {}), isNull);
    });
  });

  group('PrescriptionRecord', () {
    test('writes medicines without empty lines', () {
      final record = PrescriptionRecord(
        appointmentId: 'appt-1',
        userId: 'patient-1',
        patientName: 'করিম',
        doctorUserId: 'doctor-1',
        doctorName: 'ডা. রফিক',
        diagnosis: 'টনসিলাইটিস',
        advice: 'বিশ্রাম',
        medicines: const [
          MedicineLine(
            name: 'প্যারাসিটামল ৫০০',
            dosage: '১+১+১',
            duration: '৫ দিন',
            instruction: 'খাবারের পর',
          ),
          MedicineLine(
            name: '',
            dosage: '',
            duration: '',
            instruction: '',
          ),
        ],
      );
      final map = record.toMap();
      expect((map['medicines'] as List).length, 1);
      expect(map['status'], 'active');
      expect(map['diagnosis'], 'টনসিলাইটিস');
    });
  });
}
