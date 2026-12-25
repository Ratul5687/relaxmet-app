import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../widgets/account_tiles.dart';
import '../widgets/app_ui.dart';
import '../widgets/brand.dart';
import 'edit_profile_screen.dart';
import 'faq_screen.dart';
import 'premium_screen.dart';
import 'saved_screen.dart';
import 'settings_screen.dart';

Future<void> _signOut(BuildContext context, AppState state) async {
  try {
    await state.logout();
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.trRead(
            'লগ আউট করা যায়নি। আবার চেষ্টা করুন।',
            'Could not sign out. Please try again.',
          ),
        ),
      ),
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.onOpenSaved});

  final VoidCallback? onOpenSaved;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('প্রোফাইল', 'Profile')),
        actions: [
          IconButton(
            key: const Key('sign-out'),
            tooltip: context.tr('লগ আউট', 'Sign out'),
            onPressed: state.busy ? null : () => _signOut(context, state),
            icon: const Icon(Icons.logout_rounded),
          ),
          IconButton(
            key: const Key('profile-settings'),
            tooltip: context.tr('সেটিংস', 'Settings'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        key: const Key('profile-scroll-view'),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _ProfileHeader(state: state),
          if (state.isGuest) ...[
            const SizedBox(height: 16),
            _GuestAccountCard(state: state),
          ],
          SectionLabel(context.tr('অ্যাকাউন্ট', 'Account')),
          AccountActionTile(
            key: const Key('profile-edit-tile'),
            icon: Icons.edit_outlined,
            title: context.tr('প্রোফাইল সম্পাদনা', 'Edit profile'),
            subtitle: context.tr(
              'আপনার নাম পরিবর্তন করুন',
              'Change your display name',
            ),
            onTap: state.isGuest
                ? () => showLocalOnlyNotice(
                    context,
                    context.trRead(
                      'অতিথি প্রোফাইলে নাম সংরক্ষণ করা যায় না। প্রথমে অ্যাকাউন্ট তৈরি করুন।',
                      'Guest profiles cannot store a name. Create an account first.',
                    ),
                  )
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const EditProfileScreen(),
                    ),
                  ),
          ),
          const SizedBox(height: 10),
          AccountActionTile(
            key: const Key('profile-saved-tile'),
            icon: Icons.bookmark_border_rounded,
            title: context.tr('সংরক্ষিত কনটেন্ট', 'Saved content'),
            subtitle: context.tr(
              'সংরক্ষিত অডিও ও অনুশীলন',
              'Saved audio and exercises',
            ),
            onTap: () {
              if (onOpenSaved != null) {
                onOpenSaved!();
              } else {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const SavedScreen()),
                );
              }
            },
          ),
          const SizedBox(height: 10),
          AccountActionTile(
            key: const Key('profile-premium-tile'),
            icon: Icons.workspace_premium_outlined,
            title: context.tr('প্রিমিয়াম সদস্যপদ', 'Premium membership'),
            subtitle: context.tr(
              'পেমেন্ট এখনো কনফিগার করা হয়নি',
              'Payments are not configured yet',
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.softFill,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.line),
              ),
              child: Text(
                context.tr('নিষ্ক্রিয়', 'Inactive'),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted,
                ),
              ),
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PremiumScreen()),
            ),
          ),
          SectionLabel(context.tr('পছন্দ', 'Preferences')),
          AccountActionTile(
            key: const Key('profile-language-tile'),
            icon: Icons.translate_rounded,
            title: context.tr('ভাষা', 'Language'),
            subtitle: state.language == 'bn' ? 'বাংলা' : 'English',
            onTap: () =>
                state.setLanguage(state.language == 'bn' ? 'en' : 'bn'),
          ),
          const SizedBox(height: 10),
          AccountActionTile(
            key: const Key('profile-settings-tile'),
            icon: Icons.tune_rounded,
            title: context.tr('সেটিংস', 'Settings'),
            subtitle: context.tr(
              'নোটিফিকেশন, গোপনীয়তা ও ডেটা',
              'Notifications, privacy, and data',
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
          const SizedBox(height: 10),
          AccountActionTile(
            key: const Key('profile-faq-tile'),
            icon: Icons.help_outline_rounded,
            title: context.tr('সাধারণ প্রশ্ন', 'Frequently asked questions'),
            subtitle: context.tr(
              'প্রকাশিত সহায়তা ও উত্তর',
              'Published help and answers',
            ),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const FaqScreen())),
          ),
          const SizedBox(height: 26),
          const Center(child: BrandMark(size: 34)),
          const SizedBox(height: 10),
          Text(
            context.tr(
              'RelaxMet · সংস্করণ ০.১ (উন্নয়নাধীন)',
              'RelaxMet · Version 0.1 (in development)',
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialAvatar(name: state.displayName, size: 72),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.displayName,
                      key: const Key('profile-name'),
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(color: AppColors.ink),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      state.email ?? context.tr('অতিথি সেশন', 'Guest session'),
                      key: const Key('profile-email'),
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HeaderChip(
                icon: Icons.smartphone_rounded,
                label: context.tr('ডিভাইস অ্যাকাউন্ট', 'Device account'),
              ),
              _HeaderChip(
                icon: Icons.cloud_off_rounded,
                label: context.tr('ক্লাউড সিঙ্ক নেই', 'No cloud sync'),
              ),
              if (state.createdAt != null)
                _HeaderChip(
                  icon: Icons.event_outlined,
                  label:
                      context.tr('যুক্ত হয়েছেন ', 'Joined ') +
                      shortDate(state.createdAt!, state.language == 'bn'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.tealDark),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestAccountCard extends StatelessWidget {
  const _GuestAccountCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.amberSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.info_outline_rounded,
                    size: 19,
                    color: Color(0xFF8A6420),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr('অতিথি মোড', 'Guest mode'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              context.tr(
                'আপনার অগ্রগতি এই ডিভাইসে থাকে, কিন্তু অ্যাকাউন্ট ছাড়া প্রোফাইল সংরক্ষণ করা যায় না।',
                'Your progress stays on this device, but a profile cannot be saved without an account.',
              ),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('guest-create-account'),
                onPressed: state.busy ? null : () => _signOut(context, state),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(
                  context.tr('অ্যাকাউন্ট তৈরি করুন', 'Create an account'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
