import 'package:flutter/material.dart';

import '../l10n/bn_format.dart';
import '../models/appointment.dart';
import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';

/// Availability manager: publish the time slots patients can book.
class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  DateTime _selected = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final days = List.generate(14, (index) {
      final base = DateTime.now().add(Duration(days: index));
      return DateTime(base.year, base.month, base.day);
    });
    return Scaffold(
      body: Column(
        children: [
          GradientHeader(
            padding: const EdgeInsets.fromLTRB(12, 10, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'সময়সূচি',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _addSlot(context),
                      style: TextButton.styleFrom(
                        backgroundColor: DoctorPalette.mintBright,
                        foregroundColor: DoctorPalette.navy,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 32),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 15),
                      label: const Text(
                        'স্লট',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Text(
                    'রোগীরা শুধু খোলা স্লট বুক করতে পারেন। বুক হওয়া স্লট স্বয়ংক্রিয়ভাবে '
                    'লক হয়ে যায়।',
                    style: TextStyle(
                      color: Color(0xFFBCD2E2),
                      fontSize: 11,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 70,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(left: 8),
                    itemCount: days.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final day = days[index];
                      final selected = day.day == _selected.day &&
                          day.month == _selected.month;
                      return GestureDetector(
                        onTap: () => setState(() => _selected = day),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 56,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: selected
                                ? DoctorPalette.mintBright
                                : Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? DoctorPalette.mintBright
                                  : Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                index == 0 ? 'আজ' : weekdayShortBn(day),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: selected
                                      ? DoctorPalette.navy
                                      : Colors.white70,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                bnDigits(day.day),
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: selected
                                      ? DoctorPalette.navy
                                      : Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<DoctorSlot>>(
              stream: widget.repository.watchSlots(widget.profile.userId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return ErrorState(message: dataErrorMessage(snapshot.error!));
                }
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LoadingState(label: 'স্লট লোড হচ্ছে…');
                }
                final slots = (snapshot.data ?? const <DoctorSlot>[])
                    .where(
                      (slot) =>
                          slot.startAt.year == _selected.year &&
                          slot.startAt.month == _selected.month &&
                          slot.startAt.day == _selected.day,
                    )
                    .toList();
                if (slots.isEmpty) {
                  return Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          child: EmptyState(
                            icon: Icons.schedule_outlined,
                            title: '${formatDateBn(_selected)} কোনো স্লট নেই',
                            message: 'এই দিনে রোগীরা এখনো বুক করতে পারবেন না। '
                                'একটি স্লট যোগ করে সময় জানিয়ে দিন।',
                            actionLabel: 'স্লট যোগ করুন',
                            onAction: () => _addSlot(context),
                          ),
                        ),
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                  itemCount: slots.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 9),
                  itemBuilder: (context, index) => _SlotTile(
                    slot: slots[index],
                    repository: widget.repository,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addSlot(BuildContext context) async {
    final result = await showModalBottomSheet<(DateTime, DateTime)>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _AddSlotSheet(date: _selected),
    );
    if (result == null || !context.mounted) return;
    try {
      await widget.repository.createSlot(
        doctorUserId: widget.profile.userId,
        startAt: result.$1,
        endAt: result.$2,
      );
      if (!context.mounted) return;
      showAppSnack(context, 'স্লট যোগ হয়েছে');
    } catch (error) {
      if (!context.mounted) return;
      showAppSnack(context, dataErrorMessage(error), error: true);
    }
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({required this.slot, required this.repository});

  final DoctorSlot slot;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    final booked = slot.isBooked;
    return AppCard(
      padding: const EdgeInsets.all(13),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: booked
                  ? DoctorPalette.blueSoft
                  : slot.active
                  ? DoctorPalette.greenSoft
                  : const Color(0xFFF1F4F2),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Column(
              children: [
                Text(
                  formatTimeBn(slot.startAt).split(' ').last,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: booked
                        ? DoctorPalette.blue
                        : slot.active
                        ? DoctorPalette.green
                        : DoctorPalette.muted,
                  ),
                ),
                Text(
                  formatTimeBn(slot.endAt).split(' ').last,
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: DoctorPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  timeRangeBn(slot.startAt, slot.endAt),
                  style: DoctorText.subtitle.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 3),
                TagPill(
                  label: booked
                      ? 'বুক হয়েছে'
                      : slot.active
                      ? 'খোলা আছে'
                      : 'বন্ধ',
                  tone: booked
                      ? PillTone.info
                      : slot.active
                      ? PillTone.success
                      : PillTone.neutral,
                  dense: true,
                ),
              ],
            ),
          ),
          if (!booked)
            Switch(
              value: slot.active,
              activeThumbColor: DoctorPalette.teal,
              onChanged: (value) async {
                try {
                  await repository.setSlotActive(slot.id, value);
                } catch (error) {
                  if (!context.mounted) return;
                  showAppSnack(context, dataErrorMessage(error), error: true);
                }
              },
            ),
          if (!booked)
            IconButton(
              tooltip: 'স্লট মুছুন',
              onPressed: () async {
                final confirmed = await confirmDialog(
                  context,
                  title: 'স্লট মুছবেন?',
                  message: 'মুছে ফেললে রোগীরা এই সময় আর বুক করতে পারবেন না।',
                  confirmLabel: 'মুছুন',
                  destructive: true,
                );
                if (!confirmed) return;
                try {
                  await repository.deleteSlot(slot.id);
                  if (!context.mounted) return;
                  showAppSnack(context, 'স্লট মুছে ফেলা হয়েছে');
                } catch (error) {
                  if (!context.mounted) return;
                  showAppSnack(context, dataErrorMessage(error), error: true);
                }
              },
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: DoctorPalette.danger,
              ),
            ),
        ],
      ),
    );
  }
}

class _AddSlotSheet extends StatefulWidget {
  const _AddSlotSheet({required this.date});

  final DateTime date;

  @override
  State<_AddSlotSheet> createState() => _AddSlotSheetState();
}

class _AddSlotSheetState extends State<_AddSlotSheet> {
  TimeOfDay _start = const TimeOfDay(hour: 10, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 12, minute: 0);
  String? _error;

  Future<void> _pick(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
      helpText: isStart ? 'শুরুর সময়' : 'শেষের সময়',
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
      } else {
        _end = picked;
      }
    });
  }

  void _save() {
    final start = DateTime(
      widget.date.year,
      widget.date.month,
      widget.date.day,
      _start.hour,
      _start.minute,
    );
    final end = DateTime(
      widget.date.year,
      widget.date.month,
      widget.date.day,
      _end.hour,
      _end.minute,
    );
    if (!end.isAfter(start)) {
      setState(() => _error = 'শেষের সময় শুরুর সময়ের পরে হতে হবে।');
      return;
    }
    if (start.isBefore(DateTime.now())) {
      setState(() => _error = 'অতীতের সময়ে স্লট তৈরি করা যাবে না।');
      return;
    }
    Navigator.of(context).pop((start, end));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: DoctorPalette.line,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'নতুন স্লট',
              style: DoctorText.title.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 3),
            Text(
              formatDateBn(widget.date),
              style: DoctorText.caption,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SoftButton(
                    label: formatTimeBn(
                      DateTime(2024, 1, 1, _start.hour, _start.minute),
                    ),
                    icon: Icons.play_arrow_rounded,
                    height: 50,
                    onPressed: () => _pick(true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SoftButton(
                    label: formatTimeBn(
                      DateTime(2024, 1, 1, _end.hour, _end.minute),
                    ),
                    icon: Icons.stop_rounded,
                    height: 50,
                    onPressed: () => _pick(false),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: DoctorPalette.danger,
                  fontSize: 11.5,
                ),
              ),
            ],
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'স্লট যোগ করুন',
              icon: Icons.add_rounded,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
