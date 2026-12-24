import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/audio_catalog.dart';
import '../data/audio_controller.dart';
import '../data/remote_content.dart';
import '../widgets/app_ui.dart';
import '../widgets/audio_art.dart';
import '../widgets/remote_content_status.dart';
import 'audio_player_screen.dart';
import 'series_detail_screen.dart';

typedef _AudioLibrarySnapshot = ({
  String? currentId,
  bool isPlaying,
  bool isLoading,
  String? notice,
  String favorites,
  String recents,
  String tracks,
});

class AudioScreen extends StatefulWidget {
  const AudioScreen({super.key, this.initialCategory});

  final AudioCategory? initialCategory;

  @override
  State<AudioScreen> createState() => _AudioScreenState();
}

class _AudioScreenState extends State<AudioScreen> {
  final _search = TextEditingController();
  AudioCategory? _category;
  String _query = '';
  bool _openingPlayer = false;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openPlayer() async {
    if (_openingPlayer || !mounted) return;
    _openingPlayer = true;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AudioPlayerScreen()),
      );
    } finally {
      _openingPlayer = false;
    }
  }

  Future<void> _select(AudioTrack track, AudioController controller) async {
    if (controller.isLoading) return;
    final started = await controller.select(track);
    if (!mounted) return;
    if (started) {
      _openPlayer();
    } else if (controller.notice != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(controller.notice!)));
      controller.clearNotice();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Position and duration ticks only affect the player and mini player.
    final snapshot = context.select<AudioController, _AudioLibrarySnapshot>(
      (audio) => (
        currentId: audio.current?.id,
        isPlaying: audio.isPlaying,
        isLoading: audio.isLoading,
        notice: audio.notice,
        favorites: audio.favorites.join(','),
        recents: audio.recentTracks.map((track) => track.id).join(','),
        tracks: audio.tracks
            .map((track) => '${track.id}:${track.titleEn}:${track.audioUrl}')
            .join(','),
      ),
    );
    final controller = context.read<AudioController>();
    final bengali = context.select<AppState, bool>(
      (state) => state.language == 'bn',
    );
    final tracks = controller.tracks.where((track) {
      final matchesCategory = _category == null || track.category == _category;
      final haystack =
          '${track.titleBn} ${track.titleEn} ${track.descriptionBn} ${track.descriptionEn}'
              .toLowerCase();
      final matchesQuery =
          _query.isEmpty || haystack.contains(_query.toLowerCase());
      return matchesCategory && matchesQuery;
    }).toList();
    final featured = controller.featuredTrack(
      remoteContentOrNull(context)?.content.settings.featuredAudioId,
    );
    final browsingAll = _category == null && _query.isEmpty;
    final series =
        remoteContentOrNull(context)?.content.audioSeries ??
        const <RemoteAudioSeries>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('অডিও লাইব্রেরি', 'Audio library')),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            key: const Key('audio-scroll-view'),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              const RemoteContentStatus(),
              TextField(
                key: const Key('audio-search'),
                controller: _search,
                onChanged: (value) => setState(() => _query = value.trim()),
                decoration: InputDecoration(
                  hintText: context.tr('খুঁজুন...', 'Search audio or topics'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          key: const Key('audio-clear-search'),
                          tooltip: context.tr(
                            'অনুসন্ধান মুছুন',
                            'Clear search',
                          ),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 94,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _CategoryTile(
                      label: context.tr('সব', 'All'),
                      icon: Icons.apps_rounded,
                      color: AppColors.cyan,
                      selected: _category == null,
                      onTap: () => setState(() => _category = null),
                    ),
                    for (final category in AudioCategory.values)
                      _CategoryTile(
                        label: categoryLabel(category, bengali),
                        icon: categoryIcon(category),
                        color: categoryGradient(category).last,
                        selected: _category == category,
                        onTap: () => setState(() => _category = category),
                      ),
                  ],
                ),
              ),
              if (snapshot.notice != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _NoticeBanner(
                    message: snapshot.notice!,
                    onClose: controller.clearNotice,
                  ),
                ),
              if (browsingAll && featured != null) ...[
                const SizedBox(height: 12),
                SectionHeading(
                  title: context.tr('আপনার জন্য', 'Featured for you'),
                ),
                const SizedBox(height: 10),
                _FeaturedCard(
                  track: featured,
                  bengali: bengali,
                  onTap: () => _select(featured, controller),
                ),
                const SizedBox(height: 24),
              ] else
                const SizedBox(height: 16),
              if (browsingAll && series.isNotEmpty) ...[
                SectionHeading(
                  title: context.tr('সিরিজ', 'Series'),
                  actionLabel: '${series.length}',
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 168,
                  child: ListView.separated(
                    key: const Key('audio-series-list'),
                    scrollDirection: Axis.horizontal,
                    itemCount: series.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final item = series[index];
                      return _SeriesCard(
                        series: item,
                        bengali: bengali,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SeriesDetailScreen(series: item),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
              ],
              SectionHeading(
                title: context.tr('জনপ্রিয় অডিও', 'Popular audio'),
                actionLabel: tracks.length == 1 ? '1' : '${tracks.length}',
              ),              const SizedBox(height: 10),
              if (tracks.isEmpty)
                _EmptyResult(query: _query)
              else
                ...tracks.map(
                  (track) => Padding(
                    padding: const EdgeInsets.only(bottom: 11),
                    child: _TrackTile(
                      track: track,
                      controller: controller,
                      bengali: bengali,
                      onTap: () => _select(track, controller),
                      onOpenPlayer: _openPlayer,
                    ),
                  ),
                ),
              if (controller.recentTracks.isNotEmpty) ...[
                const SizedBox(height: 16),
                SectionHeading(
                  title: context.tr('সাম্প্রতিক', 'Recently played'),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final track in controller.recentTracks)
                      ActionChip(
                        avatar: const Icon(Icons.history_rounded, size: 16),
                        label: Text(track.title(bengali)),
                        onPressed: () => _select(track, controller),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              GlassPanel(
                padding: const EdgeInsets.all(17),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.graphic_eq_rounded,
                      color: AppColors.lavender,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.tr(
                          'প্রকাশিত ট্র্যাকের পাশাপাশি লোকাল ডেমো ambient সাউন্ডস্কেপ দেখানো হচ্ছে। প্রতিটি ডেমো স্পষ্টভাবে চিহ্নিত।',
                          'Published tracks appear alongside local demo ambient soundscapes. Every demo is explicitly labelled.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 76,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: 0.28),
                      color.withValues(alpha: 0.1),
                    ],
                  )
                : null,
            color: selected ? null : AppColors.card.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(
              color: selected
                  ? color.withValues(alpha: 0.85)
                  : AppColors.line.withValues(alpha: 0.75),
              width: selected ? 1.3 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.14),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Column(
            children: [
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withValues(alpha: 0.9), color],
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: Colors.white, size: 21),
              ),
              const Spacer(),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.ink : AppColors.muted,
                  fontSize: 9.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.track,
    required this.bengali,
    required this.onTap,
  });

  final AudioTrack track;
  final bool bengali;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(25),
        child: Ink(
          height: 168,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            image: const DecorationImage(
              image: AssetImage('assets/images/night_lake.jpg'),
              fit: BoxFit.cover,
            ),
            border: Border.all(color: Colors.white24),
            boxShadow: [
              BoxShadow(
                color: AppColors.lavender.withValues(alpha: 0.16),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xE60A1933), Color(0x550A1933)],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        track.title(bengali),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(color: Colors.white, fontSize: 21),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        track.description(bengali),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        '${categoryLabel(track.category, bengali)} · ${durationLabel(track.duration)}',
                        style: const TextStyle(
                          color: AppColors.cyan,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF8AF0F4), AppColors.cyan],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.cyan.withValues(alpha: 0.3),
                        blurRadius: 18,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: AppColors.midnight,
                    size: 30,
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

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    required this.track,
    required this.controller,
    required this.bengali,
    required this.onTap,
    required this.onOpenPlayer,
  });

  final AudioTrack track;
  final AudioController controller;
  final bool bengali;
  final VoidCallback onTap;
  final VoidCallback onOpenPlayer;

  @override
  Widget build(BuildContext context) {
    final isCurrent = controller.current?.id == track.id;
    final isPlaying = isCurrent && controller.isPlaying;
    return Material(
      color: isCurrent
          ? AppColors.cyan.withValues(alpha: 0.1)
          : AppColors.card.withValues(alpha: 0.9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(21),
        side: BorderSide(
          color: isCurrent
              ? AppColors.cyan.withValues(alpha: 0.42)
              : AppColors.line.withValues(alpha: 0.72),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('audio-track-${track.id}'),
        onTap: isCurrent ? onOpenPlayer : onTap,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            children: [
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Image.asset(
                      'assets/images/night_lake.jpg',
                      width: 57,
                      height: 57,
                      cacheWidth: 192,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.all(4),
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: AppColors.midnight,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      categoryIcon(track.category),
                      color: AppColors.cyan,
                      size: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title(bengali),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontSize: 13.5),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${categoryLabel(track.category, bengali)} · ${durationLabel(track.duration)}${track.demo ? ' · ${context.tr('ডেমো', 'Demo')}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: controller.isFavorite(track)
                    ? context.tr('পছন্দ থেকে সরান', 'Remove favourite')
                    : context.tr('পছন্দে যোগ করুন', 'Add to favourites'),
                onPressed: () => controller.toggleFavorite(track),
                icon: Icon(
                  controller.isFavorite(track)
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: controller.isFavorite(track)
                      ? AppColors.coral
                      : AppColors.muted,
                  size: 20,
                ),
              ),
              IconButton(
                key: Key('audio-play-${track.id}'),
                tooltip: isPlaying
                    ? context.tr('বিরতি', 'Pause')
                    : context.tr('চালান', 'Play'),
                onPressed: controller.isLoading
                    ? null
                    : () {
                        if (isCurrent) {
                          controller.togglePlayback();
                        } else {
                          onTap();
                        }
                      },
                icon: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF8AF0F4), AppColors.cyan],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.cyan.withValues(alpha: 0.2),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: isCurrent && controller.isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.midnight,
                          ),
                        )
                      : Icon(
                          isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: AppColors.midnight,
                          size: 21,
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

class _EmptyResult extends StatelessWidget {
  const _EmptyResult({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.all(26),
      child: Column(
        children: [
          const Icon(
            Icons.search_off_rounded,
            color: AppColors.muted,
            size: 34,
          ),
          const SizedBox(height: 10),
          Text(
            context.tr('কিছু পাওয়া যায়নি', 'No audio found'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            query.isEmpty
                ? context.tr(
                    'এই বিভাগে এখনো অডিও নেই।',
                    'No audio in this category yet.',
                  )
                : context.tr(
                    'অন্য শব্দ দিয়ে খুঁজে দেখুন।',
                    'Try searching with different words.',
                  ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.amber),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12.5, height: 1.45),
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _SeriesCard extends StatelessWidget {
  const _SeriesCard({
    required this.series,
    required this.bengali,
    required this.onTap,
  });

  final RemoteAudioSeries series;
  final bool bengali;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final premiumCount = series.premiumOnly;
    return SizedBox(
      width: 210,
      child: GlassPanel(
        padding: const EdgeInsets.all(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(
                        colors: categoryGradient(series.category),
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Icon(
                      categoryIcon(series.category),
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const Spacer(),
                  if (premiumCount)
                    const Icon(
                      Icons.workspace_premium_rounded,
                      size: 18,
                      color: AppColors.lavender,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                bengali ? series.titleBn : series.titleEn,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const Spacer(),
              Text(
                '${series.episodeCount} ${bengali ? 'পর্ব' : 'episodes'}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
