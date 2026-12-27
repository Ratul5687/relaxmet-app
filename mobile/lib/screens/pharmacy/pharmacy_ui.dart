import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../data/pharmacy_controller.dart';
import '../../data/remote_content.dart';

/// Scoped palette for the pharmacy experience. The reference design is a deep
/// navy surface with blue and green accents, so it lives here instead of the
/// warm-ivory app theme used by the rest of RelaxMet.
abstract final class PharmacyColors {
  static const background = Color(0xFF060B14);
  static const surface = Color(0xFF101B2D);
  static const surfaceAlt = Color(0xFF16243A);
  static const line = Color(0xFF20304A);
  static const ink = Color(0xFFF2F6FC);
  static const muted = Color(0xFF97A8C2);
  static const faint = Color(0xFF63748E);
  static const blue = Color(0xFF2F6BFF);
  static const blueDeep = Color(0xFF1B47C0);
  static const green = Color(0xFF22C55E);
  static const greenDeep = Color(0xFF148A45);
  static const red = Color(0xFFFF5A5F);
  static const amber = Color(0xFFFFC24B);
}

IconData pharmacyCategoryIcon(MedicineCategory category) {
  return switch (category) {
    MedicineCategory.painRelief => Icons.healing_rounded,
    MedicineCategory.antibiotic => Icons.coronavirus_rounded,
    MedicineCategory.gastric => Icons.local_dining_rounded,
    MedicineCategory.respiratory => Icons.air_rounded,
    MedicineCategory.vitamin => Icons.eco_rounded,
    MedicineCategory.diabetes => Icons.water_drop_rounded,
    MedicineCategory.heart => Icons.monitor_heart_rounded,
    MedicineCategory.skin => Icons.spa_rounded,
    MedicineCategory.eyeEar => Icons.visibility_rounded,
    MedicineCategory.neuro => Icons.psychology_rounded,
    MedicineCategory.sexualHealth => Icons.male_rounded,
    MedicineCategory.firstAid => Icons.medical_services_rounded,
    MedicineCategory.other => Icons.medication_rounded,
  };
}

Color pharmacyCategoryColor(MedicineCategory category) {
  return switch (category) {
    MedicineCategory.heart => const Color(0xFFFF5C7A),
    MedicineCategory.respiratory => const Color(0xFF38BDF8),
    MedicineCategory.gastric => const Color(0xFFFFA24B),
    MedicineCategory.vitamin => const Color(0xFF4ADE80),
    MedicineCategory.painRelief => const Color(0xFFF472B6),
    MedicineCategory.diabetes => const Color(0xFF60A5FA),
    MedicineCategory.antibiotic => const Color(0xFFA78BFA),
    MedicineCategory.skin => const Color(0xFF34D399),
    MedicineCategory.eyeEar => const Color(0xFF22D3EE),
    MedicineCategory.neuro => const Color(0xFFC084FC),
    MedicineCategory.sexualHealth => const Color(0xFF818CF8),
    MedicineCategory.firstAid => const Color(0xFFFB7185),
    MedicineCategory.other => const Color(0xFF94A3B8),
  };
}

String pharmacyDate(DateTime value, bool bengali) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final month = months[value.month - 1];
  final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final minute = value.minute.toString().padLeft(2, '0');
  final suffix = value.hour >= 12 ? 'PM' : 'AM';
  if (bengali) {
    final bnDigits = value.day.toString().split('').map(_bnDigit).join();
    return '$bnDigits $month ${value.year}, $hour:$minute $suffix';
  }
  return '${value.day} $month ${value.year}, $hour:$minute $suffix';
}

String _bnDigit(String value) {
  const digits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
  final index = int.tryParse(value);
  return index == null ? value : digits[index];
}

/// Product photo with a branded placeholder fallback. Never uses third-party
/// or watermarked imagery: only the admin-uploaded URL or this placeholder.
class MedicineThumb extends StatelessWidget {
  const MedicineThumb({
    super.key,
    required this.medicine,
    required this.size,
    this.radius = 14,
  });

