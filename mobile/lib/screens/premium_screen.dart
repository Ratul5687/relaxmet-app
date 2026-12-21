import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/remote_content.dart';
import '../widgets/app_ui.dart';
import '../widgets/remote_content_status.dart';

class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key});

  static const _features = [
    (
      'প্রিমিয়াম অডিও',
      'Premium audio',
      'লাইসেন্সপ্রাপ্ত গাইড ও ঘুমের অডিও।',
      'Licensed guides and sleep audio.',
      'লাইসেন্সের অপেক্ষায়',
      'Awaiting licence',
    ),
    (
      'বিস্তারিত মুড ইনসাইট',
      'Deeper mood insights',
      'সাপ্তাহিক প্রবণতা ও ব্যক্তিগত সারসংক্ষেপ।',
      'Weekly trends and personal summaries.',
      'পরিকল্পিত',
      'Planned',
    ),
    (
      'অ্যাপয়েন্টমেন্ট অগ্রাধিকার',
      'Appointment priority',
      'যাচাইকৃত চিকিৎসকের তালিকা চালু হলে প্রযোজ্য।',
      'Applies once verified doctors are listed.',
      'তালিকার অপেক্ষায়',
      'Awaiting directory',
    ),
    (
      'বিজ্ঞাপনমুক্ত',
      'Ad-free',
      'অ্যাপে কোনো বিজ্ঞাপন নেই, প্রিমিয়ামেও থাকবে না।',
      'The app has no ads, and premium will not add any.',
      'সবসময়',
      'Always',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final remote = remoteContentOrNull(context);
    final plans = remote?.content.premiumPlans ?? const <RemotePremiumPlan>[];
    return Scaffold(
      key: const Key('premium-screen'),
      appBar: AppBar(title: Text(context.tr('প্রিমিয়াম', 'Premium'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const RemoteContentStatus(),
              GlassPanel(
                padding: const EdgeInsets.all(25),
                radius: 29,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF251D4D),
                    Color(0xFF554384),
                    Color(0xFF173B5C),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.white.withValues(alpha: 0.2),
                                Colors.white.withValues(alpha: 0.08),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.lavender.withValues(
                                  alpha: 0.2,
                                ),
                                blurRadius: 24,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.workspace_premium_rounded,
                            color: AppColors.amber,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: StatusPill(
                              label: context.tr(
                                'এখনো চালু নয়',
                                'Not yet available',
                              ),
                              icon: Icons.schedule_rounded,
                              color: AppColors.lavender,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text(
                      context.tr('প্রিমিয়াম সদস্যপদ', 'Premium membership'),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr(
                        'পেমেন্ট প্রদানকারী অনুমোদিত না হওয়া পর্যন্ত কোনো সাবস্ক্রিপশন চালু বা চার্জ হবে না।',
                        'No subscription activates and nothing is charged until a payment provider is approved.',
                      ),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),
              SectionHeading(
                title: context.tr('যা থাকবে', 'What it will include'),
              ),
              const SizedBox(height: 12),
              for (final feature in _features)
                Padding(
                  padding: const EdgeInsets.only(bottom: 11),
                  child: GlassPanel(
                    padding: const EdgeInsets.all(17),
                    radius: 21,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.cyan.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: AppColors.cyan.withValues(alpha: 0.14),
                            ),
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 20,
                            color: AppColors.cyan,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bengali ? feature.$1 : feature.$2,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                bengali ? feature.$3 : feature.$4,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  height: 1.5,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: StatusPill(
                                  label: bengali ? feature.$5 : feature.$6,
                                  color: AppColors.lavender,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 15),
              GlassPanel(
                key: const Key('premium-plans'),
                padding: const EdgeInsets.all(19),
                radius: 25,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeading(title: context.tr('পরিকল্পনা', 'Plans')),
                    const SizedBox(height: 14),
                    if (remote?.enabled == true)
                      if (plans.isEmpty)
                        Text(
                          context.tr(
                            'এখন কোনো সক্রিয় পরিকল্পনা প্রকাশিত নেই।',
                            'No active plans are published right now.',
                          ),
                          style: Theme.of(context).textTheme.bodyMedium,
                        )
                      else
                        for (final plan in plans)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 11),
                            child: _RemotePlanCard(
                              plan: plan,
                              bengali: bengali,
                            ),
                          )
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _PlanCard(
                              icon: Icons.calendar_month_outlined,
                              title: context.tr('মাসিক', 'Monthly'),
                              note: context.tr(
                                'মূল্য নির্ধারিত হয়নি',
                                'Price not set',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _PlanCard(
                              icon: Icons.event_repeat_outlined,
                              title: context.tr('বার্ষিক', 'Yearly'),
                              note: context.tr(
                                'মূল্য নির্ধারিত হয়নি',
                                'Price not set',
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('premium-subscribe'),
                  onPressed: null,
                  child: Text(
                    context.tr(
                      'পেমেন্ট সেবা সংযুক্ত হয়নি',
                      'Payment service is not connected',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 13),
              Text(
                context.tr(
                  'মূল্য, রিফান্ড নীতি ও শর্তাবলি অনুমোদনের পর প্রকাশ করা হবে। এখন কোনো পরিকল্পনা কেনা যাবে না।',
                  'Pricing, refund policy, and terms will be published after approval. No plan can be purchased now.',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(height: 1.55),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RemotePlanCard extends StatelessWidget {
  const _RemotePlanCard({required this.plan, required this.bengali});

  final RemotePremiumPlan plan;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final interval = plan.interval == RemotePlanInterval.monthly
        ? context.tr('মাসিক', 'Monthly')
        : context.tr('বার্ষিক', 'Yearly');
    return Container(
      key: Key('premium-plan-${plan.id}'),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppColors.navySoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lavender.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.title(bengali),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              StatusPill(label: interval, color: AppColors.lavender),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formatMinorUnits(plan.priceCents, plan.currency),
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: AppColors.cyan, fontSize: 23),
          ),
          if (plan.description(bengali).isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              plan.description(bengali),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          for (final feature in plan.features(bengali))
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 16,
                    color: AppColors.cyan,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      feature,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.ink),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.icon,
    required this.title,
    required this.note,
  });

  final IconData icon;
  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.lightCard, Colors.white],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lavender.withValues(alpha: 0.38)),
        boxShadow: [
          BoxShadow(
            color: AppColors.lavender.withValues(alpha: 0.1),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.lavender.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: AppColors.lightInk),
          ),
          const SizedBox(height: 15),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.lightInk,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            note,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: AppColors.lightInk.withValues(alpha: 0.66),
            ),
          ),
        ],
      ),
    );
  }
}
