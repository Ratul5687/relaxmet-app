import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../widgets/app_ui.dart';
import '../widgets/brand.dart';

class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF7F8FF), Color(0xFFE8F0FF), Color(0xFFE0F6F3)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(child: BrandName()),
                    const SizedBox(height: 44),
                    Text(
                      context.tr('ভাষা নির্বাচন করুন', 'Choose your language'),
                      key: const Key('language-title'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(color: AppColors.lightInk),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr(
                        'আপনি কোন ভাষায় ব্যবহার করতে চান?',
                        'Which language would you like to use?',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF61718C),
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 32),
                    _LanguageCard(
                      title: 'বাংলা',
                      subtitle: 'বাংলায় ব্যবহার করুন',
                      selected: state.language == 'bn',
                      bengali: true,
                      onTap: () => state.setLanguage('bn'),
                    ),
                    const SizedBox(height: 14),
                    _LanguageCard(
                      title: 'English',
                      subtitle: 'Continue in English',
                      selected: state.language == 'en',
                      bengali: false,
                      onTap: () => state.setLanguage('en'),
                    ),
                    const SizedBox(height: 30),
                    GradientButton(
                      key: const Key('language-continue'),
                      onPressed: () =>
                          state.setLanguage(state.language, markSelected: true),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(context.tr('চলুন শুরু করি', 'Continue')),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward_rounded, size: 19),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.shield_outlined,
                          size: 16,
                          color: Color(0xFF61718C),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            context.tr(
                              'আপনার মূল ডেটা এই ডিভাইসেই থাকে',
                              'Your core data stays on this device',
                            ),
                            style: const TextStyle(
                              color: Color(0xFF61718C),
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.bengali,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final bool bengali;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFE1FAF8) : const Color(0xCCFFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: selected ? AppColors.cyanDark : const Color(0xFFDCE5F3),
          width: selected ? 1.8 : 1,
        ),
      ),
      child: InkWell(
        key: Key('language-${bengali ? 'bn' : 'en'}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              if (bengali)
                Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(
                    color: Color(0xFF007A5E),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Container(
                      width: 21,
                      height: 21,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF42A41),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                )
              else
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.lavender.withValues(alpha: 0.13),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.language_rounded,
                    color: AppColors.lightInk,
                    size: 26,
                  ),
                ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(color: AppColors.lightInk, fontSize: 19),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFF61718C),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle : Icons.circle_outlined,
                color: selected ? AppColors.cyanDark : const Color(0xFFCBD5E5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
