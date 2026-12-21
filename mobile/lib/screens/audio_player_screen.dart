import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/audio_catalog.dart';
import '../data/audio_controller.dart';
import '../widgets/audio_art.dart';

class AudioPlayerScreen extends StatelessWidget {
  const AudioPlayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final bengali = context.watch<AppState>().language == 'bn';
    final track = controller.current;

    if (track == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text(
            context.tr('কোনো অডিও নির্বাচন করা হয়নি', 'No audio selected'),
          ),
        ),
      );
    }

    final gradient = categoryGradient(track.category);
    final total = controller.duration > Duration.zero
        ? controller.duration
        : track.duration;
    final maxMs = total.inMilliseconds;
    final positionMs = controller.position.inMilliseconds.clamp(0, maxMs);

    return Scaffold(
      key: const Key('audio-player-screen'),
      backgroundColor: AppColors.midnight,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              gradient.first.withValues(alpha: 0.5),
              AppColors.midnight,
              AppColors.navy,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          key: const Key('player-close'),
                          tooltip: context.tr(
                            'প্লেয়ার বন্ধ করুন',
                            'Close player',
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Colors.white,
                            size: 29,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          context.tr('এখন চলছে', 'Now playing'),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          key: const Key('player-favorite'),
                          tooltip: controller.isFavorite(track)
                              ? context.tr(
                                  'পছন্দ থেকে সরান',
                                  'Remove favourite',
                                )
                              : context.tr(
                                  'পছন্দে যোগ করুন',
                                  'Add to favourites',
                                ),
                          onPressed: () => controller.toggleFavorite(track),
                          icon: Icon(
                            controller.isFavorite(track)
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: controller.isFavorite(track)
                                ? AppColors.coral
                                : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(26, 8, 26, 24),
                      child: Column(
                        children: [
                          Container(
                            width: double.infinity,
                            height: 290,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(32),
                              border: Border.all(color: Colors.white24),
                              boxShadow: [
                                BoxShadow(
                                  color: gradient.last.withValues(alpha: 0.24),
                                  blurRadius: 42,
                                  offset: const Offset(0, 18),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(32),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.asset(
                                    'assets/images/night_lake.jpg',
                                    fit: BoxFit.cover,
                                  ),
                                  const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Color(0x66051020),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 18,
                                    bottom: 16,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black26,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white24,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            categoryIcon(track.category),
                                            color: AppColors.cyan,
                                            size: 15,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            categoryLabel(
                                              track.category,
                                              bengali,
                                            ),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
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
                          const SizedBox(height: 26),
                          Text(
                            track.title(bengali),
                            key: const Key('player-title'),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(color: Colors.white, fontSize: 25),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            track.demo
                                ? 'MONER BONDHU ORIGINAL · DEMO'
                                : context.tr(
                                    'প্রকাশিত অডিও',
                                    'PUBLISHED AUDIO',
                                  ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.cyan,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            track.description(bengali),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.muted,
                              height: 1.5,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 18),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: AppColors.cyan,
                              inactiveTrackColor: AppColors.line,
                              thumbColor: Colors.white,
                              overlayColor: AppColors.cyan.withValues(
                                alpha: 0.16,
                              ),
                              trackHeight: 4,
                            ),
                            child: Slider(
                              key: const Key('player-slider'),
                              min: 0,
                              max: maxMs <= 0 ? 1 : maxMs.toDouble(),
                              value: positionMs.toDouble(),
                              onChanged: controller.isLoading
                                  ? null
                                  : (value) => controller.seek(
                                      Duration(milliseconds: value.round()),
                                    ),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                durationLabel(
                                  Duration(milliseconds: positionMs),
                                ),
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 11.5,
                                ),
                              ),
                              Text(
                                durationLabel(total),
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: context.tr(
                                  '১৫ সেকেন্ড পেছনে',
                                  'Back 15 seconds',
                                ),
                                onPressed: controller.isLoading
                                    ? null
                                    : () => controller.skip(
                                        const Duration(seconds: -15),
                                      ),
                                icon: const Icon(
                                  Icons.replay_10_rounded,
                                  color: Colors.white,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(width: 20),
                              Material(
                                color: Colors.transparent,
                                shape: const CircleBorder(),
                                clipBehavior: Clip.antiAlias,
                                elevation: 12,
                                shadowColor: AppColors.cyan.withValues(
                                  alpha: 0.28,
                                ),
                                child: Ink(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        AppColors.cyan,
                                        AppColors.lavender,
                                      ],
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: InkWell(
                                    key: const Key('player-toggle'),
                                    customBorder: const CircleBorder(),
                                    onTap: controller.isLoading
                                        ? null
                                        : controller.togglePlayback,
                                    child: SizedBox(
                                      width: 80,
                                      height: 80,
                                      child: Center(
                                        child: controller.isLoading
                                            ? const SizedBox(
                                                width: 30,
                                                height: 30,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 3,
                                                      color: AppColors.midnight,
                                                    ),
                                              )
                                            : Icon(
                                                controller.isPlaying
                                                    ? Icons.pause_rounded
                                                    : Icons.play_arrow_rounded,
                                                color: AppColors.midnight,
                                                size: 41,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 20),
                              IconButton(
                                tooltip: context.tr(
                                  '১৫ সেকেন্ড সামনে',
                                  'Forward 15 seconds',
                                ),
                                onPressed: controller.isLoading
                                    ? null
                                    : () => controller.skip(
                                        const Duration(seconds: 15),
                                      ),
                                icon: const Icon(
                                  Icons.forward_10_rounded,
                                  color: Colors.white,
                                  size: 32,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 26),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.card.withValues(alpha: 0.76),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.science_outlined,
                                  color: AppColors.muted,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    track.demo
                                        ? context.tr(
                                            'ডেমো ambient অডিও · লাইসেন্সকৃত স্পিচ নয়',
                                            'Demo ambient audio · not licensed speech',
                                          )
                                        : context.tr(
                                            'প্রকাশিত অডিও কনটেন্ট',
                                            'Published audio content',
                                          ),
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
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
        ),
      ),
    );
  }
}
