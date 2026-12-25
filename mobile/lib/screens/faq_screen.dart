import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../widgets/app_ui.dart';
import '../widgets/remote_content_status.dart';

class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final remote = remoteContentOrNull(context);
    final faqs = remote?.content.faqs ?? const [];
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    return Scaffold(
      key: const Key('faq-screen'),
      appBar: AppBar(
        title: Text(context.tr('সাধারণ প্রশ্ন', 'Frequently asked questions')),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const RemoteContentStatus(),
              if (faqs.isEmpty)
                GlassPanel(
                  key: const Key('faq-empty'),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Container(
                        width: 62,
                        height: 62,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.tealSoft,
                          borderRadius: BorderRadius.circular(21),
                        ),
                        child: const Icon(
                          Icons.help_outline_rounded,
                          size: 32,
                          color: AppColors.tealDark,
                        ),
                      ),
                      const SizedBox(height: 13),
                      Text(
                        context.tr(
                          'এখনো কোনো প্রশ্নোত্তর প্রকাশিত হয়নি',
                          'No FAQs have been published yet',
                        ),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 7),
                      Text(
                        context.tr(
                          'প্রকাশিত সহায়তা কনটেন্ট এখানে দেখা যাবে।',
                          'Published support content will appear here.',
                        ),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                )
              else
                for (final faq in faqs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassPanel(
                      key: Key('faq-${faq.id}'),
                      padding: EdgeInsets.zero,
                      radius: 18,
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(
                          horizontal: 17,
                          vertical: 5,
                        ),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          17,
                          0,
                          17,
                          17,
                        ),
                        iconColor: AppColors.tealDark,
                        collapsedIconColor: AppColors.tealDark,
                        title: Text(
                          faq.question(bengali),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontSize: 13.5),
                        ),
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              faq.answer(bengali),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontSize: 12.5, height: 1.55),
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
    );
  }
}
