import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../data/app_state.dart';
import '../../data/remote_content.dart';
import '../../data/remote_content_controller.dart';
import 'doctor_ui.dart';

/// Booking, then the honest payment step. Nothing here marks money as received:
/// the appointment is created as PAYMENT_PENDING and only an admin can verify a
/// payment before the slot becomes a confirmed consultation.
class DoctorBookingPage extends StatefulWidget {
  const DoctorBookingPage({
    super.key,
    required this.doctor,
    required this.slots,
  });

  final RemoteProfessional doctor;
  final List<RemoteAvailabilitySlot> slots;

  @override
  State<DoctorBookingPage> createState() => _DoctorBookingPageState();
}

enum _Phase { details, payment, submitted }

/// A local form validation message that is already localised.
class _ValidationError implements Exception {
  const _ValidationError(this.message);

  final String message;
}

enum _Reason {
  newProblem('নতুন সমস্যা', 'New problem'),
  followUp('ফলোআপ', 'Follow-up'),
  reportReview('রিপোর্ট দেখা', 'Report review'),
  other('অন্যান্য', 'Other');

  const _Reason(this.labelBn, this.labelEn);

  final String labelBn;
  final String labelEn;

  String label(bool bengali) => bengali ? labelBn : labelEn;
}

class _DoctorBookingPageState extends State<DoctorBookingPage> {
  late final TextEditingController _name;
  late final TextEditingController _contact;
  late final TextEditingController _age;
  late final TextEditingController _note;
  late final TextEditingController _reference;

