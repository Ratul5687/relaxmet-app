import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/audio_controller.dart';
import '../data/remote_content.dart';
import '../widgets/app_ui.dart';
import '../widgets/remote_content_status.dart';
import 'audio_screen.dart';
import 'companion_screen.dart';
import 'doctors_screen.dart';
import 'faq_screen.dart';
import 'mood_screen.dart';
import 'pharmacy_screen.dart';
import 'premium_screen.dart';
import 'wellness_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    this.onOpenMood,
    this.onOpenAudio,
    this.onOpenProfile,
  });

  final VoidCallback? onOpenMood;
  final VoidCallback? onOpenAudio;
  final VoidCallback? onOpenProfile;

  void _openMood(BuildContext context) {
    if (onOpenMood != null) {
      onOpenMood!();
    } else {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const MoodScreen()));
    }
  }

  void _openAudio(BuildContext context) {
    if (onOpenAudio != null) {
      onOpenAudio!();
    } else {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const AudioScreen()));
    }
  }

  void _openBannerRoute(BuildContext context, String? route) {
    switch (route) {
      case '/audio':
        _openAudio(context);
      case '/wellness':
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const WellnessScreen()));
      case '/doctors':
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const DoctorsScreen()));
      case '/premium':
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const PremiumScreen()));
      case '/faqs':
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const FaqScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final audio = context.watch<AudioController>();
    final remote = remoteContentOrNull(context);
    final compact = MediaQuery.sizeOf(context).width < 360;
    final featured = audio.featuredTrack(
      remote?.content.settings.featuredAudioId,
    );
    final bengali = state.language == 'bn';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              key: const Key('home-scroll-view'),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
              children: [
                const RemoteContentStatus(),
                if (remote != null)
                  for (final banner in remote.content.banners)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _HomeBanner(
                        banner: banner,
                        bengali: state.language == 'bn',
                        onTap: () =>
                            _openBannerRoute(context, banner.actionRoute),
                      ),
                    ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('শুভ সকাল, ', 'Good morning, ') +
                                state.displayName,
                            key: const Key('home-greeting'),
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontSize: 24),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            context.tr(
                              'আজ মন কেমন? নিজের জন্য একটু সময় নিন।',
                              'How do you feel? Make a little time for yourself.',
                            ),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('ভাষা বদলান', 'Change language'),
                      onPressed: () => state.setLanguage(
                        state.language == 'bn' ? 'en' : 'bn',
                      ),
                      icon: const Icon(Icons.translate_rounded, size: 20),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: InkResponse(
                        key: const Key('home-profile-button'),
                        onTap: onOpenProfile,
                        radius: 26,
                        child: Center(
                          child: Semantics(
                            button: true,
                            label: context.tr('প্রোফাইল খুলুন', 'Open profile'),
                            child: InitialAvatar(
                              name: state.displayName,
                              size: 44,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                GlassPanel(
                  key: const Key('home-companion-card'),
                  padding: EdgeInsets.zero,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF293BA5), Color(0xFF7150C7)],
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CompanionScreen(),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: SizedBox(
                      height: 190,
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                compact ? 16 : 20,
                                compact ? 12 : 18,
                                4,
                                compact ? 12 : 18,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    context.tr(
                                      'মনের কথা\nবলতে চান?',
                                      'Want to talk\nit out?',
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontSize: compact ? 18 : 22,
                                        ),
                                  ),
                                  SizedBox(height: compact ? 5 : 8),
                                  Text(
                                    context.tr(
                                      'অফলাইন সহায়ক · ব্যক্তিগত চ্যাট',
                                      'Offline guide · private chat',
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                  SizedBox(height: compact ? 7 : 13),
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: compact ? 8 : 13,
                                      vertical: compact ? 7 : 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(30),
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            context.tr(
                                              'চ্যাট করুন',
                                              'Chat now',
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: compact ? 10.5 : 11.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Icon(
                                            Icons.arrow_forward_rounded,
                                            color: Colors.white,
                                            size: compact ? 13 : 15,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 4,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Image.asset(
                                'assets/images/companion_robot.jpg',
                                height: 176,
                                cacheWidth: 512,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SectionHeading(title: context.tr('আজকের মুড', 'Today’s mood')),
                const SizedBox(height: 8),
                GlassPanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      _MoodShortcut(
                        emoji: '😊',
                        label: context.tr('ভালো', 'Good'),
                        onTap: () => _openMood(context),
                      ),
                      _MoodShortcut(
                        emoji: '😌',
                        label: context.tr('শান্ত', 'Calm'),
                        onTap: () => _openMood(context),
                      ),
                      _MoodShortcut(
                        emoji: '😔',
                        label: context.tr('ক্লান্ত', 'Low'),
                        onTap: () => _openMood(context),
                      ),
                      _MoodShortcut(
                        emoji: '😟',
                        label: context.tr('উদ্বিগ্ন', 'Anxious'),
                        onTap: () => _openMood(context),
                      ),
                      _MoodShortcut(
                        emoji: '😣',
                        label: context.tr('খারাপ', 'Rough'),
                        onTap: () => _openMood(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SectionHeading(
                  title: context.tr('আপনার জন্য', 'For you'),
                  actionLabel: context.tr('সব দেখুন', 'See all'),
                  onAction: () => _openAudio(context),
                ),
                const SizedBox(height: 8),
                if (featured != null)
                  GlassPanel(
                    padding: const EdgeInsets.all(12),
                    onTap: () => _openAudio(context),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(17),
                          child: Image.asset(
                            'assets/images/night_lake.jpg',
                            width: 70,
                            height: 70,
                            cacheWidth: 256,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                featured.title(bengali),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                featured.description(bengali) +
                                    (featured.demo
                                        ? context.tr(' · ডেমো', ' · demo')
                                        : ''),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const Key('home-featured-play'),
                          tooltip: context.tr('অডিও চালান', 'Play audio'),
                          onPressed: () => audio.select(featured),
                          icon: const Icon(Icons.play_arrow_rounded),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.cyan,
                            foregroundColor: AppColors.midnight,
                            minimumSize: const Size(46, 46),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                SectionHeading(
                  title: context.tr(
                    'আজকের ছোট পদক্ষেপ',
                    'Your next small step',
                  ),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: compact ? 1.2 : 1.45,
                  children: [
                    _ServiceCard(
                      key: const Key('home-wellness-card'),
                      icon: Icons.air_rounded,
                      color: AppColors.cyan,
                      title: context.tr('শ্বাস ও শিথিলতা', 'Breathing & calm'),
                      subtitle: context.tr(
                        '২ মিনিটের অনুশীলন',
                        '2-minute practice',
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const WellnessScreen(),
                        ),
                      ),
                    ),
                    _ServiceCard(
                      key: const Key('home-doctors-tile'),
                      icon: Icons.medical_services_outlined,
                      color: AppColors.lavender,
                      title: context.tr('চিকিৎসক', 'Doctors'),
                      subtitle: context.tr('শুধু যাচাইকৃত', 'Verified only'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const DoctorsScreen(),
                        ),
                      ),
                    ),
                    _ServiceCard(
                      key: const Key('home-pharmacy-tile'),
                      icon: Icons.local_pharmacy_outlined,
                      color: const Color(0xFF8AF0D0),
                      title: context.tr('ফার্মেসি', 'Pharmacy'),
                      subtitle: context.tr(
                        'ডেমো কার্ট ও অর্ডার',
                        'Demo cart & orders',
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PharmacyScreen(),
                        ),
                      ),
                    ),
                    _ServiceCard(
                      icon: Icons.headphones_rounded,
                      color: AppColors.amber,
                      title: context.tr('অডিও লাইব্রেরি', 'Audio library'),
                      subtitle: context.tr('শান্ত ও মনোযোগ', 'Calm & focus'),
                      onTap: () => _openAudio(context),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                GlassPanel(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppColors.cyan.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.cyan,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(
                                'লোকাল সেশন সক্রিয়',
                                'Local workspace active',
                              ),
                              key: const Key('home-session-status'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              state.isGuest
                                  ? context.tr(
                                      'আপনি অতিথি হিসেবে আছেন। এই ডিভাইসে একটি অ্যাকাউন্ট তৈরি করে পরবর্তীতে ফিরতে পারেন।',
                                      'You are browsing as a guest. Create a device account next time to return to your profile.',
                                    )
                                  : context.tr(
                                      'আপনার অ্যাকাউন্ট এই ডিভাইসে সংরক্ষিত আছে। ক্লাউড সিঙ্ক সক্রিয় নয়।',
                                      'Your account is stored on this device. Cloud sync is not connected.',
                                    ),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (state.email != null) ...[
                              const SizedBox(height: 7),
                              Text(
                                state.email!,
                                style: const TextStyle(
                                  color: AppColors.cyan,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeBanner extends StatelessWidget {
  const _HomeBanner({
    required this.banner,
    required this.bengali,
    required this.onTap,
  });

  final RemoteBanner banner;
  final bool bengali;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final imageUrl = banner.imageUrl;
    return GlassPanel(
      key: Key('home-banner-${banner.id}'),
      padding: const EdgeInsets.all(16),
      gradient: const LinearGradient(
        colors: [AppColors.navySoft, AppColors.cardBright],
      ),
      onTap: banner.actionRoute == null ? null : onTap,
      child: Row(
        children: [
          if (imageUrl != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                imageUrl,
                width: 66,
                height: 66,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox(
                  width: 66,
                  height: 66,
                  child: Icon(Icons.campaign_outlined, color: AppColors.cyan),
                ),
              ),
            ),
            const SizedBox(width: 13),
          ] else ...[
            const Icon(
              Icons.campaign_outlined,
              color: AppColors.cyan,
              size: 28,
            ),
            const SizedBox(width: 13),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  banner.title(bengali),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (banner.body(bengali).isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    banner.body(bengali),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          if (banner.actionRoute != null)
            const Icon(
              Icons.arrow_forward_rounded,
              size: 18,
              color: AppColors.cyan,
            ),
        ],
      ),
    );
  }
}

class _MoodShortcut extends StatelessWidget {
  const _MoodShortcut({
    required this.emoji,
    required this.label,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.045),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 25)),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted, fontSize: 9.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.all(14),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          color.withValues(alpha: 0.1),
          AppColors.card.withValues(alpha: 0.92),
        ],
      ),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: 0.24),
                      color.withValues(alpha: 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: color.withValues(alpha: 0.18)),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const Spacer(),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: AppColors.muted,
                size: 12,
              ),
            ],
          ),
          const Spacer(),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.muted, fontSize: 9.5),
          ),
        ],
      ),
    );
  }
}
