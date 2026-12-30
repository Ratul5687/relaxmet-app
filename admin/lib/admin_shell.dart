// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'ai_companion_settings_page.dart';
import 'app_theme.dart';
import 'auth.dart';
import 'brand.dart';
import 'appointments_page.dart';
import 'content_page.dart';
import 'content_studio_page.dart';
import 'content_schema.dart';
import 'dashboard_page.dart';
import 'doctor_app_publishing_page.dart';
import 'doctors_page.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  String _selectedId = 'dashboard';

  static const _customSections = <String, String>{
    'content-studio': 'Content Studio',
    'appointments-board': 'Appointments board',
    'doctors-board': 'Doctors',
    'doctor-app-publishing': 'Doctor App Publishing',
    'ai-companion-settings': 'AI Companion Settings',
  };

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AdminSession>();
    final sections = adminContentSchemas
        .where((schema) => schema.canRead(session.roles))
        .toList();
    final customIds = _customSectionIds(session);
    final selectedIsAvailable =
        _selectedId == 'dashboard' ||
        customIds.contains(_selectedId) ||
        sections.any((section) => section.id == _selectedId);
    if (!selectedIsAvailable) _selectedId = 'dashboard';
    final selectedSchema = sections
        .where((section) => section.id == _selectedId)
        .firstOrNull;
    final title =
        _customSections[_selectedId] ??
        selectedSchema?.title ??
        'Platform overview';

    final Widget body = switch (_selectedId) {
      'content-studio' => const ContentStudioPage(),
      'appointments-board' => const AppointmentsPage(),
      'doctors-board' => const DoctorsPage(),
      'doctor-app-publishing' => const DoctorAppPublishingPage(),
      'ai-companion-settings' => const AiCompanionSettingsPage(),
      _ =>
        selectedSchema == null
            ? const DashboardPage()
            : ContentPage(
                key: ValueKey(selectedSchema.id),
                schema: selectedSchema,
              ),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;
        return Scaffold(
          key: const Key('admin-shell'),
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Text(
                  'RelaxMet · Firebase অ্যাডমিন',
                  style: TextStyle(fontSize: 10, color: AdminColors.muted),
                ),
              ],
            ),
            actions: [
              if (constraints.maxWidth >= 560)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(
                    child: Text(
                      session.roles.map((role) => role.name).join(', '),
                      style: const TextStyle(
                        color: AdminColors.cyan,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              IconButton(
                key: const Key('admin-logout'),
                tooltip: 'Sign out',
                onPressed: session.signOut,
                icon: const Icon(Icons.logout_rounded),
              ),
              const SizedBox(width: 8),
            ],
          ),
          drawer: desktop
              ? null
              : Drawer(
                  key: const Key('admin-navigation-drawer'),
                  backgroundColor: AdminColors.navy,
                  child: SafeArea(
                    child: _NavigationPanel(
                      sections: sections,
                      customIds: customIds,
                      selectedId: _selectedId,
                      onSelected: (id) {
                        Navigator.of(context).pop();
                        setState(() => _selectedId = id);
                      },
                    ),
                  ),
                ),
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AdminColors.midnight,
                  AdminColors.navy,
                  Color(0xFF111B38),
                ],
              ),
            ),
            child: Row(
              children: [
                if (desktop)
                  SizedBox(
                    width: 270,
                    child: Material(
                      color: AdminColors.navy,
                      child: _NavigationPanel(
                        sections: sections,
                        customIds: customIds,
                        selectedId: _selectedId,
                        onSelected: (id) => setState(() => _selectedId = id),
                      ),
                    ),
                  ),
                Expanded(child: SafeArea(top: false, child: body)),
              ],
            ),
          ),
        );
      },
    );
  }

  List<String> _customSectionIds(AdminSession session) {
    final roles = session.roles;
    final canOperateAppointments =
        roles.contains(AdminRole.superAdmin) ||
        roles.contains(AdminRole.supportAdmin);
    final canOperateDoctors =
        roles.contains(AdminRole.superAdmin) ||
        roles.contains(AdminRole.professionalVerifier) ||
        roles.contains(AdminRole.contentAdmin);
    final canPublishDoctorApp =
        roles.contains(AdminRole.superAdmin) ||
        roles.contains(AdminRole.contentAdmin);
    return [
      if (roles.contains(AdminRole.superAdmin) ||
          roles.contains(AdminRole.contentAdmin))
        'content-studio',
      if (canOperateAppointments) 'appointments-board',
      if (canOperateDoctors) 'doctors-board',
      if (canPublishDoctorApp) 'doctor-app-publishing',
      if (roles.contains(AdminRole.superAdmin)) 'ai-companion-settings',
    ];
  }
}

class _NavigationPanel extends StatelessWidget {
  const _NavigationPanel({
    required this.sections,
    required this.customIds,
    required this.selectedId,
    required this.onSelected,
  });

  final List<ContentSchema> sections;
  final List<String> customIds;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AdminSession>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Row(
            children: [
              RelaxMetMark(size: 38),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'RelaxMet Admin',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Text(
            session.account?.email ?? session.account?.uid ?? '',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AdminColors.muted, fontSize: 11),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              _NavigationItem(
                id: 'dashboard',
                title: 'Dashboard',
                icon: Icons.dashboard_outlined,
                selected: selectedId == 'dashboard',
                onSelected: onSelected,
              ),
              for (final id in customIds)
                _NavigationItem(
                  id: id,
                  title: switch (id) {
                    'content-studio' => 'Content Studio',
                    'appointments-board' => 'Appointments board',
                    'doctor-app-publishing' => 'Doctor App Publishing',
                    'ai-companion-settings' => 'AI Companion Settings',
                    _ => 'Doctors',
                  },
                  icon: switch (id) {
                    'content-studio' => Icons.auto_awesome_mosaic_outlined,
                    'appointments-board' => Icons.event_note_outlined,
                    'doctor-app-publishing' => Icons.system_update_alt_rounded,
                    'ai-companion-settings' => Icons.smart_toy_outlined,
                    _ => Icons.medical_services_outlined,
                  },
                  selected: selectedId == id,
                  onSelected: onSelected,
                ),
              ...sections.map(
                (section) => _NavigationItem(
                  id: section.id,
                  title: section.title,
                  icon: section.icon,
                  selected: selectedId == section.id,
                  onSelected: onSelected,
                ),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Backend security rules remain authoritative. UI role checks are supplemental.',
            style: TextStyle(
              color: AdminColors.muted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.id,
    required this.title,
    required this.icon,
    required this.selected,
    required this.onSelected,
  });

  final String id;
  final String title;
  final IconData icon;
  final bool selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: ListTile(
        key: Key('admin-nav-$id'),
        selected: selected,
        selectedTileColor: AdminColors.cyan.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        dense: true,
        leading: Icon(
          icon,
          size: 20,
          color: selected ? AdminColors.cyan : AdminColors.muted,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: selected ? AdminColors.cyan : AdminColors.ink,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        onTap: () => onSelected(id),
      ),
    );
  }
}
