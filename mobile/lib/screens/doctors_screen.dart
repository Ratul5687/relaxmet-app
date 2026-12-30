import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../data/remote_content.dart';
import '../data/remote_content_controller.dart';
import '../widgets/remote_content_status.dart';
import 'doctor/doctor_appointments_page.dart';
import 'doctor/doctor_booking_page.dart';
import 'doctor/doctor_profile_page.dart';
import 'doctor/doctor_ui.dart';

/// Doctor section of the patient app: home, directory and the patient's own
/// appointments, following the approved "Doctor Consultation" design.
class DoctorsScreen extends StatefulWidget {
  const DoctorsScreen({super.key});

  @override
  State<DoctorsScreen> createState() => _DoctorsScreenState();
}

enum _Sort { relevance, feeLow, mostExperienced }

class _DoctorsScreenState extends State<DoctorsScreen> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  int _tab = 0;
  String _query = '';
  String? _specialtyBn;
  bool _onlineOnly = false;
  bool _onlineMethodOnly = false;
  _Sort _sort = _Sort.relevance;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final remote = remoteContentOrNull(context);
    final doctors =
        remote?.content.professionals ?? const <RemoteProfessional>[];
    final slots =
        remote?.content.availabilitySlots ?? const <RemoteAvailabilitySlot>[];
    final loading = remote?.isLoading ?? false;
    final doctorsById = {for (final doctor in doctors) doctor.id: doctor};

    return Scaffold(
      key: const Key('doctors-screen'),
      backgroundColor: DoctorColors.background,
      appBar: AppBar(
        backgroundColor: DoctorColors.surface,
        foregroundColor: DoctorColors.ink,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (_tab != 0) {
              setState(() => _tab = 0);
              return;
            }
            Navigator.of(context).maybePop();
          },
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('ডাক্তার', 'Doctors'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: DoctorColors.ink,
              ),
            ),
            Text(
              context.tr(
                'যাচাইকৃত বিশেষজ্ঞের পরামর্শ',
                'Consultation with verified specialists',
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: DoctorColors.muted,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('doctors-search-action'),
            tooltip: context.tr('ডাক্তার খুঁজুন', 'Search doctors'),
            icon: const Icon(Icons.search_rounded),
            onPressed: () {
              setState(() => _tab = 1);
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _searchFocus.requestFocus(),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: switch (_tab) {
              0 => _home(bengali, doctors, slots, loading, remote),
              1 => _directory(bengali, doctors, slots, loading, remote),
              _ => DoctorAppointmentsPage(doctors: doctorsById),
            },
          ),
        ),
      ),
      bottomNavigationBar: _BottomNav(
        index: _tab,
        onSelect: (index) => setState(() => _tab = index),
        bengali: bengali,
      ),
    );
  }

  List<RemoteAvailabilitySlot> _doctorSlots(
    List<RemoteAvailabilitySlot> slots,
    String doctorId,
  ) {
    // The parser already rejects inactive, booked and past slots, so this only
    // groups the doctor's own open times.
    final items = slots.where((slot) => slot.doctorId == doctorId).toList()
      ..sort((a, b) => a.startAt.compareTo(b.startAt));
    return items;
  }

  List<RemoteProfessional> _filtered(List<RemoteProfessional> doctors) {
    final items = doctors.where((doctor) {
      if (_specialtyBn != null && doctor.specialtyBn != _specialtyBn) {
        return false;
      }
      if (_onlineOnly && !doctor.isOnline) return false;
      if (_onlineMethodOnly && !doctor.consultationMethods.contains('online')) {
        return false;
      }
      return doctor.matches(_query);
    }).toList();
    switch (_sort) {
      case _Sort.feeLow:
        items.sort(
          (a, b) => a.consultationFeeCents.compareTo(b.consultationFeeCents),
        );
      case _Sort.mostExperienced:
        items.sort((a, b) => b.experienceYears.compareTo(a.experienceYears));
      case _Sort.relevance:
        items.sort((a, b) => a.nameEn.toLowerCase().compareTo(b.nameEn.toLowerCase()));
    }
    return items;
  }

  Widget _home(
    bool bengali,
    List<RemoteProfessional> doctors,
    List<RemoteAvailabilitySlot> slots,
    bool loading,
    RemoteContentController? remote,
  ) {
    final online = doctors.where((doctor) => doctor.isOnline).toList();
    final specialties = <String, List<RemoteProfessional>>{};
    for (final doctor in doctors) {
      specialties.putIfAbsent(doctor.specialtyBn, () => []).add(doctor);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _hero(bengali),
        const SizedBox(height: 14),
        _searchLauncher(bengali),
        if (doctors.isEmpty && loading) ...[
          const SizedBox(height: 16),
          const DoctorSkeletonList(rows: 3),
        ] else if (doctors.isEmpty) ...[
          const SizedBox(height: 16),
          _emptyDoctors(bengali, remote),
        ] else ...[
          if (specialties.isNotEmpty) ...[
            const SizedBox(height: 20),
            DoctorSectionTitle(
              title: context.tr('বিশেষত্ব', 'Specialties'),
              action: context.tr('সব দেখুন', 'See all'),
              onAction: () => setState(() => _tab = 1),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 116,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: specialties.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final entry = specialties.entries.elementAt(index);
                  final first = entry.value.first;
                  return _SpecialtyCard(
                    key: Key('doctor-specialty-${entry.value.first.id}'),
                    label: first.specialty(bengali),
                    iconLabel: first.specialty(true),
                    count: entry.value.length,
                    bengali: bengali,
                    onTap: () => setState(() {
                      _specialtyBn = entry.key;
                      _tab = 1;
                    }),
                  );
                },
              ),
            ),
          ],
          if (online.isNotEmpty) ...[
            const SizedBox(height: 20),
            DoctorSectionTitle(
              title: context.tr('এখন অনলাইনে', 'Available online now'),
              action: context.tr('সব দেখুন', 'See all'),
              onAction: () => setState(() {
                _onlineOnly = true;
                _tab = 1;
              }),
            ),
            const SizedBox(height: 8),
            for (final doctor in online.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DoctorListRow(
                  key: Key('doctor-online-card-${doctor.id}'),
                  doctor: doctor,
                  bengali: bengali,
                  onOpen: () => _openProfile(doctor, slots),
                  onAction: _doctorSlots(slots, doctor.id).isEmpty
                      ? null
                      : () => _openBooking(doctor, slots),
                ),
              ),
          ],
          const SizedBox(height: 8),
          DoctorSectionTitle(
            title: context.tr('যাচাইকৃত ডাক্তার', 'Verified doctors'),
            action: context.tr('সব দেখুন', 'See all'),
            onAction: () => setState(() => _tab = 1),
          ),
          const SizedBox(height: 8),
          for (final doctor in doctors.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DoctorListRow(
                key: Key('doctor-card-${doctor.id}'),
                doctor: doctor,
                bengali: bengali,
                onOpen: () => _openProfile(doctor, slots),
                onAction: _doctorSlots(slots, doctor.id).isEmpty
                    ? null
                    : () => _openBooking(doctor, slots),
              ),
            ),
          const SizedBox(height: 6),
          DoctorNote(
            text: context.tr(
              'জরুরি অবস্থায় ৯৯৯-এ কল করুন। এই সেবা জরুরি চিকিৎসার বিকল্প নয়।',
              'In an emergency call 999. This service is never a substitute for emergency care.',
            ),
            tone: DoctorNoteTone.amber,
            icon: Icons.emergency_outlined,
          ),
        ],
      ],
    );
  }

  Widget _hero(bool bengali) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [DoctorColors.teal, DoctorColors.tealDeep],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.health_and_safety_outlined,
                      size: 13,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      context.tr('রোগীর জন্য', 'For patients'),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            context.tr(
              'বিশেষজ্ঞ ডাক্তারের পরামর্শ নিন',
              'Consult with expert doctors',
            ),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.25,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'যেকোনো সময়, যেকোনো জায়গা থেকে — যাচাইকৃত ডাক্তার, নিরাপদ পরামর্শ।',
              'Anytime, anywhere — verified doctors and a private consultation.',
            ),
            style: TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: Colors.white.withValues(alpha: 0.86),
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final find = SizedBox(
                height: 44,
                child: FilledButton(
                  key: const Key('doctor-hero-book'),
                  onPressed: () => setState(() => _tab = 1),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: DoctorColors.tealDeep,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: Text(context.tr('ডাক্তার খুঁজুন', 'Find a doctor')),
                ),
              );
              final online = SizedBox(
                height: 44,
                child: OutlinedButton(
                  key: const Key('doctor-hero-online'),
                  onPressed: () => setState(() {
                    _onlineOnly = true;
                    _tab = 1;
                  }),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(
                    context.tr('অনলাইন পরামর্শ', 'Online consultation'),
                  ),
                ),
              );
              // A 320dp phone cannot fit two labelled buttons side by side.
              if (constraints.maxWidth < 320) {
                return Column(
                  children: [
                    find,
                    const SizedBox(height: 8),
                    online,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: find),
                  const SizedBox(width: 10),
                  Expanded(child: online),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _searchLauncher(bool bengali) {
    return Material(
      color: DoctorColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: const Key('doctors-search-launcher'),
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          setState(() => _tab = 1);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _searchFocus.requestFocus(),
          );
        },
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DoctorColors.line),
          ),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, size: 19, color: DoctorColors.muted),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  context.tr(
                    'ডাক্তার বা বিশেষত্ব খুঁজুন...',
                    'Search doctor or specialty...',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: DoctorColors.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyDoctors(bool bengali, RemoteContentController? remote) {
    return Column(
      children: [
        DoctorEmptyState(
          key: const Key('doctors-empty'),
          title: context.tr(
            'এখনো কোনো যাচাইকৃত চিকিৎসক নেই',
            'No verified doctors yet',
          ),
          body: context.tr(
            'প্রতিটি ডাক্তারের নিবন্ধন, পরিচয় ও সম্মতি যাচাই না হওয়া পর্যন্ত তালিকায় কাউকে দেখানো হয় না। কোনো কাল্পনিক নাম, ছবি বা ফি নেই।',
            'No doctor appears until registration, identity and consent are verified. No invented names, photos or fees are shown.',
          ),
          icon: Icons.medical_services_outlined,
          action: SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton(
              key: const Key('doctors-book'),
              onPressed: null,
              child: Text(
                context.tr('অ্যাপয়েন্টমেন্ট শীঘ্রই', 'Appointments coming soon'),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (remote?.error != null)
          DoctorNote(
            text: context.tr(
              'ডাক্তার তালিকা আনা যায়নি। ইন্টারনেট সংযোগ পরীক্ষা করুন।',
              'The doctor list could not be loaded. Check the connection.',
            ),
            tone: DoctorNoteTone.danger,
            icon: Icons.cloud_off_rounded,
          ),
      ],
    );
  }

  Widget _directory(
    bool bengali,
    List<RemoteProfessional> doctors,
    List<RemoteAvailabilitySlot> slots,
    bool loading,
    RemoteContentController? remote,
  ) {
    final items = _filtered(doctors);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        TextField(
          key: const Key('doctor-search'),
          controller: _searchController,
          focusNode: _searchFocus,
          textInputAction: TextInputAction.search,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: context.tr(
              'ডাক্তার, বিশেষত্ব বা যোগ্যতা খুঁজুন',
              'Search doctor, specialty or qualification',
            ),
            prefixIcon: const Icon(Icons.search_rounded, size: 19),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                  ),
            filled: true,
            fillColor: DoctorColors.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: DoctorColors.line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: DoctorColors.line),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 32,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              DoctorPill(
                key: const Key('doctor-filter-all'),
                label: context.tr('সব', 'All'),
                selected:
                    !_onlineOnly && !_onlineMethodOnly && _specialtyBn == null,
                compact: true,
                onTap: () => setState(() {
                  _onlineOnly = false;
                  _onlineMethodOnly = false;
                  _specialtyBn = null;
                }),
              ),
              const SizedBox(width: 8),
              DoctorPill(
                key: const Key('doctor-filter-online'),
                label: context.tr('অনলাইনে', 'Online now'),
                icon: Icons.circle,
                color: _onlineOnly ? DoctorColors.tealDeep : DoctorColors.muted,
                selected: _onlineOnly,
                compact: true,
                onTap: () => setState(() => _onlineOnly = !_onlineOnly),
              ),
              const SizedBox(width: 8),
              DoctorPill(
                key: const Key('doctor-filter-video'),
                label: context.tr('ভিডিও কল', 'Video call'),
                icon: Icons.videocam_outlined,
                selected: _onlineMethodOnly,
                compact: true,
                onTap: () =>
                    setState(() => _onlineMethodOnly = !_onlineMethodOnly),
              ),
              const SizedBox(width: 8),
              DoctorPill(
                key: const Key('doctor-sort-fee'),
                label: context.tr('কম ফি আগে', 'Lowest fee'),
                icon: Icons.south_rounded,
                selected: _sort == _Sort.feeLow,
                compact: true,
                onTap: () => setState(
                  () => _sort = _sort == _Sort.feeLow
                      ? _Sort.relevance
                      : _Sort.feeLow,
                ),
              ),
              const SizedBox(width: 8),
              DoctorPill(
                key: const Key('doctor-sort-experience'),
                label: context.tr('অভিজ্ঞতা', 'Experience'),
                icon: Icons.trending_up_rounded,
                selected: _sort == _Sort.mostExperienced,
                compact: true,
                onTap: () => setState(
                  () => _sort = _sort == _Sort.mostExperienced
                      ? _Sort.relevance
                      : _Sort.mostExperienced,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (loading && doctors.isEmpty)
          const DoctorSkeletonList(rows: 4)
        else if (doctors.isEmpty)
          _emptyDoctors(bengali, remote)
        else ...[
          Text(
            context.tr(
              '${items.length} জন ডাক্তার',
              '${items.length} doctors',
            ),
            style: const TextStyle(fontSize: 11, color: DoctorColors.muted),
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            DoctorEmptyState(
              key: const Key('doctor-no-results'),
              title: context.tr('কোনো ডাক্তার পাওয়া যায়নি', 'No doctor found'),
              body: context.tr(
                'অন্য নাম, বিশেষত্ব বা ফিল্টার দিয়ে খুঁজুন।',
                'Try a different name, specialty or filter.',
              ),
              icon: Icons.search_off_rounded,
            )
          else
            for (final doctor in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DoctorListRow(
                  key: Key('doctor-card-${doctor.id}'),
                  doctor: doctor,
                  bengali: bengali,
                  onOpen: () => _openProfile(doctor, slots),
                  trailingLabel: _doctorSlots(slots, doctor.id).isEmpty
                      ? (bengali ? 'সময় নেই' : 'No time')
                      : null,
                  onAction: _doctorSlots(slots, doctor.id).isEmpty
                      ? null
                      : () => _openBooking(doctor, slots),
                ),
              ),
        ],
      ],
    );
  }

  void _openProfile(
    RemoteProfessional doctor,
    List<RemoteAvailabilitySlot> slots,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DoctorProfilePage(
          doctor: doctor,
          slots: _doctorSlots(slots, doctor.id),
        ),
      ),
    );
  }

  void _openBooking(
    RemoteProfessional doctor,
    List<RemoteAvailabilitySlot> slots,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DoctorBookingPage(
          doctor: doctor,
          slots: _doctorSlots(slots, doctor.id),
        ),
      ),
    );
  }
}