  final RemoteMedicine medicine;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = pharmacyCategoryColor(medicine.category);
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.22),
            PharmacyColors.surfaceAlt,
          ],
        ),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            pharmacyCategoryIcon(medicine.category),
            size: size * 0.36,
            color: color.withValues(alpha: 0.85),
          ),
        ],
      ),
    );
    final url = medicine.imageUrl;
    if (url == null || url.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        color: Colors.white,
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : placeholder,
          errorBuilder: (context, error, stackTrace) => placeholder,
        ),
      ),
    );
  }
}

class RxBadge extends StatelessWidget {
  const RxBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 8,
        vertical: compact ? 1 : 3,
      ),
      decoration: BoxDecoration(
        color: PharmacyColors.red,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'Rx',
        style: TextStyle(
          color: Colors.white,
          fontSize: compact ? 8.5 : 10,
          fontWeight: FontWeight.w800,
          height: 1.2,
        ),
      ),
    );
  }
}

class PharmacyPill extends StatelessWidget {
  const PharmacyPill({
    super.key,
    required this.label,
    this.color = PharmacyColors.blue,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class PriceTag extends StatelessWidget {
  const PriceTag({super.key, required this.amount, this.fontSize = 15});

  final String amount;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      amount,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        color: PharmacyColors.green,
        height: 1.2,
      ),
    );
  }
}

/// Quantity control shared by the cart, product cards and details sheet.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.quantity,
    required this.onMinus,
    required this.onPlus,
    this.medicineId,
    this.compact = false,
  });

  final int quantity;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final String? medicineId;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final side = compact ? 26.0 : 32.0;
    return Container(
      decoration: BoxDecoration(
        color: PharmacyColors.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: PharmacyColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _button(
            key: medicineId == null
                ? null
                : Key('pharmacy-minus-$medicineId'),
            icon: Icons.remove_rounded,
            onTap: onMinus,
            size: side,
          ),
          SizedBox(
            width: compact ? 22 : 30,
            child: Text(
              '$quantity',
              key: medicineId == null ? null : Key('pharmacy-qty-$medicineId'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 11.5 : 13,
                fontWeight: FontWeight.w800,
                color: PharmacyColors.ink,
              ),
            ),
          ),
          _button(
            key: medicineId == null ? null : Key('pharmacy-plus-$medicineId'),
            icon: Icons.add_rounded,
            onTap: onPlus,
            size: side,
          ),
        ],
      ),
    );
  }

  Widget _button({
    required Key? key,
    required IconData icon,
    required VoidCallback onTap,
    required double size,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(icon, size: compact ? 14 : 16, color: PharmacyColors.ink),
      ),
    );
  }
}

class AddToCartButton extends StatelessWidget {
  const AddToCartButton({
    super.key,
    required this.medicineId,
    required this.quantity,
    required this.onAdd,
    required this.onMinus,
    required this.onPlus,
    this.expand = false,
    this.label,
  });

  final String medicineId;
  final int quantity;
  final VoidCallback onAdd;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final bool expand;
  final String? label;

