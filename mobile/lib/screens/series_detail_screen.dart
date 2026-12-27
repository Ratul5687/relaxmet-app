import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/ai_companion_service.dart';
import '../data/app_state.dart';
import '../data/audio_catalog.dart';
import '../data/audio_controller.dart';
import '../data/episode_playback_service.dart';
import '../data/remote_content.dart';
import '../widgets/app_ui.dart';
import '../widgets/audio_art.dart';
import '../widgets/remote_content_status.dart';
import 'audio_player_screen.dart';
import 'premium_screen.dart';

/// Episode list of one series with explicit free / premium states.
class SeriesDetailScreen extends StatefulWidget {
  const SeriesDetailScreen({super.key, required this.series});

  final RemoteAudioSeries series;

  @override
  State<SeriesDetailScreen> createState() => _SeriesDetailScreenState();
}

class _SeriesDetailScreenState extends State<SeriesDetailScreen> {
  final EpisodePlaybackService _playback = EpisodePlaybackService(
    baseUrl: AiCompanionService.workerBaseUrl,
  );
  String? _loadingEpisodeId;
  String? _notice;

  RemoteAudioSeries get _series => widget.series;

  Future<void> _openEpisode(RemoteAudioEpisode episode) async {
    if (_loadingEpisodeId != null) return;
    setState(() {
      _loadingEpisodeId = episode.id;
      _notice = null;
    });
    try {
      final url = await _resolveUrl(episode);
      if (!mounted) return;
      final controller = context.read<AudioController>();
      final track = AudioTrack(
        id: 'episode_${episode.id}',
        titleBn: episode.titleBn,
        titleEn: episode.titleEn,
        descriptionBn: episode.descriptionBn ?? '',
        descriptionEn: episode.descriptionEn ?? '',
        category: _series.category,
        duration: episode.duration,
        assetPath: '',
        audioUrl: url,
        // Entitlement was verified by the server before this URL was issued.
        premium: false,
        demo: false,
        seriesId: _series.id,
      );
      final started = await controller.select(track);
      if (!mounted) return;
      if (started) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AudioPlayerScreen()),
        );
      } else if (controller.notice != null) {
        setState(() => _notice = controller.notice);
        controller.clearNotice();
      }
    } on EpisodePlaybackFailure catch (error) {
      if (!mounted) return;
      if (error.needsSubscription) {
        await _showPremiumDialog();
      } else {
        setState(() => _notice = error.message);
      }
    } finally {
      if (mounted) setState(() => _loadingEpisodeId = null);
    }
  }

  Future<String> _resolveUrl(RemoteAudioEpisode episode) async {
    if (episode.isFree) {
      final url = episode.audioUrl;
      if (url == null || url.isEmpty) {
        throw const EpisodePlaybackFailure(
          'unavailable',
          'এই পর্বের অডিও এখনো যোগ করা হয়নি।',
        );
      }
      return url;
    }
    final playback = await _playback.resolve(episode.id);
    return playback.url;
  }

  Future<void> _showPremiumDialog() async {
    final bengali = context.read<AppState>().language == 'bn';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('প্রিমিয়াম পর্ব', 'Premium episode')),
        content: Text(
          context.tr(
            'এই পর্বটি প্রিমিয়াম সদস্যদের জন্য। সাবস্ক্রিপশন চালু হলে সব পর্ব আনলক হবে।',
            'This episode is for premium members. It unlocks with an active subscription.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.tr('পরে', 'Later')),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PremiumScreen()),
              );
            },
            child: Text(bengali ? 'প্ল্যান দেখুন' : 'See plans'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bengali = context.select<AppState, bool>(
      (state) => state.language == 'bn',
    );
    final audio = context.watch<AudioController>();
    final episodes =
        remoteContentOrNull(context)?.content.episodesOf(_series.id) ??
        const <RemoteAudioEpisode>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(bengali ? _series.titleBn : _series.titleEn),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              _SeriesHeader(series: _series, bengali: bengali),
              if (_notice != null) ...[
                const SizedBox(height: 12),
                GlassPanel(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: Color(0xFF8A6420),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _notice!,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SectionHeading(
                title: context.tr('পর্বসমূহ', 'Episodes'),
                actionLabel: '${episodes.length}',
              ),
              const SizedBox(height: 10),
              if (episodes.isEmpty)
                GlassPanel(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    context.tr(
                      'এই সিরিজে এখনো কোনো পর্ব প্রকাশিত হয়নি।',
                      'No episodes have been published for this series yet.',
                    ),
                  ),
                )
              else
                for (final episode in episodes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _EpisodeTile(
                      episode: episode,
                      bengali: bengali,
                      loading: _loadingEpisodeId == episode.id,
                      playing: audio.current?.id == 'episode_${episode.id}',
                      onTap: () => _openEpisode(episode),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeriesHeader extends StatelessWidget {
  const _SeriesHeader({required this.series, required this.bengali});

  final RemoteAudioSeries series;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final description = bengali ? series.descriptionBn : series.descriptionEn;
    return GlassPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: categoryGradient(series.category),
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Icon(categoryIcon(series.category), color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bengali ? series.titleBn : series.titleEn,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${series.episodeCount} ${bengali ? 'পর্ব' : 'episodes'}'
                      ' · ${_durationLabel(series.totalDuration)}',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (description != null && description.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(description, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }

  static String _durationLabel(Duration duration) {
    if (duration == Duration.zero) return '—';
    final minutes = duration.inMinutes;
    if (minutes < 60) return '$minutes min';
    return '${minutes ~/ 60}h ${minutes % 60}m';
  }
}

class _EpisodeTile extends StatelessWidget {
  const _EpisodeTile({
    required this.episode,
    required this.bengali,
    required this.loading,
    required this.playing,
    required this.onTap,
  });

  final RemoteAudioEpisode episode;
  final bool bengali;
  final bool loading;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final locked = episode.requiresSubscription;
    return GlassPanel(
      padding: const EdgeInsets.all(14),
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      episode.episodeNo.toString().padLeft(2, '0'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: playing ? AppColors.tealDark : AppColors.muted,
                      ),
                    ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bengali ? episode.titleBn : episode.titleEn,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _AccessBadge(free: episode.isFree),
                      const SizedBox(width: 8),
                      Text(
                        _minutes(episode.duration),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              locked
                  ? Icons.lock_rounded
                  : playing
                  ? Icons.graphic_eq_rounded
                  : Icons.play_circle_fill_rounded,
              color: locked ? AppColors.lavender : AppColors.teal,
            ),
          ],
        ),
      ),
    );
  }

  static String _minutes(Duration duration) {
    final minutes = duration.inMinutes;
    return minutes >= 60
        ? '${minutes ~/ 60}h ${minutes % 60}m'
        : '${minutes < 1 ? 1 : minutes} min';
  }
}

class _AccessBadge extends StatelessWidget {
  const _AccessBadge({required this.free});

  final bool free;

  @override
  Widget build(BuildContext context) {
    final accent = free ? AppColors.tealDark : const Color(0xFF5A4A8E);
    final fill = free ? AppColors.tealSoft : AppColors.lavenderSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            free ? Icons.play_arrow_rounded : Icons.workspace_premium_rounded,
            size: 13,
            color: accent,
          ),
          const SizedBox(width: 4),
          Text(
            free
                ? context.tr('ফ্রি', 'Free')
                : context.tr('প্রিমিয়াম', 'Premium'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