class _SpecialtyCard extends StatelessWidget {
  const _SpecialtyCard({
    super.key,
    required this.label,
    required this.iconLabel,
    required this.count,
    required this.bengali,
    required this.onTap,
  });

  final String label;
  final String iconLabel;
  final int count;
  final bool bengali;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DoctorColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 116,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DoctorColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(
                  color: DoctorColors.tealSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  doctorSpecialtyIcon(iconLabel),
                  size: 16,
                  color: DoctorColors.teal,
                ),
              ),
              const SizedBox(height: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: DoctorColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                bengali ? '$count জন ডাক্তার' : '$count doctors',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9.5, color: DoctorColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.index,
    required this.onSelect,
    required this.bengali,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.home_rounded, bengali ? 'হোম' : 'Home', 'doctor-tab-home'),
      (Icons.people_alt_rounded, bengali ? 'ডাক্তার' : 'Doctors', 'doctor-tab-doctors'),
      (
        Icons.event_note_rounded,
        bengali ? 'অ্যাপয়েন্টমেন্ট' : 'Appointments',
        'doctor-tab-appointments',
      ),
    ];
    return Container(
      decoration: const BoxDecoration(
        color: DoctorColors.surface,
        border: Border(top: BorderSide(color: DoctorColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              for (var position = 0; position < items.length; position++)
                Expanded(
                  child: InkWell(
                    key: Key(items[position].$3),
                    onTap: () => onSelect(position),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          items[position].$1,
                          size: 21,
                          color: position == index
                              ? DoctorColors.teal
                              : DoctorColors.muted,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          items[position].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: position == index
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: position == index
                                ? DoctorColors.teal
                                : DoctorColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
