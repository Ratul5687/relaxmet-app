import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/medicine_catalog.dart';
import '../data/pharmacy_controller.dart';
import '../widgets/app_ui.dart';

class PharmacyScreen extends StatelessWidget {
  const PharmacyScreen({super.key});

  Future<void> _confirmOrder(
    BuildContext context,
    PharmacyController controller,
    bool bengali,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          bengali ? 'ডেমো অর্ডার নিশ্চিত করবেন?' : 'Confirm demo order?',
        ),
        content: Text(
          bengali
              ? 'এই অর্ডারটি শুধু এই ডিভাইসে সংরক্ষিত হবে। কোনো ফার্মেসি, ডেলিভারি বা পেমেন্ট সংযুক্ত নেই; মূল্য বা স্টক যাচাই করা হয়নি।'
              : 'This order is stored only on this device. No pharmacy, delivery, or payment is connected; no price or stock has been checked.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(bengali ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('pharmacy-confirm-order'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(bengali ? 'সংরক্ষণ করুন' : 'Save demo order'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final order = await controller.placeOrder();
    if (order == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            bengali
                ? 'ডেমো অর্ডার সংরক্ষিত হয়েছে — কোনো ফার্মেসিতে পাঠানো হয়নি।'
                : 'Demo order saved — nothing was sent to a pharmacy.',
          ),
        ),
      );
  }

  Future<void> _confirmClearOrders(
    BuildContext context,
    PharmacyController controller,
    bool bengali,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(bengali ? 'অর্ডার ইতিহাস মুছবেন?' : 'Clear demo orders?'),
        content: Text(
          bengali
              ? 'এই ডিভাইসে সংরক্ষিত সব ডেমো অর্ডার মুছে যাবে।'
              : 'All demo orders stored on this device will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(bengali ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('pharmacy-clear-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(bengali ? 'মুছে ফেলুন' : 'Clear'),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.clearOrders();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';

    return Scaffold(
      key: const Key('pharmacy-screen'),
      appBar: AppBar(
        title: Text(context.tr('ফার্মেসি (ডেমো)', 'Pharmacy (demo)')),
        actions: [
          PopupMenuButton<String>(
            key: const Key('pharmacy-menu'),
            enabled: controller.hasOrders || !controller.cartEmpty,
            onSelected: (value) {
              if (value == 'orders') {
                _confirmClearOrders(context, controller, bengali);
              } else if (value == 'cart') {
                controller.clearCart();
              }
            },
            itemBuilder: (context) => [
              if (controller.hasOrders)
                PopupMenuItem(
                  value: 'orders',
                  child: Text(
                    context.trRead(
                      'অর্ডার ইতিহাস মুছুন',
                      'Clear order history',
                    ),
                  ),
                ),
              if (!controller.cartEmpty)
                PopupMenuItem(
                  value: 'cart',
                  child: Text(context.trRead('কার্ট খালি করুন', 'Empty cart')),
                ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: controller.isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    const _DemoBanner(),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
                        children: [
                          SectionHeading(
                            title: context.tr('ক্যাটালগ', 'Catalogue'),
                          ),
                          const SizedBox(height: 12),
                          for (final item in controller.catalog)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _MedicineCard(
                                item: item,
                                quantity: controller.quantityOf(item.id),
                                bengali: bengali,
                                onAdd: () => controller.increment(item.id),
                                onPlus: () => controller.increment(item.id),
                                onMinus: () => controller.decrement(item.id),
                              ),
                            ),
                          const SizedBox(height: 12),
                          GlassPanel(
                            padding: const EdgeInsets.all(17),
                            radius: 19,
                            color: AppColors.amber.withValues(alpha: 0.045),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: AppColors.amber.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: const Icon(
                                    Icons.info_outline_rounded,
                                    size: 19,
                                    color: AppColors.amber,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    context.tr(
                                      'প্রেসক্রিপশন-ভিত্তিক ওষুধ নেই, কোনো ডোজ বা চিকিৎসা পরামর্শ দেওয়া হয় না। মূল্য ও স্টক দেখানো হচ্ছে না কারণ কোনো ফার্মেসি সংযুক্ত নেই।',
                                      'No prescription-only medicine is listed and no dosing or treatment advice is given. Prices and stock are not shown because no pharmacy is connected.',
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontSize: 12, height: 1.55),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 26),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.tr('ডেমো অর্ডার', 'Demo orders'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                              StatusPill(
                                label: context.tr(
                                  '${controller.orders.length}টি',
                                  '${controller.orders.length}',
                                ),
                                icon: Icons.receipt_long_outlined,
                                color: AppColors.lavender,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (!controller.hasOrders)
                            GlassPanel(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: AppColors.lavender.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Icon(
                                      Icons.receipt_long_outlined,
                                      color: AppColors.lavender,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      context.tr(
                                        'এখনো কোনো ডেমো অর্ডার নেই। কার্টে ওষুধ যোগ করলে এখানে স্থানীয়ভাবে সংরক্ষিত হবে।',
                                        'No demo orders yet. Items added to the cart will be saved here locally.',
                                      ),
                                      key: const Key('pharmacy-empty-orders'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(height: 1.5),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            for (final order in controller.orders)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _OrderCard(
                                  order: order,
                                  bengali: bengali,
                                ),
                              ),
                        ],
                      ),
                    ),
                    _CartBar(
                      count: controller.totalItems,
                      enabled: !controller.cartEmpty,
                      onOrder: () =>
                          _confirmOrder(context, controller, bengali),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        radius: 18,
        color: AppColors.navySoft.withValues(alpha: 0.82),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.cyan.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.science_outlined,
                size: 18,
                color: AppColors.cyan,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  context.tr(
                    'ডেমো ক্যাটালগ ও ডেমো অর্ডার — বাস্তব ফার্মেসি, মূল্য, ডেলিভারি বা পেমেন্ট নয়।',
                    'Demo catalogue and demo orders — not a real pharmacy, price, delivery, or payment.',
                  ),
                  key: const Key('pharmacy-demo-banner'),
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.45,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({
    required this.item,
    required this.quantity,
    required this.bengali,
    required this.onAdd,
    required this.onPlus,
    required this.onMinus,
  });

  final MedicineItem item;
  final int quantity;
  final bool bengali;
  final VoidCallback onAdd;
  final VoidCallback onPlus;
  final VoidCallback onMinus;

  @override
  Widget build(BuildContext context) {
    final accent = item.id.length.isEven ? AppColors.cyan : AppColors.amber;
    return GlassPanel(
      padding: const EdgeInsets.all(18),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accent.withValues(alpha: 0.2),
                      accent.withValues(alpha: 0.06),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: accent.withValues(alpha: 0.22)),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.07),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: Icon(Icons.medication_outlined, size: 25, color: accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name(bengali),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${item.category(bengali)} · ${item.pack(bengali)}',
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.4,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            item.note(bengali),
            style: const TextStyle(
              fontSize: 12,
              height: 1.55,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 15),
          if (quantity == 0)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: Key('pharmacy-add-${item.id}'),
                onPressed: onAdd,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  backgroundColor: AppColors.cyan.withValues(alpha: 0.045),
                  side: BorderSide(
                    color: AppColors.cyan.withValues(alpha: 0.28),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(context.tr('কার্টে যোগ করুন', 'Add to cart')),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.midnight.withValues(alpha: 0.38),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                  color: AppColors.cyan.withValues(alpha: 0.16),
                ),
              ),
              child: Row(
                children: [
                  IconButton.outlined(
                    key: Key('pharmacy-minus-${item.id}'),
                    onPressed: onMinus,
                    style: IconButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: AppColors.line),
                    ),
                    icon: const Icon(Icons.remove_rounded, size: 18),
                    constraints: const BoxConstraints.tightFor(
                      width: 38,
                      height: 38,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: SizedBox(
                      width: 22,
                      child: Text(
                        '$quantity',
                        key: Key('pharmacy-qty-${item.id}'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                  IconButton.filled(
                    key: Key('pharmacy-plus-${item.id}'),
                    onPressed: onPlus,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.cyan,
                      foregroundColor: AppColors.midnight,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    constraints: const BoxConstraints.tightFor(
                      width: 38,
                      height: 38,
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    child: Text(
                      context.tr('কার্টে আছে', 'In cart'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.cyan,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CartBar extends StatelessWidget {
  const _CartBar({
    required this.count,
    required this.enabled,
    required this.onOrder,
  });

  final int count;
  final bool enabled;
  final VoidCallback onOrder;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 13, 20, 13),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.98),
        border: const Border(top: BorderSide(color: AppColors.line)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.cyan.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.cyan.withValues(alpha: 0.18),
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(
                    Icons.shopping_bag_outlined,
                    size: 22,
                    color: AppColors.cyan,
                  ),
                  if (count > 0)
                    Positioned(
                      top: 3,
                      right: 3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.coral,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$count',
                          key: const Key('pharmacy-cart-count'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                count == 0
                    ? context.tr('কার্ট খালি', 'Cart is empty')
                    : context.tr('$countটি আইটেম', '$count items'),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: const Key('pharmacy-place-order'),
              onPressed: enabled ? onOrder : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              child: Text(context.tr('ডেমো অর্ডার', 'Demo order')),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.bengali});

  final DemoOrder order;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final names = order.lines
        .map((line) => medicineById(line.medicineId)?.name(bengali) ?? '')
        .where((name) => name.isNotEmpty)
        .join(', ');
    return GlassPanel(
      padding: const EdgeInsets.all(18),
      radius: 21,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${shortDate(order.placedAt, bengali)} · '
                  '${clockTime(order.placedAt)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              StatusPill(
                label: context.tr('পাঠানো হয়নি', 'Not sent'),
                icon: Icons.cloud_off_outlined,
                color: AppColors.amber,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            names,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            context.tr(
              '${order.itemCount}টি আইটেম · শুধু ডিভাইসে সংরক্ষিত',
              '${order.itemCount} items · stored on this device only',
            ),
            style: const TextStyle(
              fontSize: 10.5,
              height: 1.4,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
