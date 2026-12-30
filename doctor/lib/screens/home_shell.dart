import 'dart:async';

import 'package:flutter/material.dart';

import '../models/doctor_profile.dart';
import '../services/doctor_repository.dart';
import '../services/push_service.dart';
import '../theme.dart';
import 'appointment_detail_screen.dart';
import 'appointments_screen.dart';
import 'chat_screens.dart';
import 'dashboard_screen.dart';
import 'profile_screen.dart';

/// Signed-in shell: four tabs (home, appointments, chat, profile) with a navy
/// bottom bar, exactly like the approved reference design.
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
  StreamSubscription<String>? _pushSubscription;

  @override
  void initState() {
    super.initState();
    // A tapped push notification carries the appointment id; the shell opens
    // the detail screen as soon as the doctor is signed in.
    _pushSubscription = PushService.appointmentTaps.listen((id) {
      if (!mounted || id.isEmpty) return;
      openAppointmentById(context, widget.repository, id);
    });
  }

  @override
  void dispose() {
    _pushSubscription?.cancel();
    super.dispose();
  }

  void _openTab(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          DashboardScreen(
            profile: profile,
            repository: widget.repository,
            onOpenTab: _openTab,
          ),
          AppointmentsScreen(
            profile: profile,
            repository: widget.repository,
          ),
          ChatListScreen(
            profile: profile,
            repository: widget.repository,
          ),
          MyProfileScreen(
            profile: profile,
            repository: widget.repository,
          ),
        ],
      ),
      bottomNavigationBar: _DoctorNavBar(
        index: _index,
        onSelected: _openTab,
        items: const [
          (Icons.grid_view_rounded, Icons.grid_view_outlined, 'হোম'),
          (Icons.event_note_rounded, Icons.event_note_outlined, 'অ্যাপয়েন্টমেন্ট'),
          (Icons.forum_rounded, Icons.forum_outlined, 'চ্যাট'),
          (Icons.person_rounded, Icons.person_outline_rounded, 'প্রোফাইল'),
        ],
      ),
    );
  }
}

class _DoctorNavBar extends StatelessWidget {
  const _DoctorNavBar({
    required this.index,
    required this.onSelected,
    required this.items,
  });

  final int index;
  final ValueChanged<int> onSelected;
  final List<(IconData, IconData, String)> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: DoctorPalette.navy,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: Color(0x1F0B2545),
            blurRadius: 22,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i += 1)
                Expanded(
                  child: _NavItem(
                    selected: i == index,
                    activeIcon: items[i].$1,
                    icon: items[i].$2,
                    label: items[i].$3,
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.selected,
    required this.activeIcon,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData activeIcon;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: selected
                    ? DoctorPalette.mint.withValues(alpha: 0.16)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(
                selected ? activeIcon : icon,
                size: 21,
                color: selected ? DoctorPalette.mint : Colors.white60,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? DoctorPalette.mint : Colors.white60,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
