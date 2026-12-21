import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../widgets/app_ui.dart';
import '../widgets/brand.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  var _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next(AppState state) {
    if (_page == 2) {
      state.completeOnboarding();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final pages = [
      (
        'assets/images/onboarding_calm.jpg',
        context.tr(
          'তোমার মনের যত্ন\nশুরু হোক আজ থেকেই',
          'Your mind, your story',
        ),
        context.tr(
          'বাংলায় নিজের অনুভূতি প্রকাশ করুন—বিচার ছাড়াই, নিজের গতিতে।',
          'Express how you feel in Bengali—without judgment and at your own pace.',
        ),
        context.tr('বিচারহীন AI সহায়ক', 'A judgment-free companion'),
      ),
      (
        'assets/images/night_lake.jpg',
        context.tr('প্রতিদিন ছোট ছোট যত্ন', 'Small acts of care, every day'),
        context.tr(
          'শ্বাসের অনুশীলন, মুড চেক-ইন ও প্রশান্তির অডিওর মাধ্যমে নিজের সময় তৈরি করুন।',
          'Make space for yourself with breathing, mood check-ins, and calming audio.',
        ),
        context.tr(
          'মুড ট্র্যাকার ও প্রশান্তির অডিও',
          'Mood tracker and calm audio',
        ),
      ),
      (
        'assets/images/companion_robot.jpg',
        context.tr(
          'আপনার গোপনীয়তা, আপনার নিয়ন্ত্রণ',
          'Your privacy, your control',
        ),
        context.tr(
          'এই সংস্করণে অ্যাকাউন্ট ও মূল ডেটা ডিভাইসেই থাকে। ক্লাউড সংযোগ এখনো সক্রিয় নয়।',
          'This version keeps accounts and core data on your device. Cloud sync is not connected.',
        ),
        context.tr(
          'ব্যক্তিগত ও ডিভাইস-সুরক্ষিত',
          'Private and device-protected',
        ),
      ),
    ];

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF7F8FF), Color(0xFFE9F0FF), Color(0xFFE3F5F4)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 12, 0),
                child: Row(
                  children: [
                    const BrandName(compact: true),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => state.setLanguage(
                        state.language == 'bn' ? 'en' : 'bn',
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.cyanOnLight,
                      ),
                      icon: const Icon(Icons.translate_rounded, size: 19),
                      label: Text(state.language == 'bn' ? 'English' : 'বাংলা'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: pages.length,
                  onPageChanged: (value) => setState(() => _page = value),
                  itemBuilder: (context, index) {
                    final page = pages[index];
                    return _OnboardingPage(
                      image: page.$1,
                      title: page.$2,
                      body: page.$3,
                      feature: page.$4,
                      index: index,
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          pages.length,
                          (index) => AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: index == _page ? 28 : 7,
                            height: 7,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: index == _page
                                  ? AppColors.cyanDark
                                  : const Color(0xFFCAD6E6),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      GradientButton(
                        key: const Key('onboarding-next'),
                        onPressed: () => _next(state),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _page == 2
                                  ? context.tr('শুরু করুন', 'Get started')
                                  : context.tr('এগিয়ে যান', 'Continue'),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_rounded, size: 19),
                          ],
                        ),
                      ),
                      if (_page < 2)
                        TextButton(
                          onPressed: state.completeOnboarding,
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF61718C),
                          ),
                          child: Text(
                            context.tr('এড়িয়ে যান', 'Skip for now'),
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

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.image,
    required this.title,
    required this.body,
    required this.feature,
    required this.index,
  });

  final String image;
  final String title;
  final String body;
  final String feature;
  final int index;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              Text(
                title,
                key: Key('onboarding-title-$index'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: AppColors.lightInk, fontSize: 25),
              ),
              const SizedBox(height: 10),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF61718C),
                  fontSize: 13.5,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                height: 310,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(34),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.lavender.withValues(alpha: 0.22),
                      blurRadius: 34,
                      offset: const Offset(0, 16),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(34),
                  child: Image.asset(
                    image,
                    fit: BoxFit.cover,
                    alignment: index == 0
                        ? Alignment.topCenter
                        : Alignment.center,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.74),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFDCE5F3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.cyanDark,
                      size: 20,
                    ),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        feature,
                        style: const TextStyle(
                          color: AppColors.lightInk,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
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
    );
  }
}
