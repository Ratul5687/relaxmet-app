import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/audio_catalog.dart';
import '../data/audio_controller.dart';
import '../data/wellness_catalog.dart';
import '../data/wellness_controller.dart';
import '../widgets/remote_content_status.dart';
import 'audio_player_screen.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  Future<void> _openTrack(
    BuildContext context,
    AudioController audio,
    AudioTrack track,
  ) async {
    final started = await audio.select(track);
    if (!context.mounted) return;
    if (!started) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              audio.notice ??
                  context.trRead(
                    'এই ট্র্যাকটি চালু করা যায়নি।',
                    'This track could not be played.',
                  ),
            ),
          ),
        );
      return;
    }
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AudioPlayerScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.read<AudioController>();
    final savedAudioSignature = context.select<AudioController, String>(
      (controller) =>
          '${controller.favorites.join(',')}|${controller.tracks.map((track) => track.id).join(',')}',
    );
    final wellness = context.watch<WellnessController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final favouriteIds = savedAudioSignature.split('|').first.split(',');
    final favourites = audio.tracks
        .where((track) => favouriteIds.contains(track.id))
        .toList();
    final sessions = wellness.records.take(5).toList();

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('সংরক্ষিত', 'Saved'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const RemoteContentStatus(),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.surface, AppColors.surfaceAlt],
              ),
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.line),
              boxShadow: AppShadows.soft,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.bookmark_rounded,
                  size: 20,
                  color: AppColors.teal,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.tr(
                      'আপনার পছন্দের অডিও ও সম্পন্ন অনুশীলন এখানে দেখা যাবে। সব তথ্য শুধু এই ডিভাইসে সংরক্ষিত।',
                      'Your favourite audio and completed practices appear here. Everything stays on this device.',
                    ),
                    style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _SectionHeader(
            title: context.tr('পছন্দের অডিও', 'Favourite audio'),
            count: favourites.length,
          ),
          const SizedBox(height: 10),
          if (favourites.isEmpty)
            _EmptyCard(
              key: const Key('saved-empty-audio'),
              icon: Icons.headphones_outlined,
              text: context.tr(
                'এখনো কোনো অডিও পছন্দ করা হয়নি। অডিও ট্যাবে বুকমার্ক চাপলে এখানে জমা হবে।',
                'No favourite audio yet. Tap the bookmark in the Audio tab and it will appear here.',
              ),
            )
          else
            for (final track in favourites)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _AudioTile(
                  key: Key('saved-audio-${track.id}'),
                  track: track,
                  bengali: bengali,
                  onTap: () => _openTrack(context, audio, track),
                ),
              ),
          const SizedBox(height: 22),
          _SectionHeader(
            title: context.tr('সাম্প্রতিক অনুশীলন', 'Recent practices'),
            count: wellness.totalSessions,
          ),
          const SizedBox(height: 10),
          if (sessions.isEmpty)
            _EmptyCard(
              key: const Key('saved-empty-wellness'),
              icon: Icons.air_rounded,
              text: context.tr(
                'এখনো কোনো শ্বাস-ব্যায়াম সম্পন্ন হয়নি। শ্বাস ও শিথিলতা স্ক্রিন থেকে শুরু করুন।',
                'No breathing practice completed yet. Start from the Breathing & calm screen.',
              ),
            )
          else
            for (final record in sessions)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _WellnessTile(
                  record: record,
                  bengali: bengali,
                  activity: wellness.activityById(record.activityId),
                ),
              ),
          const SizedBox(height: 18),
          Text(
            context.tr(
              'সংরক্ষিত তালিকা থেকে কিছু মুছতে চাইলে সংশ্লিষ্ট স্ক্রিনের মেনু ব্যবহার করুন।',
              'To remove saved items, use the menu on the matching screen.',
            ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        Text(
          '$count',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.muted,
          ),
        ),
      ],
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AppColors.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioTile extends StatelessWidget {
  const _AudioTile({
    super.key,
    required this.track,
    required this.bengali,
    required this.onTap,
  });

  final AudioTrack track;
  final bool bengali;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  'assets/images/night_lake.jpg',
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title(bengali),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${categoryLabel(track.category, bengali)} · '
                      '${durationLabel(track.duration)}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.play_circle_outline_rounded,
                size: 24,
                color: AppColors.teal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WellnessTile extends StatelessWidget {
  const _WellnessTile({
    required this.record,
    required this.bengali,
    required this.activity,
  });

  final WellnessRecord record;
  final bool bengali;
  final WellnessActivity? activity;

  @override
  Widget build(BuildContext context) {
    final activity = this.activity;
    if (activity == null) return const SizedBox.shrink();
    final minutes = (record.seconds / 60).ceil();
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.mintSoft,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                activity.kind == WellnessKind.breathing
                    ? Icons.air_rounded
                    : Icons.spa_rounded,
                size: 20,
                color: AppColors.tealDark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activity.title(bengali),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${shortDate(record.completedAt, bengali)} · '
                    '${clockTime(record.completedAt)}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              context.tr('$minutes মিনিট', '$minutes min'),
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.tealDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
