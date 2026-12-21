import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/audio_controller.dart';
import '../screens/audio_player_screen.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final track = controller.current;
    if (track == null) return const SizedBox.shrink();

    final bengali = context.watch<AppState>().language == 'bn';
    final total = controller.duration > Duration.zero
        ? controller.duration
        : track.duration;
    final progress = total.inMilliseconds == 0
        ? 0.0
        : (controller.position.inMilliseconds / total.inMilliseconds).clamp(
            0.0,
            1.0,
          );

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 5, 14, 7),
      child: Material(
        key: const Key('mini-player'),
        color: AppColors.cardBright,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(19),
          side: const BorderSide(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const AudioPlayerScreen()),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: progress, minHeight: 2),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 7, 7, 7),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/images/night_lake.jpg',
                        width: 42,
                        height: 42,
                        cacheWidth: 128,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title(bengali),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            (controller.isLoading
                                    ? (bengali ? 'লোড হচ্ছে' : 'Loading')
                                    : controller.isPlaying
                                    ? (bengali ? 'চলছে' : 'Playing')
                                    : (bengali ? 'বিরতিতে' : 'Paused')) +
                                (track.demo
                                    ? (bengali ? ' · ডেমো' : ' · demo')
                                    : ''),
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
                      key: const Key('mini-player-toggle'),
                      tooltip: controller.isPlaying
                          ? (bengali ? 'বিরতি' : 'Pause')
                          : (bengali ? 'চালান' : 'Play'),
                      onPressed: controller.isLoading
                          ? null
                          : controller.togglePlayback,
                      icon: controller.isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: AppColors.cyan,
                              ),
                            )
                          : Icon(
                              controller.isPlaying
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_fill_rounded,
                              color: AppColors.cyan,
                              size: 34,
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
