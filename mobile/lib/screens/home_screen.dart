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
    final bengali = state.language == 'bn';
    final featured = audio.featuredTrack(
      remote?.content.settings.featuredAudioId,
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              key: const Key('home-scroll-view'),
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 128),
              children: [
                const RemoteContentStatus(),
                if (remote != null)
                  for (final banner in remote.content.banners)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _HomeBanner(
                        banner: banner,
                        bengali: bengali,
                        onTap: () =>
                            _openBannerRoute(context, banner.actionRoute),
                      ),
                    ),
                Center(
                  child: Text(
                    'Relaxmet',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                      color: AppColors.faint,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('শুভ সকাল, ', 'Good morning, ') +
                                state.displayName,
                            key: const Key('home-greeting'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.headlineLarge
                                ?.copyWith(
                                  fontSize: 26,
                                  letterSpacing: -0.6,
                                  height: 1.26,
                                ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            context.tr(
                              'আজকে নিজের জন্য একটু সময় নিন।',
                              'Make a little time for yourself today.',
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.45,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _StreakChip(
                      label: context.tr('০ দিন', '0 days'),
                    ),
                    const SizedBox(width: 8),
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
                const SizedBox(height: 16),
                Text(
                  context.tr('আজ কেমন আছেন?', 'How do you feel today?'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: _MoodPill(
                        emoji: '😊',
                        label: context.tr('ভালো', 'Good'),
                        background: AppColors.amberSoft,
                        foreground: const Color(0xFF8A6420),
                        onTap: () => _openMood(context),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _MoodPill(
                        emoji: '😌',
                        label: context.tr('শান্ত', 'Calm'),
                        background: AppColors.mintSoft,
                        foreground: const Color(0xFF2C6B57),
                        onTap: () => _openMood(context),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _MoodPill(
                        emoji: '😔',
                        label: context.tr('ক্লান্ত', 'Tired'),
                        background: AppColors.lavenderSoft,
                        foreground: const Color(0xFF5A4A8E),
                        onTap: () => _openMood(context),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _MoodPill(
                        emoji: '😟',
                        label: context.tr('উদ্বিগ্ন', 'Anxious'),
                        background: AppColors.peachSoft,
                        foreground: const Color(0xFF8A5628),
                        onTap: () => _openMood(context),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _MoodPill(
                        emoji: '😣',
                        label: context.tr('খারাপ', 'Rough'),
                        background: AppColors.roseSoft,
                        foreground: const Color(0xFF8C3F49),
                        onTap: () => _openMood(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (featured != null)
                  _FeaturedAudioCard(
                    title: featured.title(bengali),
                    subtitle: featured.description(bengali),
                    minutes: featured.duration.inMinutes,
                    demo: featured.demo,
                    onOpen: () => _openAudio(context),
                    onPlay: () => audio.select(featured),
                  ),
                const SizedBox(height: 14),
                GlassPanel(
                  key: const Key('home-companion-card'),
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CompanionScreen(),
                    ),
                  ),
                  child: Row(
                    children: [
                      const SoftIconBadge(
                        icon: Icons.auto_awesome_rounded,
                        color: AppColors.lavender,
                        background: AppColors.lavenderSoft,
                        size: 40,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.tr(
                                'মনের কথা বলতে চান?',
                                'Want to talk it out?',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                height: 1.35,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.tr(
                                'AI সঙ্গী · ব্যক্তিগত চ্যাট',
                                'AI companion · private chat',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                height: 1.4,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppColors.tealSoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: AppColors.tealDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SectionHeading(
                  title: context.tr('আজকের পদক্ষেপ', 'Today’s small steps'),
                ),
                const SizedBox(height: 10),
                Stack(
                  children: [
                    Positioned(
                      left: 5,
                      top: 12,
                      bottom: 12,
                      child: IgnorePointer(
                        child: CustomPaint(
                          size: const Size(6, 1),
                          painter: _DottedLinePainter(),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 20),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _ActivityCard(
                                  key: const Key('home-wellness-card'),
                                  icon: Icons.air_rounded,
                                  title: context.tr('শ্বাস', 'Breathing'),
                                  subtitle: context.tr(
                                    '২ মিনিটের অনুশীলন',
                                    '2-minute practice',
                                  ),
                                  background: AppColors.mintSoft,
                                  accent: const Color(0xFF2C6B57),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const WellnessScreen(),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _ActivityCard(
                                  key: const Key('home-doctors-tile'),
                                  icon: Icons.medical_services_rounded,
                                  title: context.tr('চিকিৎসক', 'Doctors'),
                                  subtitle: context.tr(
                                    'শুধু যাচাইকৃত',
                                    'Verified only',
                                  ),
                                  background: AppColors.lavenderSoft,
                                  accent: const Color(0xFF5A4A8E),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const DoctorsScreen(),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _ActivityCard(
                                  key: const Key('home-pharmacy-tile'),
                                  icon: Icons.medication_rounded,
                                  title: context.tr('ফার্মেসি', 'Pharmacy'),
                                  subtitle: context.tr(
                                    'ডেমো কার্ট ও অর্ডার',
                                    'Demo cart & orders',
                                  ),
                                  background: AppColors.peachSoft,
                                  accent: const Color(0xFF8A5628),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const PharmacyScreen(),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _ActivityCard(
                                  icon: Icons.headphones_rounded,
                                  title: context.tr('অডিও', 'Audio'),
                                  subtitle: context.tr(
                                    'শান্ত ও মনোযোগ',
                                    'Calm & focus',
                                  ),
                                  background: AppColors.amberSoft,
                                  accent: const Color(0xFF8A6420),
                                  onTap: () => _openAudio(context),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                GlassPanel(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.softFill,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.muted,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 13),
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
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontSize: 14),
                            ),
                            const SizedBox(height: 5),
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
                              const SizedBox(height: 6),
                              Text(
                                state.email!,
                                style: const TextStyle(
                                  color: AppColors.tealDark,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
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

class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            size: 14,
            color: Color(0xFFE08A3C),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoodPill extends StatelessWidget {
  const _MoodPill({
    required this.emoji,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 38,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(19),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(19),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 13)),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeaturedAudioCard extends StatelessWidget {
  const _FeaturedAudioCard({
    required this.title,
    required this.subtitle,
    required this.minutes,
    required this.demo,
    required this.onOpen,
    required this.onPlay,
  });

  final String title;
  final String subtitle;
  final int minutes;
  final bool demo;
  final VoidCallback onOpen;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final minuteUnit = context.tr('মি', 'min');
    final durationLabel = minutes > 0 ? '$minutes $minuteUnit' : '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 144,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFDF3E3), Color(0xFFEFF2EA)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.line),
          ),
          child: InkWell(
            onTap: onOpen,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ShaderMask(
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Colors.transparent, Colors.white],
                      stops: [0.32, 0.72],
                    ).createShader(rect),
                    blendMode: BlendMode.dstIn,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Image.asset(
                        'assets/images/night_lake.jpg',
                        height: 144,
                        width: 260,
                        cacheWidth: 620,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 34,
                  top: 20,
                  child: Icon(
                    Icons.nightlight_round,
                    size: 20,
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 96, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.35,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Expanded(
                        child: Text(
                          subtitle + (demo ? context.tr(' · ডেমো', ' · demo') : ''),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            height: 1.5,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              context.tr('শান্ত ও বিশ্রাম', 'Calm & rest'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                height: 1.3,
                                color: AppColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (durationLabel.isNotEmpty) ...[
                            const SizedBox(width: 5),
                            Text(
                              '· $durationLabel',
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 10,
                                height: 1.3,
                                color: AppColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 14,
                  bottom: 14,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: AppColors.teal,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x332F8B7A),
                          blurRadius: 14,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: IconButton(
                      key: const Key('home-featured-play'),
                      tooltip: context.tr('অডিও চালান', 'Play audio'),
                      onPressed: onPlay,
                      icon: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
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

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.background,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color background;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Material(
        color: background,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 92,
            padding: const EdgeInsets.fromLTRB(11, 12, 11, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SoftIconBadge(
                  icon: icon,
                  color: accent,
                  background: Colors.white.withValues(alpha: 0.8),
                  size: 32,
                  iconSize: 17,
                ),
                const Spacer(),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    height: 1.35,
                    color: accent.withValues(alpha: 0.95),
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

class _DottedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFE0D3BE);
    const gap = 10.0;
    const radius = 1.8;
    var y = 4.0;
    while (y < size.height) {
      canvas.drawCircle(Offset(size.width / 2, y), radius, paint);
      y += gap;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
      padding: const EdgeInsets.all(14),
      onTap: banner.actionRoute == null ? null : onTap,
      child: Row(
        children: [
          if (imageUrl != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                imageUrl,
                width: 60,
                height: 60,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox(
                  width: 60,
                  height: 60,
                  child: Icon(
                    Icons.campaign_outlined,
                    color: AppColors.teal,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ] else ...[
            const SoftIconBadge(
              icon: Icons.campaign_outlined,
              color: AppColors.tealDark,
              background: AppColors.tealSoft,
              size: 40,
            ),
            const SizedBox(width: 12),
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
                  const SizedBox(height: 3),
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
              color: AppColors.tealDark,
            ),
        ],
      ),
    );
  }
}