  @override
  Widget build(BuildContext context) {
    if (quantity > 0) {
      return QuantityStepper(
        medicineId: medicineId,
        quantity: quantity,
        onMinus: onMinus,
        onPlus: onPlus,
      );
    }
    final button = SizedBox(
      height: 34,
      child: FilledButton(
        key: Key('pharmacy-add-$medicineId'),
        onPressed: onAdd,
        style: FilledButton.styleFrom(
          backgroundColor: PharmacyColors.green,
          foregroundColor: const Color(0xFF04170C),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.shopping_cart_outlined, size: 14),
            const SizedBox(width: 5),
            Text(label ?? context.tr('Add to Cart', 'Add to Cart')),
          ],
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class MedicineGridCard extends StatelessWidget {
  const MedicineGridCard({
    super.key,
    required this.medicine,
    required this.quantity,
    required this.onTap,
    required this.onAdd,
    required this.onMinus,
    required this.onPlus,
    required this.bengali,
  });

  final RemoteMedicine medicine;
  final int quantity;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      medicine.category.label(bengali),
      if (medicine.packSize.isNotEmpty) medicine.packSize,
    ].join(' · ');
    return Material(
      color: PharmacyColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: Key('pharmacy-card-${medicine.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: PharmacyColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Center(
                    child: MedicineThumb(
                      medicine: medicine,
                      size: 84,
                      radius: 12,
                    ),
                  ),
                  if (medicine.prescriptionRequired)
                    const Positioned(top: 0, left: 0, child: RxBadge(compact: true)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                medicine.name(bengali),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: PharmacyColors.ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.5,
                  height: 1.3,
                  color: PharmacyColors.muted,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  PriceTag(amount: medicine.price),
                  const Spacer(),
                  if (quantity == 0)
                    SizedBox(
                      height: 28,
                      child: FilledButton(
                        key: Key('pharmacy-add-${medicine.id}'),
                        onPressed: onAdd,
                        style: FilledButton.styleFrom(
                          backgroundColor: PharmacyColors.green,
                          foregroundColor: const Color(0xFF04170C),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: Text(context.tr('যোগ', 'Add')),
                      ),
                    ),
                ],
              ),
              if (quantity > 0) ...[
                const SizedBox(height: 8),
                QuantityStepper(
                  medicineId: medicine.id,
                  quantity: quantity,
                  onMinus: onMinus,
                  onPlus: onPlus,
                  compact: true,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class MedicineListCard extends StatelessWidget {
  const MedicineListCard({
    super.key,
    required this.medicine,
    required this.quantity,
    required this.onTap,
    required this.onAdd,
    required this.onMinus,
    required this.onPlus,
    required this.bengali,
  });

  final RemoteMedicine medicine;
  final int quantity;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      medicine.category.label(bengali),
      if (medicine.packSize.isNotEmpty) medicine.packSize,
    ].join(' · ');
    return Material(
      color: PharmacyColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('pharmacy-card-${medicine.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: PharmacyColors.line),
          ),
          child: Row(
            children: [
              Stack(
                children: [
                  MedicineThumb(medicine: medicine, size: 64, radius: 12),
                  if (medicine.prescriptionRequired)
                    const Positioned(top: 2, left: 2, child: RxBadge(compact: true)),
                ],
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medicine.name(bengali),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: PharmacyColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9.5,
                        height: 1.3,
                        color: PharmacyColors.muted,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        PriceTag(amount: medicine.price, fontSize: 14),
                        const Spacer(),
                        AddToCartButton(
                          medicineId: medicine.id,
                          quantity: quantity,
                          onAdd: onAdd,
                          onMinus: onMinus,
                          onPlus: onPlus,
                        ),
                      ],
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

/// Cart tab shared by the shell so checkout can be pushed from one place.
class PharmacyCartTab extends StatelessWidget {
  const PharmacyCartTab({
    super.key,
    required this.bengali,
    required this.onCheckout,
    required this.onBrowse,
  });

  final bool bengali;
  final VoidCallback onCheckout;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final lines = controller.lines;
    return ListView(
      key: const Key('pharmacy-cart-tab'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        Row(
          children: [
            Text(
              context.tr('আমার কার্ট', 'My Cart'),
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: PharmacyColors.ink,
              ),
            ),
            const SizedBox(width: 8),
            PharmacyPill(
              label: context.tr(
                '${controller.totalItems}টি',
                '${controller.totalItems} items',
              ),
              icon: Icons.shopping_bag_outlined,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (lines.isEmpty)
          Container(
            key: const Key('pharmacy-cart-empty'),
            padding: const EdgeInsets.symmetric(vertical: 46),
            decoration: BoxDecoration(
              color: PharmacyColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PharmacyColors.line),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.shopping_cart_outlined,
                  size: 34,
                  color: PharmacyColors.faint,
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('কার্ট এখন খালি', 'Your cart is empty'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: PharmacyColors.muted,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  key: const Key('pharmacy-browse-medicines'),
                  onPressed: onBrowse,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PharmacyColors.blue,
                    side: const BorderSide(color: PharmacyColors.blue),
                  ),
                  child: Text(context.tr('ঔষধ দেখুন', 'Browse medicines')),
                ),
              ],
            ),
          )
        else ...[
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _CartRow(line: line, bengali: bengali),
            ),
          const SizedBox(height: 4),
          Container(
            key: const Key('pharmacy-order-summary'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PharmacyColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: PharmacyColors.line),
            ),
            child: Column(
              children: [
                _SummaryLine(
                  label: context.tr('সাবটোটাল', 'Subtotal'),
                  value: controller.subtotal,
                ),
                const SizedBox(height: 10),
                _SummaryLine(
                  label: context.tr('ডেলিভারি ফি', 'Delivery fee'),
                  value: context.tr(
                    'ফার্মেসি নির্ধারণ করবে',
                    'Set by pharmacy',
                  ),
                  muted: true,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 11),
                  child: Divider(height: 1, color: PharmacyColors.line),
                ),
                _SummaryLine(
                  label: context.tr('মোট', 'Total'),
                  value: controller.subtotal,
                  emphasized: true,
                ),
              ],
            ),
          ),
          if (controller.prescriptionItemCount > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: PharmacyColors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: PharmacyColors.red.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.assignment_outlined,
                    size: 16,
                    color: PharmacyColors.red,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr(
                        '${controller.prescriptionItemCount}টি ঔষধের প্রেসক্রিপশন প্রয়োজন — রেজিস্টার্ড ফার্মেসি যাচাই করবে।',
                        '${controller.prescriptionItemCount} item(s) need a prescription; a registered pharmacy will verify it.',
                      ),
                      style: const TextStyle(
                        fontSize: 10,
                        height: 1.45,
                        color: Color(0xFFFFB4B6),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 48,
            child: FilledButton(
              key: const Key('pharmacy-checkout-button'),
              onPressed: onCheckout,
              style: FilledButton.styleFrom(
                backgroundColor: PharmacyColors.green,
                foregroundColor: const Color(0xFF04170C),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    context.tr(
                      'চেকআউটে যান',
                      'Proceed to Checkout',
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 18),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 12,
                color: PharmacyColors.faint,
              ),
              const SizedBox(width: 5),
              Text(
                context.tr(
                  'পেমেন্ট অ্যাপের ভেতরে নেওয়া হয় না',
                  'Payment is not collected in the app',
                ),
                style: const TextStyle(
                  fontSize: 9.5,
                  color: PharmacyColors.faint,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.line, required this.bengali});

  final PharmacyCartLine line;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<PharmacyController>();
    final medicine = line.medicine;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: PharmacyColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PharmacyColors.line),
      ),
      child: Row(
        children: [
          MedicineThumb(medicine: medicine, size: 54, radius: 11),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medicine.name(bengali),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: PharmacyColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  medicine.category.label(bengali),
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: PharmacyColors.muted,
                  ),
                ),
                const SizedBox(height: 5),
                PriceTag(
                  amount: formatMinorUnits(
                    line.subtotalCents,
                    medicine.currency,
                  ),
                  fontSize: 12.5,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          QuantityStepper(
            medicineId: medicine.id,
            quantity: line.quantity,
            onMinus: () => controller.decrement(medicine.id),
            onPlus: () => controller.increment(medicine.id),
            compact: true,
          ),
          IconButton(
            key: Key('pharmacy-remove-${medicine.id}'),
            onPressed: () => controller.removeLine(medicine.id),
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: Color(0xFFFF8A8D),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.label,
    required this.value,
    this.muted = false,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool muted;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: emphasized ? 12.5 : 11.5,
              fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
              color: emphasized ? PharmacyColors.ink : PharmacyColors.muted,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: emphasized ? 14.5 : 11.5,
            fontWeight: FontWeight.w800,
            color: muted
                ? PharmacyColors.faint
                : emphasized
                ? PharmacyColors.green
                : PharmacyColors.ink,
          ),
        ),
      ],
    );
  }
}
