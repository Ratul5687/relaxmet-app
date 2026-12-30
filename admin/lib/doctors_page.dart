// Doctor management for authorised admin roles: verification, activation and
// availability. Full profile copy and photo upload stay in the Professionals
// section; this page owns the operational switches.
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'admin_repository.dart';
import 'app_theme.dart';
import 'appointments_page.dart' show formatAdminDateTime, formatMoney;
import 'auth.dart';
import 'booking_repository.dart';
import 'content_schema.dart';
import 'evidence_open.dart';

class DoctorsPage extends StatefulWidget {
  const DoctorsPage({super.key});

  @override
  State<DoctorsPage> createState() => _DoctorsPageState();
}

class _DoctorsPageState extends State<DoctorsPage> {
  String _term = '';

  @override
  Widget build(BuildContext context) {
    final booking = context.read<BookingRepository>();
    final session = context.watch<AdminSession>();
    final canVerify = session.roles.contains(AdminRole.superAdmin) ||
        session.roles.contains(AdminRole.professionalVerifier);
    return StreamBuilder<List<BookingRecord>>(
      stream: booking.watchProfessionals(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Doctors could not be loaded: ${snapshot.error}'),
            ),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final doctors = snapshot.data!.where((doctor) {
          final needle = _term.trim().toLowerCase();
          if (needle.isEmpty) return true;
          return [
            doctor.text('nameBn'),
            doctor.text('nameEn'),
            doctor.text('specialtyBn'),
          ].join(' ').toLowerCase().contains(needle);
        }).toList();
        final pending = snapshot.data!
            .where((doctor) => doctor.text('verificationStatus') == 'pending')
            .length;
        return ListView(
          key: const Key('doctors-page'),
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Doctor management',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Only a verified, active and public doctor with a linked account UID can be booked. Verification writes an audit entry and is limited to the super admin and professional verifier roles.',
              style: TextStyle(color: AdminColors.muted, height: 1.4),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('doctor-search'),
                    decoration: const InputDecoration(hintText: 'Search doctors'),
                    onChanged: (value) => setState(() => _term = value),
                  ),
                ),
                const SizedBox(width: 10),
                Chip(
                  backgroundColor: AdminColors.amber.withValues(alpha: 0.15),
                  label: Text(
                    '$pending pending',
                    style: const TextStyle(color: AdminColors.amber, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (doctors.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(28),
                  child: Text(
                    'No doctor profiles yet. A doctor can register from the public website account page, or a super admin can create the profile here.',
                  ),
                ),
              ),
            ...doctors.map(
              (doctor) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DoctorCard(
                  doctor: doctor,
                  canVerify: canVerify,
                  roles: session.roles,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DoctorCard extends StatelessWidget {
  const _DoctorCard({
    required this.doctor,
    required this.canVerify,
    required this.roles,
  });

  final BookingRecord doctor;
  final bool canVerify;
  final Set<AdminRole> roles;

  String get status => doctor.text('verificationStatus');

  @override
  Widget build(BuildContext context) {
    final verified = status == 'verified' && doctor.flag('verified');
    final active = doctor.flag('active', fallback: true);
    final linked = doctor.text('userId').isNotEmpty;
    final color = verified ? AdminColors.green : (status == 'rejected' ? AdminColors.coral : AdminColors.amber);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    doctor.text('nameBn').isEmpty ? doctor.id : doctor.text('nameBn'),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: color.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    '$status${active ? '' : ' · inactive'}',
                    style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(doctor.text('specialtyBn'), style: const TextStyle(color: AdminColors.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text('Fee: ${formatMoney(doctor.number('consultationFeeCents'), doctor.text('currency'))}'),
                Text('Experience: ${doctor.number('experienceYears')} yrs'),
                Text('Methods: ${(doctor.data['consultationMethods'] is List) ? (doctor.data['consultationMethods'] as List).join(', ') : '—'}'),
                Text(
                  linked ? 'Account: ${doctor.text('userId')}' : 'Account: not linked',
                  style: TextStyle(color: linked ? AdminColors.ink : AdminColors.coral),
                ),
                Text(
                  'Email: ${doctor.text('email').isEmpty ? '—' : doctor.text('email')}',
                ),
              ],
            ),
            if (verified && doctor.flag('isPublic')) ...[
              const SizedBox(height: 6),
              const Text(
                'Public on the website and bookable while active.',
                style: TextStyle(color: AdminColors.green, fontSize: 12),
              ),
            ],
            if (verified && !linked) ...[
              const SizedBox(height: 6),
              const Text(
                'Bookings will be rejected by the rules until a doctor account UID is linked.',
                style: TextStyle(color: AdminColors.coral, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canVerify && !verified)
                  FilledButton(
                    key: Key('doctor-verify-${doctor.id}'),
                    onPressed: () => _setState(context, 'verified', active),
                    child: const Text('Verify & publish'),
                  ),
                if (canVerify && status != 'rejected')
                  OutlinedButton(
                    key: Key('doctor-reject-${doctor.id}'),
                    onPressed: () => _setState(context, 'rejected', false),
                    child: const Text('Reject'),
                  ),
                if (canVerify)
                  OutlinedButton(
                    key: Key('doctor-toggle-${doctor.id}'),
                    onPressed: () => _setState(
                      context,
                      verified ? 'verified' : status,
                      !active,
                    ),
                    child: Text(active ? 'Deactivate' : 'Activate'),
                  ),
                OutlinedButton(
                  key: Key('doctor-edit-${doctor.id}'),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => _DoctorEditDialog(doctor: doctor, roles: roles),
                  ),
                  child: const Text('Edit fee & account'),
                ),
                OutlinedButton.icon(
                  key: Key('doctor-bmdc-${doctor.id}'),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => _CredentialReviewDialog(
                      doctor: doctor,
                      canVerify: canVerify,
                      active: active,
                    ),
                  ),
                  icon: const Icon(Icons.badge_outlined, size: 18),
                  label: const Text('BMDC evidence'),
                ),
                OutlinedButton(
                  key: Key('doctor-slots-${doctor.id}'),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => _SlotDialog(doctor: doctor, roles: roles),
                  ),
                  child: const Text('Availability'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setState(BuildContext context, String verificationStatus, bool active) async {
    final actorUid = context.read<AdminSession>().account?.uid;
    if (actorUid == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<BookingRepository>().setProfessionalState(
            professional: doctor,
            actorUid: actorUid,
            verificationStatus: verificationStatus,
            active: active,
          );
      messenger.showSnackBar(const SnackBar(content: Text('Doctor state updated.')));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Update failed: $error')));
    }
  }
}

class _DoctorEditDialog extends StatefulWidget {
  const _DoctorEditDialog({required this.doctor, required this.roles});

  final BookingRecord doctor;
  final Set<AdminRole> roles;

  @override
  State<_DoctorEditDialog> createState() => _DoctorEditDialogState();
}

class _DoctorEditDialogState extends State<_DoctorEditDialog> {
  late final TextEditingController _fee = TextEditingController(
    text: (widget.doctor.number('consultationFeeCents') / 100).toStringAsFixed(0),
  );
  late final TextEditingController _experience = TextEditingController(
    text: '${widget.doctor.number('experienceYears')}',
  );
  late final TextEditingController _userId = TextEditingController(
    text: widget.doctor.text('userId'),
  );
  late final Set<String> _methods = {
    for (final method in (widget.doctor.data['consultationMethods'] is List
            ? widget.doctor.data['consultationMethods'] as List
            : const []))
      if (method is String) method,
  };
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _fee.dispose();
    _experience.dispose();
    _userId.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final actorUid = context.read<AdminSession>().account?.uid;
    if (actorUid == null) return;
    final schema = adminContentSchemas.firstWhere((item) => item.id == 'professionals');
    final feeTaka = num.tryParse(_fee.text.trim()) ?? 0;
    final experience = int.tryParse(_experience.text.trim()) ?? 0;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await context.read<AdminRepository>().saveContent(
            ContentWrite(
              schema: schema,
              documentId: widget.doctor.id,
              values: {
                ...widget.doctor.data,
                'consultationFeeCents': (feeTaka * 100).round(),
                'experienceYears': experience.clamp(0, 80),
                'consultationMethods': _methods.toList(),
                'userId': _userId.text.trim(),
              },
              actorUid: actorUid,
              roles: widget.roles,
              isNew: false,
              original: widget.doctor.data,
            ),
          );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Saved.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Save failed: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.doctor.text('nameBn').isEmpty ? 'Edit doctor' : widget.doctor.text('nameBn')),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _fee,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Consultation fee (BDT)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _experience,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Years of experience'),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                value: _methods.contains('online'),
                onChanged: (value) => setState(() {
                  if (value == true) {
                    _methods.add('online');
                  } else {
                    _methods.remove('online');
                  }
                }),
                title: const Text('Online consultation'),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              CheckboxListTile(
                value: _methods.contains('inPerson'),
                onChanged: (value) => setState(() {
                  if (value == true) {
                    _methods.add('inPerson');
                  } else {
                    _methods.remove('inPerson');
                  }
                }),
                title: const Text('In-person consultation'),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _userId,
                decoration: const InputDecoration(
                  labelText: 'Linked doctor account UID',
                  helperText: 'The Firebase Authentication UID the doctor signs in with.',
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Name, biography, qualifications and the professional photo are edited in the Professionals section.',
                style: TextStyle(color: AdminColors.muted, fontSize: 12, height: 1.4),
              ),
              if (_message != null) ...[
                const SizedBox(height: 10),
                Text(_message!, style: const TextStyle(color: AdminColors.cyan)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton(
          key: const Key('doctor-edit-save'),
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}

class _SlotDialog extends StatelessWidget {
  const _SlotDialog({required this.doctor, required this.roles});

  final BookingRecord doctor;
  final Set<AdminRole> roles;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<BookingRepository>();
    final actorUid = context.read<AdminSession>().account?.uid;
    return AlertDialog(
      title: Text('Availability · ${doctor.text('nameBn')}'),
      content: SizedBox(
        width: 560,
        height: 460,
        child: StreamBuilder<List<BookingRecord>>(
          stream: repository.watchSlots(doctorId: doctor.id),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final slots = snapshot.data!;
            if (slots.isEmpty) {
              return const Center(
                child: Text('No availability slot yet. Add the first consultation time.'),
              );
            }
            return ListView.separated(
              itemCount: slots.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final slot = slots[index];
                final booked = slot.text('bookedAppointmentId').isNotEmpty;
                return ListTile(
                  dense: true,
                  title: Text(formatAdminDateTime(slot.date('startAt'))),
                  subtitle: Text(
                    booked
                        ? 'Reserved for appointment ${slot.text('bookedAppointmentId')}'
                        : (slot.flag('active') ? 'Open for booking' : 'Hidden from booking'),
                    style: TextStyle(
                      color: booked ? AdminColors.amber : AdminColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: slot.flag('active'),
                        onChanged: booked
                            ? null
                            : (value) => repository
                                .setSlotActive(slot.id, value, auditActorUid: actorUid)
                                .catchError((Object error) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Slot update failed: $error')),
                                );
                              }
                            }),
                      ),
                      IconButton(
                        tooltip: booked ? 'A reserved slot is kept for its appointment' : 'Delete slot',
                        onPressed: booked
                            ? null
                            : () => repository.deleteSlot(slot.id).catchError((Object error) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Delete failed: $error')),
                                    );
                                  }
                                }),
                        icon: const Icon(Icons.delete_outline, size: 20),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          key: const Key('slot-add'),
          onPressed: () => _addSlot(context, repository, actorUid),
          child: const Text('Add a time'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Future<void> _addSlot(
    BuildContext context,
    BookingRepository repository,
    String? actorUid,
  ) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 17, minute: 0),
    );
    if (time == null) return;
    final start = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    try {
      await repository.createSlot(
        doctorId: doctor.id,
        startAt: start,
        endAt: start.add(const Duration(minutes: 30)),
        auditActorUid: actorUid,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Slot could not be added: $error')),
        );
      }
    }
  }
}

/// Shows the registration request exactly as the doctor submitted it: contact
/// address, professional details, BMDC number and the uploaded certificate.
/// Approval and rejection stay limited to the verifier roles and are written by
/// the same audited repository call the doctor card uses.
class _CredentialReviewDialog extends StatefulWidget {
  const _CredentialReviewDialog({
    required this.doctor,
    required this.canVerify,
    required this.active,
  });

  final BookingRecord doctor;
  final bool canVerify;
  final bool active;

  @override
  State<_CredentialReviewDialog> createState() => _CredentialReviewDialogState();
}

class _CredentialReviewDialogState extends State<_CredentialReviewDialog> {
  late Future<DocumentSnapshot<Map<String, dynamic>>> _credential;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _credential = FirebaseFirestore.instance
        .collection('doctorCredentials')
        .doc(widget.doctor.id)
        .get();
  }

  Future<void> _decide(String status) async {
    final actorUid = context.read<AdminSession>().account?.uid;
    if (actorUid == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await context.read<BookingRepository>().setProfessionalState(
            professional: widget.doctor,
            actorUid: actorUid,
            verificationStatus: status,
            active: status == 'verified' ? widget.active : false,
          );
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            status == 'verified'
                ? 'Doctor verified and published.'
                : 'Doctor application rejected.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('Update failed: $error')));
    }
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 170,
            child: Text(label, style: const TextStyle(color: AdminColors.muted, fontSize: 12)),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(color: AdminColors.ink, fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _evidence(Map<String, dynamic> data) {
    final encoded = data['documentData'] is String ? data['documentData'] as String : '';
    final type = data['documentType'] is String ? data['documentType'] as String : '';
    final name = data['documentName'] is String ? data['documentName'] as String : '';
    final size = data['documentSizeBytes'] is int ? data['documentSizeBytes'] as int : 0;
    if (encoded.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'No certificate uploaded yet.',
          style: TextStyle(color: AdminColors.coral, fontSize: 13),
        ),
      );
    }
    Uint8List bytes;
    try {
      bytes = base64Decode(encoded);
    } catch (_) {
      bytes = Uint8List(0);
    }
    final isImage = type == 'image/jpeg' || type == 'image/png';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Text(
          '$name · ${type.isEmpty ? 'unknown type' : type} · ${(size / 1024).toStringAsFixed(0)} KB',
          style: const TextStyle(color: AdminColors.muted, fontSize: 12),
        ),
        const SizedBox(height: 8),
        if (isImage && bytes.isNotEmpty)
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxHeight: 320),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AdminColors.muted.withValues(alpha: 0.3)),
            ),
            padding: const EdgeInsets.all(6),
            child: Image.memory(bytes, fit: BoxFit.contain),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: bytes.isEmpty
              ? null
              : () => openEvidenceBytes(
                    bytes: bytes,
                    mimeType: type.isEmpty ? 'application/octet-stream' : type,
                    fileName: name,
                  ),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: Text(isImage ? 'Open certificate in a new tab' : 'Open certificate (PDF)'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final doctor = widget.doctor;
    final status = doctor.text('verificationStatus');
    return AlertDialog(
      title: Text('BMDC verification · ${doctor.text('nameBn')}'),
      content: SizedBox(
        width: 620,
        height: 600,
        child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: _credential,
          builder: (context, snapshot) {
            final data = snapshot.data?.data();
            return ListView(
              children: [
                _row('Name', doctor.text('nameBn')),
                _row('Name (English)', doctor.text('nameEn')),
                _row('Email', doctor.text('email')),
                _row('Account UID', doctor.text('userId')),
                _row('Specialty', doctor.text('specialtyBn')),
                _row('Hospital', doctor.text('hospitalBn')),
                _row('Experience', '${doctor.number('experienceYears')} years'),
                _row(
                  'Consultation fee',
                  formatMoney(doctor.number('consultationFeeCents'), doctor.text('currency')),
                ),
                _row('Status', status),
                const Divider(height: 24),
                const Text(
                  'BMDC record',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                const SizedBox(height: 8),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: LinearProgressIndicator(minHeight: 3),
                  )
                else if (snapshot.hasError)
                  Text(
                    'The credential record could not be read: ${snapshot.error}',
                    style: const TextStyle(color: AdminColors.coral, fontSize: 13),
                  )
                else if (data == null)
                  const Text(
                    'No BMDC document submitted yet.',
                    style: TextStyle(color: AdminColors.coral, fontSize: 13),
                  )
                else ...[
                  _row('BMDC number', data['bmdcNumber'] is String ? data['bmdcNumber'] as String : ''),
                  _row(
                    'Council',
                    data['bmdcCouncil'] is String ? data['bmdcCouncil'] as String : '',
                  ),
                  _row(
                    'Name on certificate',
                    data['fullNameOnCertificate'] is String
                        ? data['fullNameOnCertificate'] as String
                        : '',
                  ),
                  _evidence(data),
                ],
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        if (widget.canVerify) ...[
          OutlinedButton(
            key: const Key('bmdc-review-reject'),
            onPressed: _busy ? null : () => _decide('rejected'),
            child: const Text('Reject application'),
          ),
          FilledButton(
            key: const Key('bmdc-review-approve'),
            onPressed: _busy ? null : () => _decide('verified'),
            child: Text(_busy ? 'Saving…' : 'Verify & publish'),
          ),
        ],
      ],
    );
  }
}
