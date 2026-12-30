import 'package:flutter/material.dart';

import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/doctor_logo.dart';
import '../widgets/section_card.dart';
import 'profile_screen.dart';

/// Signed-in home for a verified doctor. Appointment, availability, content and
/// prescription tools are listed as upcoming modules instead of being faked.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  late String _status = widget.profile.onlineStatus;
  bool _savingStatus = false;

  @override
  void didUpdateWidget(covariant HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_savingStatus &&
        oldWidget.profile.onlineStatus != widget.profile.onlineStatus) {
      _status = widget.profile.onlineStatus;
    }
  }

  Future<void> _setStatus(String status) async {
    final previous = _status;
    setState(() {
      _status = status;
      _savingStatus = true;
    });
    try {
      await widget.repository.setOnlineStatus(widget.profile.userId, status);
      if (!mounted) return;
      setState(() => _savingStatus = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'অবস্থা আপডেট হয়েছে: ${DoctorProfile.onlineStatusLabelBn(status)}',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = previous;
        _savingStatus = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(dataErrorMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const DoctorLogoLockup(height: 24),
        actions: [
          IconButton(
            tooltip: 'লগআউট',
            onPressed: () => DoctorAuth().signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _index,
          children: [
            _buildHome(),
            _buildAppointments(),
            ProfileEditor(
              profile: widget.profile,
              repository: widget.repository,
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'হোম',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note),
            label: 'অ্যাপয়েন্টমেন্ট',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'প্রোফাইল',
          ),
        ],
      ),
    );
  }

  Widget _buildHome() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'স্বাগতম, ${widget.profile.nameBn}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: DoctorPalette.ink,
                          ),
                        ),
                      ),
                      const StatusPill(
                        label: 'যাচাই সম্পন্ন',
                        color: DoctorPalette.teal,
                        icon: Icons.verified_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.profile.hospitalBn.isEmpty
                        ? widget.profile.specialtyBn
                        : '${widget.profile.specialtyBn} • ${widget.profile.hospitalBn}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: DoctorPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(
                        Icons.public,
                        size: 16,
                        color: DoctorPalette.teal,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.profile.isPublic
                              ? 'আপনার প্রোফাইল রোগীদের ডাক্তার তালিকায় প্রকাশিত।'
                              : 'প্রোফাইল প্রকাশের জন্য অ্যাডমিনের অনুমোদন প্রয়োজন।',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: DoctorPalette.muted,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'এখনকার অবস্থা',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: DoctorPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'রোগীরা এই অবস্থা দেখে বুঝতে পারেন আপনি কনসালটেশনের জন্য প্রস্তুত কিনা।',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: DoctorPalette.muted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final status in DoctorProfile.onlineStatuses)
                        ChoiceChip(
                          label: Text(
                            DoctorProfile.onlineStatusLabelBn(status),
                          ),
                          selected: _status == status,
                          onSelected: _savingStatus
                              ? null
                              : (selected) {
                                  if (selected) _setStatus(status);
                                },
                        ),
                    ],
                  ),
                  if (_savingStatus) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(
                      minHeight: 3,
                      color: DoctorPalette.teal,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            const SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'পরবর্তী ধাপে যুক্ত হবে',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: DoctorPalette.ink,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'এই মডিউলগুলো এখনো এই অ্যাপে বাস্তবায়ন করা হয়নি। '
                    'প্রতিটি ইন্টিগ্রেশন সম্পন্ন ও পরীক্ষা করার পরই চালু করা হবে।',
                    style: TextStyle(
                      fontSize: 12,
                      color: DoctorPalette.muted,
                      height: 1.4,
                    ),
                  ),
                  SizedBox(height: 12),
                  _UpcomingRow(
                    icon: Icons.event_available_outlined,
                    title: 'অ্যাপয়েন্টমেন্ট ও নোটিফিকেশন',
                  ),
                  _UpcomingRow(
                    icon: Icons.schedule_outlined,
                    title: 'সময়সূচি ও বুকিং নিয়ন্ত্রণ',
                  ),
                  _UpcomingRow(
                    icon: Icons.article_outlined,
                    title: 'পেশাগত কনটেন্ট আপলোড',
                  ),
                  _UpcomingRow(
                    icon: Icons.description_outlined,
                    title: 'রোগী পরামর্শ ও প্রেসক্রিপশন',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppointments() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: const [
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusPill(
                    label: 'পরবর্তী ধাপ',
                    color: DoctorPalette.warning,
                    icon: Icons.construction_outlined,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'অ্যাপয়েন্টমেন্ট ব্যবস্থাপনা এখনো যুক্ত হয়নি',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: DoctorPalette.ink,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'রোগীর বুকিং দেখা, গ্রহণ বা বাতিল করা, সময় পরিবর্তন এবং '
                    'অ্যাপয়েন্টমেন্ট নোটিফিকেশন — এই ফিচারগুলো পরের ধাপে বাস্তবায়ন করা হবে। '
                    'ততদিন রোগীরা ওয়েবসাইট ও RelaxMet অ্যাপ থেকে বুকিং করতে পারবেন।',
                    style: TextStyle(
                      fontSize: 13,
                      color: DoctorPalette.muted,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: DoctorPalette.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 13, color: DoctorPalette.ink),
            ),
          ),
          const Text(
            'শীঘ্রই',
            style: TextStyle(fontSize: 11, color: DoctorPalette.muted),
          ),
        ],
      ),
    );
  }
}
