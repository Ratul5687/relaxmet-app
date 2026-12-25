import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/remote_content_controller.dart';

RemoteContentController? remoteContentOrNull(BuildContext context) {
  try {
    return context.watch<RemoteContentController>();
  } on ProviderNotFoundException {
    return null;
  }
}

class RemoteContentStatus extends StatelessWidget {
  const RemoteContentStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final remote = remoteContentOrNull(context);
    if (remote == null || !remote.enabled) return const SizedBox.shrink();
    final hasError = remote.error != null;
    if (!hasError && !remote.isLoading && !remote.isUsingCachedContent) {
      return const SizedBox.shrink();
    }
    final accent = hasError ? const Color(0xFF8C3F49) : AppColors.tealDark;
    final tint = hasError ? AppColors.roseSoft : AppColors.tealSoft;
    return Container(
      key: const Key('remote-content-status'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (remote.isLoading) ...[
            const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 10),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                hasError
                    ? Icons.cloud_off_outlined
                    : remote.isUsingCachedContent
                    ? Icons.offline_bolt_outlined
                    : Icons.sync_rounded,
                size: 19,
                color: accent,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  hasError
                      ? context.tr(
                          'অনলাইন কনটেন্ট হালনাগাদ করা যায়নি। সংরক্ষিত ও লোকাল কনটেন্ট এখনো ব্যবহার করা যাবে।',
                          'Online content could not be updated. Cached and local content are still available.',
                        )
                      : remote.isLoading
                      ? context.tr(
                          'অনলাইন কনটেন্ট হালনাগাদ হচ্ছে। লোকাল কনটেন্ট ব্যবহার করতে পারেন।',
                          'Updating online content. Local content remains available.',
                        )
                      : context.tr(
                          'ক্যাশে থাকা পাবলিক কনটেন্ট দেখানো হচ্ছে। সংযোগ ফিরলে হালনাগাদ হবে।',
                          'Showing cached public content. It will update when connectivity returns.',
                        ),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.ink, height: 1.45),
                ),
              ),
              if (hasError) ...[
                const SizedBox(width: 6),
                TextButton(
                  onPressed: remote.retry,
                  child: Text(context.tr('আবার', 'Retry')),
                ),
              ],
            ],
          ),
          if (remote.lastUpdatedAt case final updatedAt?) ...[
            const SizedBox(height: 5),
            Text(
              context.tr(
                'শেষ হালনাগাদ: ${shortDate(updatedAt, true)} ${clockTime(updatedAt)}',
                'Updated: ${shortDate(updatedAt, false)} ${clockTime(updatedAt)}',
              ),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 9.5),
            ),
          ],
        ],
      ),
    );
  }
}