  late Map<String, List<RemoteAvailabilitySlot>> _days;
  String? _dayKey;
  String? _slotId;
  _Reason? _reason;
  _Phase _phase = _Phase.details;
  bool _submitting = false;
  bool _paying = false;
  String? _appointmentId;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _name = TextEditingController(
      text: state.isGuest ? '' : state.displayName.trim(),
    );
    _contact = TextEditingController();
    _age = TextEditingController();
    _note = TextEditingController();
    _reference = TextEditingController();
    _days = _groupByDay(widget.slots);
    _dayKey = _days.keys.isEmpty ? null : _days.keys.first;
    final firstDay = _dayKey == null ? null : _days[_dayKey];
    _slotId = firstDay == null || firstDay.isEmpty ? null : firstDay.first.id;
  }

  @override
  void dispose() {
    _name.dispose();
    _contact.dispose();
    _age.dispose();
    _note.dispose();
    _reference.dispose();
    super.dispose();
  }

  static Map<String, List<RemoteAvailabilitySlot>> _groupByDay(
    List<RemoteAvailabilitySlot> slots,
  ) {
    final map = <String, List<RemoteAvailabilitySlot>>{};
    final sorted = [...slots]..sort((a, b) => a.startAt.compareTo(b.startAt));
    for (final slot in sorted) {
      final local = slot.startAt.toLocal();
      map.putIfAbsent(dateKey(local), () => []).add(slot);
    }
    return map;
  }

  RemoteAvailabilitySlot? get _selectedSlot {
    for (final slot in widget.slots) {
      if (slot.id == _slotId) return slot;
    }
    return null;
  }

  /// Read-only lookup for event handlers: `context.watch` is only valid inside
  /// build, so actions resolve the controller without subscribing.
  RemoteContentController? get _remote {
    try {
      return context.read<RemoteContentController>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final slot = _selectedSlot;
    final remote = _remote;
    final name = _name.text.trim();
    final contact = _contact.text.trim().replaceAll(' ', '');
    final age = _age.text.trim();

    setState(() => _error = null);
    if (slot == null) {
      setState(
        () => _error = _ValidationError(
          bengali ? 'অনুগ্রহ করে একটি সময় বেছে নিন।' : 'Choose a time slot.',
        ),
      );
      return;
    }
    if (name.isEmpty) {
      setState(
        () => _error = _ValidationError(
          bengali ? 'রোগীর নাম লিখুন।' : 'Enter the patient name.',
        ),
      );
      return;
    }
    final digits = contact.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 11 || digits.length > 14) {
      setState(
        () => _error = _ValidationError(
          bengali
              ? 'সঠিক মোবাইল নম্বর দিন (যেমন ০১৭… )।'
              : 'Enter a valid mobile number (for example 017…).',
        ),
      );
      return;
    }
    if (age.isNotEmpty) {
      final parsed = int.tryParse(age);
      if (parsed == null || parsed < 0 || parsed > 120) {
        setState(
          () => _error = _ValidationError(
            bengali ? 'বয়স ০–১২০ এর মধ্যে দিন।' : 'Enter an age between 0 and 120.',
          ),
        );
        return;
      }
    }
    if (remote == null) {
      setState(
        () => _error = _ValidationError(
          bengali
              ? 'এই মুহূর্তে বুকিং সেবা সংযোগযোগ্য নয়।'
              : 'Booking is unavailable right now.',
        ),
      );
      return;
    }
    if (!widget.doctor.canBeBooked) {
      setState(
        () => _error = _ValidationError(
          bengali
              ? 'এই ডাক্তারের অ্যাকাউন্ট এখনো সংযুক্ত নয়, তাই বুকিং নেওয়া যাচ্ছে না।'
              : 'This doctor has no linked account yet, so booking is not possible.',
        ),
      );
      return;
    }

    final parts = <String>[];
    if (age.isNotEmpty) parts.add('Age: $age');
    final reason = _reason;
    if (reason != null) parts.add('Reason: ${reason.labelEn}');
    final description = _note.text.trim();
    if (description.isNotEmpty) parts.add(description);
    final note = parts.join(' | ');
    if (note.length > 1000) {
      setState(
        () => _error = _ValidationError(
          bengali ? 'বিবরণ খুব বড় হয়েছে।' : 'The description is too long.',
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final id = await remote.requestAppointment(
        RemoteAppointmentRequest(
          doctorId: widget.doctor.id,
          doctorUserId: widget.doctor.userId,
          slotId: slot.id,
          scheduledAt: slot.startAt,
          feeCents: widget.doctor.consultationFeeCents,
          currency: widget.doctor.currency,
          consultationMethod: widget.doctor.consultationMethod(),
          patientContact: contact,
          patientName: name,
          patientNote: note,
        ),
      );
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _appointmentId = id;
        _phase = _Phase.payment;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = error;
      });
    }
  }

  Future<void> _payLater() async {
    Navigator.of(context).pop(true);
  }

  Future<void> _submitPayment() async {
    final id = _appointmentId;
    final reference = _reference.text.trim();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final remote = _remote;
    if (id == null || remote == null) return;
    if (reference.isEmpty) {
      setState(
        () => _error = _ValidationError(
          bengali
              ? 'ট্রানজেকশন আইডি / রেফারেন্স লিখুন।'
              : 'Enter the transaction id or reference.',
        ),
      );
      return;
    }
    setState(() {
      _paying = true;
      _error = null;
    });
    try {
      await remote.submitPaymentReference(id, reference);
      if (!mounted) return;
      setState(() {
        _paying = false;
        _phase = _Phase.submitted;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _paying = false;
        _error = error;
      });
    }
  }

  String _errorMessage(Object error, bool bengali) {
    if (error is _ValidationError) return error.message;
    if (error is AnonymousAuthDisabledException) {
      return bengali
          ? 'Firebase-এ অ্যানোনিমাস সাইন-ইন বন্ধ আছে, তাই বুকিং সংরক্ষণ করা যায়নি।'
          : 'Anonymous sign-in is disabled in Firebase, so the booking could not be saved.';
    }
    if (error is StateError) {
      return switch (error.message) {
        'slot-taken' => bengali
            ? 'এই সময়টি এইমাত্র অন্য একজন নিয়ে নিয়েছেন। অন্য সময় বেছে নিন।'
            : 'That time was just taken. Please choose another slot.',
        'slot-inactive' || 'slot-missing' => bengali
            ? 'এই সময়টি আর উপলব্ধ নেই। তালিকা রিফ্রেশ করুন।'
            : 'That slot is no longer available. Refresh the list.',
        _ => bengali
            ? 'সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।'
            : 'Check your connection and try again.',
      };
    }
    return bengali
        ? 'অনুরোধ পাঠানো যায়নি। সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।'
        : 'The request could not be sent. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final doctor = widget.doctor;
    final slot = _selectedSlot;
    final daySlots = _dayKey == null ? <RemoteAvailabilitySlot>[] : _days[_dayKey] ?? [];
    return Scaffold(
      key: const Key('doctor-booking'),
      backgroundColor: DoctorColors.background,
      appBar: AppBar(
        backgroundColor: DoctorColors.surface,
        foregroundColor: DoctorColors.ink,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          _phase == _Phase.details
              ? context.tr('অ্যাপয়েন্টমেন্ট বুকিং', 'Book appointment')
              : context.tr('পেমেন্ট', 'Payment'),
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: DoctorColors.ink,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                _doctorSummary(bengali),
                const SizedBox(height: 14),
                if (_phase == _Phase.details) ..._details(bengali, daySlots),
                if (_phase == _Phase.payment) ..._payment(bengali, slot),
                if (_phase == _Phase.submitted) ..._submitted(bengali),
                if (_error case final error?) ...[
                  const SizedBox(height: 12),
                  DoctorNote(
                    key: const Key('doctor-booking-error'),
                    text: _errorMessage(error, bengali),
                    tone: DoctorNoteTone.danger,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _doctorSummary(bool bengali) {
    final doctor = widget.doctor;
    return DoctorCardShell(
      child: Row(
        children: [
          DoctorPhoto(
            photoUrl: doctor.photoUrl,
            name: doctor.name(bengali),
            size: 54,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doctor.name(bengali),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: DoctorColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${doctor.specialty(bengali)} · ${doctor.fee}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: DoctorColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const VerifiedMark(size: 16),
        ],
      ),
    );
  }

  List<Widget> _details(bool bengali, List<RemoteAvailabilitySlot> daySlots) {
    final slot = _selectedSlot;
    return [
      DoctorCardShell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DoctorSectionTitle(
              title: context.tr('তারিখ বেছে নিন', 'Select date'),
            ),
            const SizedBox(height: 6),
            if (_days.isEmpty)
              Text(
                context.tr(
                  'এই ডাক্তার এখনো কোনো সময় ঘোষণা করেননি।',
                  'This doctor has not published any open time yet.',
                ),
                style: const TextStyle(fontSize: 11.5, color: DoctorColors.muted),
              )
            else
              SizedBox(
                height: 66,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _days.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final key = _days.keys.elementAt(index);
                    final first = _days[key]!.first.startAt.toLocal();
                    final selected = key == _dayKey;
                    return InkWell(
                      key: Key('doctor-day-$key'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: _submitting
                          ? null
                          : () => setState(() {
                              _dayKey = key;
                              final items = _days[key]!;
                              _slotId = items.isEmpty ? null : items.first.id;
                            }),
                      child: Container(
                        width: 58,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? DoctorColors.teal
                              : DoctorColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? DoctorColors.teal
                                : DoctorColors.line,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              doctorWeekday(first, bengali),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? Colors.white70
                                    : DoctorColors.muted,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${first.day}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: selected ? Colors.white : DoctorColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 12),
            DoctorNote(
              text: context.tr(
                'নির্বাচিত দিনের জন্য কেবল এই সময়গুলোই প্রযোজ্য।',
                'Only these times are available for the selected date.',
              ),
            ),
            const SizedBox(height: 16),
            DoctorSectionTitle(
              title: context.tr('সময় বেছে নিন', 'Select time slot'),
            ),
            const SizedBox(height: 8),
            if (daySlots.isEmpty)
              Text(
                context.tr(
                  'এই দিনে কোনো সময় নেই।',
                  'No time on this date.',
                ),
                style: const TextStyle(fontSize: 11.5, color: DoctorColors.muted),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in daySlots)
                    DoctorPill(
                      key: Key('doctor-slot-${item.id}'),
                      label: clockTime(item.startAt.toLocal()),
                      selected: item.id == _slotId,
                      onTap: _submitting
                          ? null
                          : () => setState(() {
                              _slotId = item.id;
                              _error = null;
                            }),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            DoctorNote(
              text: context.tr(
                'এই অ্যাপয়েন্টমেন্ট কেবল নির্বাচিত দিনের জন্যই কার্যকর।',
                'This appointment is valid only for the selected day.',
              ),
              tone: DoctorNoteTone.amber,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      DoctorCardShell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DoctorSectionTitle(
              title: context.tr('রোগীর তথ্য', 'Patient information'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('doctor-patient-name'),
              controller: _name,
              enabled: !_submitting,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: context.tr('রোগীর নাম', 'Patient name'),
                counterText: '',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('doctor-patient-contact'),
              controller: _contact,
              enabled: !_submitting,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+]'))],
              maxLength: 14,
              decoration: InputDecoration(
                labelText: context.tr('মোবাইল নম্বর', 'Mobile number'),
                counterText: '',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('doctor-patient-age'),
              controller: _age,
              enabled: !_submitting,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 3,
              decoration: InputDecoration(
                labelText: context.tr('বয়স (ঐচ্ছিক)', 'Age (optional)'),
                counterText: '',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              context.tr('পরামর্শের কারণ', 'Reason for consultation'),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: DoctorColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final reason in _Reason.values)
                  DoctorPill(
                    key: Key('doctor-reason-${reason.name}'),
                    label: reason.label(bengali),
                    selected: _reason == reason,
                    onTap: _submitting
                        ? null
                        : () => setState(() {
                            _reason = _reason == reason ? null : reason;
                          }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('doctor-patient-note'),
              controller: _note,
              enabled: !_submitting,
              minLines: 2,
              maxLines: 4,
              maxLength: 600,
              decoration: InputDecoration(
                labelText: context.tr(
                  'সংক্ষিপ্ত সমস্যা (ঐচ্ছিক)',
                  'Short problem description (optional)',
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            Text(
              context.tr(
                'এই তথ্য শুধু আপনার, সংশ্লিষ্ট ডাক্তার ও অনুমোদিত অ্যাডমিন দেখতে পান।',
                'Only you, the assigned doctor and authorised admins can see this.',
              ),
              style: const TextStyle(fontSize: 10.5, color: DoctorColors.muted),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _summary(bengali, slot),
      const SizedBox(height: 14),
      SizedBox(
        height: 50,
        child: FilledButton(
          key: const Key('doctor-booking-submit'),
          onPressed: _submitting ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: DoctorColors.teal,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: _submitting
              ? const SizedBox(
                  key: Key('doctor-booking-progress'),
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(context.tr('বুকিং নিশ্চিত করুন', 'Confirm booking')),
        ),
      ),
    ];
  }

  Widget _summary(bool bengali, RemoteAvailabilitySlot? slot) {
    final doctor = widget.doctor;
    final duration = doctor.consultationDurationMinutes;
    return DoctorCardShell(
      key: const Key('doctor-booking-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DoctorSectionTitle(
            title: context.tr('বুকিং সারসংক্ষেপ', 'Booking summary'),
          ),
          const SizedBox(height: 10),
          _SummaryRow(
            label: context.tr('ডাক্তার', 'Doctor'),
            value: doctor.name(bengali),
          ),
          _SummaryRow(
            label: context.tr('তারিখ', 'Date'),
            value: slot == null
                ? '—'
                : doctorDayLabel(slot.startAt.toLocal(), bengali),
          ),
          _SummaryRow(
            label: context.tr('সময়', 'Time'),
            value: slot == null ? '—' : clockTime(slot.startAt.toLocal()),
          ),
          if (duration != null)
            _SummaryRow(
              label: context.tr('সময়কাল', 'Duration'),
              value: context.tr('$duration মিনিট', '$duration minutes'),
            ),
          _SummaryRow(
            label: context.tr('পদ্ধতি', 'Method'),
            value: doctor.consultationMethod() == 'online'
                ? context.tr('অনলাইন ভিডিও কল', 'Online video call')
                : context.tr('চেম্বারে সরাসরি', 'In person'),
          ),
          _SummaryRow(
            label: context.tr('রোগী', 'Patient'),
            value: _name.text.trim().isEmpty
                ? '—'
                : '${_name.text.trim()} · ${_contact.text.trim().isEmpty ? '—' : _contact.text.trim()}',
          ),
          const Divider(height: 22, color: DoctorColors.line),
          _SummaryRow(
            label: context.tr('মোট পরিশোধযোগ্য', 'Total payable'),
            value: doctor.fee,
            emphasise: true,
          ),
        ],
      ),
    );
  }

  List<Widget> _payment(bool bengali, RemoteAvailabilitySlot? slot) {
    return [
      DoctorCardShell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DoctorSectionTitle(
              title: context.tr('পেমেন্টের তথ্য', 'Payment details'),
            ),
            const SizedBox(height: 10),
            _SummaryRow(
              label: context.tr('বুকিং আইডি', 'Booking ID'),
              value: _appointmentId ?? '—',
              monospace: true,
            ),
            _SummaryRow(
              label: context.tr('তারিখ ও সময়', 'Date and time'),
              value: slot == null
                  ? '—'
                  : '${doctorDayLabel(slot.startAt.toLocal(), bengali)} · ${clockTime(slot.startAt.toLocal())}',
            ),
            _SummaryRow(
              label: context.tr('ফি', 'Fee'),
              value: widget.doctor.fee,
              emphasise: true,
            ),
            const Divider(height: 22, color: DoctorColors.line),
            Text(
              context.tr('পেমেন্ট পদ্ধতি', 'Payment method'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: DoctorColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            _MethodRow(
              label: 'bKash',
              note: context.tr('পেমেন্ট চালু হয়নি', 'Payment not active'),
            ),
            _MethodRow(
              label: 'Nagad',
              note: context.tr('পেমেন্ট চালু হয়নি', 'Payment not active'),
            ),
            _MethodRow(
              label: context.tr('কার্ড / অনলাইন', 'Card / online'),
              note: context.tr('শীঘ্রই আসছে', 'Coming soon'),
            ),
            const SizedBox(height: 8),
            DoctorNote(
              text: context.tr(
                'পেমেন্ট গেটওয়ে এখনো সংযুক্ত হয়নি। পেমেন্টের তথ্য জমা দিলে অ্যাডমিন যাচাই করে অনুমোদন দেবেন — কোনো টাকা স্বয়ংক্রিয়ভাবে কাটা হয় না।',
                'No payment gateway is connected yet. Submit the payment details and an admin verifies them; nothing is charged automatically.',
              ),
              tone: DoctorNoteTone.amber,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('doctor-booking-reference'),
              controller: _reference,
              enabled: !_paying,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: context.tr(
                  'ট্রানজেকশন আইডি / রেফারেন্স',
                  'Transaction ID / reference',
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            DoctorNote(
              text: context.tr(
                'অ্যাডমিন যাচাই না করা পর্যন্ত বুকিং নিশ্চিত নয়।',
                'The booking is not confirmed until an admin verifies the payment.',
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              width: double.infinity,
              child: FilledButton(
                key: const Key('doctor-booking-pay'),
                onPressed: _paying ? null : _submitPayment,
                style: FilledButton.styleFrom(
                  backgroundColor: DoctorColors.teal,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: _paying
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        context.tr('পেমেন্ট তথ্য জমা দিন', 'Submit payment details'),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('doctor-booking-later'),
                onPressed: _paying ? null : _payLater,
                style: OutlinedButton.styleFrom(
                  foregroundColor: DoctorColors.teal,
                  side: const BorderSide(color: DoctorColors.line),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  context.tr('পরে পেমেন্ট করব', 'I will pay later'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _submitted(bool bengali) {
    return [
      DoctorCardShell(
        key: const Key('doctor-booking-submitted'),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: DoctorColors.tealSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.mark_email_read_outlined,
                size: 30,
                color: DoctorColors.teal,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              context.tr(
                'পেমেন্টের তথ্য জমা হয়েছে',
                'Payment details submitted',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: DoctorColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'অ্যাডমিন যাচাই করে অনুমোদন দিলে বুকিং নিশ্চিত হবে এবং সময় ডাক্তারের সাথে নির্ধারিত হবে। টাকা এখনো যাচাই হয়নি।',
                'An admin will verify it and approve the booking; the time is then scheduled with the doctor. The payment is not verified yet.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                height: 1.55,
                color: DoctorColors.muted,
              ),
            ),
            const SizedBox(height: 12),
            _SummaryRow(
              label: context.tr('বুকিং আইডি', 'Booking ID'),
              value: _appointmentId ?? '—',
              monospace: true,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 46,
              width: double.infinity,
              child: FilledButton(
                key: const Key('doctor-booking-done'),
                onPressed: () => Navigator.of(context).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: DoctorColors.teal,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  context.tr('আমার অ্যাপয়েন্টমেন্ট', 'My appointments'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ];
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasise = false,
    this.monospace = false,
  });

  final String label;
  final String value;
  final bool emphasise;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: DoctorColors.muted),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: SelectableText(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: emphasise ? 14 : 11.5,
                fontWeight: emphasise ? FontWeight.w800 : FontWeight.w700,
                color: DoctorColors.ink,
                fontFamily: monospace ? 'monospace' : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MethodRow extends StatelessWidget {
  const _MethodRow({required this.label, required this.note});

  final String label;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: DoctorColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DoctorColors.line),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            size: 17,
            color: DoctorColors.muted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: DoctorColors.ink,
              ),
            ),
          ),
          Text(
            note,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: DoctorColors.amber,
            ),
          ),
        ],
      ),
    );
  }
}
