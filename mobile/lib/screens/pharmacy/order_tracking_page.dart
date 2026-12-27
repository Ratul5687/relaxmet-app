import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../data/pharmacy_controller.dart';
import 'pharmacy_ui.dart';

class OrderTrackingPage extends StatelessWidget {
  const OrderTrackingPage({super.key, required this.order});

  final PharmacyOrder order;

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final catalogue = context.watch<PharmacyController>();
    final steps = <(String, String, bool)>[
      (
        context.tr('অর্ডার সংরক্ষিত', 'Order Placed'),
        pharmacyDate(order.placedAt, bengali),
        true,
      ),
      (
        context.tr('ফার্মেসি নিশ্চিতকরণ', 'Processing'),
        context.tr(
          'ফার্মেসি সংযুক্ত হলে নিশ্চিত হবে',
          'Confirmed once a pharmacy is connected',
        ),
        false,
      ),
      (
        context.tr('ডেলিভারির পথে', 'Out for Delivery'),
        context.tr('এখনো শুরু হয়নি', 'Not started yet'),
        false,
      ),
      (
        context.tr('ডেলিভারি সম্পন্ন', 'Delivered'),
        context.tr('এখনো শুরু হয়নি', 'Not started yet'),
        false,
      ),
    ];

    return Scaffold(
      backgroundColor: PharmacyColors.background,
      appBar: AppBar(
        backgroundColor: PharmacyColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: PharmacyColors.ink,
        automaticallyImplyLeading: false,
        title: Text(
          context.tr('অর্ডার ট্র্যাকিং', 'Order Tracking'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        key: const Key('pharmacy-tracking-page'),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 22),
            decoration: BoxDecoration(
              color: PharmacyColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: PharmacyColors.line),
            ),
            child: Column(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: PharmacyColors.green.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: PharmacyColors.green.withValues(alpha: 0.5),
                    ),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: PharmacyColors.green,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr(
                    'অর্ডার এই ডিভাইসে সংরক্ষিত হয়েছে',
                    'Order saved on this device',
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: PharmacyColors.ink,
                  ),
                ),
                const SizedBox(height: 5),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Text(
                    context.tr(
                      'কোনো পেমেন্ট নেওয়া হয়নি এবং কোনো ফার্মেসিতে পাঠানো হয়নি।',
                      'No payment was taken and nothing was sent to a pharmacy.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.5,
                      color: PharmacyColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: PharmacyColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: PharmacyColors.line),
            ),
            child: Column(
              children: [
                for (var index = 0; index < steps.length; index++)
                  _TimelineRow(
                    title: steps[index].$1,
                    subtitle: steps[index].$2,
                    done: steps[index].$3,
                    isLast: index == steps.length - 1,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: PharmacyColors.surfaceAlt,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('অর্ডার আইডি', 'Order ID'),
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: PharmacyColors.faint,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            order.id,
                            key: const Key('pharmacy-order-code'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: PharmacyColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          context.tr('সর্বমোট', 'Total Amount'),
                          style: const TextStyle(
                            fontSize: 9.5,
                            color: PharmacyColors.faint,
                          ),
                        ),
                        const SizedBox(height: 3),
                        PriceTag(amount: order.total, fontSize: 14),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 20, color: PharmacyColors.line),
                for (final line in order.lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            catalogue.medicineById(line.medicineId)?.name(
                                  bengali,
                                ) ??
                                line.medicineId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: PharmacyColors.muted,
                            ),
                          ),
                        ),
                        Text(
                          '× ${line.quantity}',
                          style: const TextStyle(
                            fontSize: 9.5,
                            color: PharmacyColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                    'ঔষধের আইডি সংরক্ষিত থাকে; অ্যাপে পুনরায় প্রকাশিত হলে নাম দেখা যাবে।',
                    'Medicine IDs are stored; names resolve again once the item is republished.',
                  ),
                  style: const TextStyle(
                    fontSize: 8.5,
                    height: 1.5,
                    color: PharmacyColors.faint,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              key: const Key('pharmacy-back-home'),
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              style: FilledButton.styleFrom(
                backgroundColor: PharmacyColors.blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              icon: const Icon(Icons.home_outlined, size: 18),
              label: Text(context.tr('হোমে ফিরে যান', 'Back to Home')),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.title,
    required this.subtitle,
    required this.done,
    required this.isLast,
  });

  final String title;
  final String subtitle;
  final bool done;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = done ? PharmacyColors.green : PharmacyColors.faint;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done
                    ? PharmacyColors.green.withValues(alpha: 0.18)
                    : PharmacyColors.surfaceAlt,
                border: Border.all(color: color, width: 1.4),
              ),
              child: done
                  ? const Icon(
                      Icons.check_rounded,
                      size: 10,
                      color: PharmacyColors.green,
                    )
                  : null,
            ),
            if (!isLast)
              Container(
                width: 1.4,
                height: 34,
                color: PharmacyColors.line,
              ),
          ],
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: done ? PharmacyColors.ink : PharmacyColors.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 9,
                    height: 1.4,
                    color: PharmacyColors.faint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
