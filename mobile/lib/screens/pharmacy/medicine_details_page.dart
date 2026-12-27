import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../data/pharmacy_controller.dart';
import '../../data/remote_content.dart';
import 'pharmacy_ui.dart';

class MedicineDetailsPage extends StatelessWidget {
  const MedicineDetailsPage({super.key, required this.medicine});

  final RemoteMedicine medicine;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final quantity = controller.quantityOf(medicine.id);
    final description = medicine.description(bengali);

    return Scaffold(
      backgroundColor: PharmacyColors.background,
      appBar: AppBar(
        backgroundColor: PharmacyColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: PharmacyColors.ink,
        title: Text(
          context.tr('ঔষধের বিবরণ', 'Medicine details'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: context.trRead('নাম কপি করুন', 'Copy name'),
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: medicine.name(bengali)),
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(context.trRead('নাম কপি হয়েছে', 'Name copied')),
                  ),
                );
            },
            icon: const Icon(Icons.copy_all_outlined, size: 19),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 22),
            decoration: BoxDecoration(
              color: PharmacyColors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: PharmacyColors.line),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                MedicineThumb(medicine: medicine, size: 190, radius: 18),
                if (medicine.prescriptionRequired)
                  Positioned(
                    top: 0,
                    right: 12,
                    child: RxBadge(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            medicine.name(bengali),
            key: const Key('pharmacy-details-name'),
            style: const TextStyle(
              fontSize: 19,
              height: 1.35,
              fontWeight: FontWeight.w800,
              color: PharmacyColors.ink,
            ),
          ),
          if (medicine.genericName.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              medicine.genericName,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.45,
                color: PharmacyColors.muted,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              PriceTag(amount: medicine.price, fontSize: 21),
              const SizedBox(width: 10),
              if (medicine.packSize.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    medicine.packSize,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: PharmacyColors.muted,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PharmacyPill(
                label: medicine.category.label(bengali),
                icon: pharmacyCategoryIcon(medicine.category),
                color: pharmacyCategoryColor(medicine.category),
              ),
              if (medicine.prescriptionRequired)
                PharmacyPill(
                  label: context.tr('প্রেসক্রিপশন লাগবে', 'Rx required'),
                  icon: Icons.assignment_outlined,
                  color: PharmacyColors.red,
                ),
              PharmacyPill(
                label: context.tr('তালিকায় আছে', 'Listed'),
                icon: Icons.verified_outlined,
                color: PharmacyColors.green,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PharmacyColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: PharmacyColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('বিবরণ', 'Description'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: PharmacyColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  description ??
                      context.tr(
                        'এই ঔষধের বিস্তারিত বিবরণ এখনো অ্যাডমিন প্যানেলে যোগ করা হয়নি।',
                        'Detailed information for this medicine has not been added in the Admin Panel yet.',
                      ),
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.6,
                    color: PharmacyColors.muted,
                  ),
                ),
                const SizedBox(height: 12),
                _InfoRow(
                  label: context.tr('প্যাক / সাইজ', 'Pack / size'),
                  value: medicine.packSize.isEmpty
                      ? context.tr('উল্লেখ নেই', 'Not specified')
                      : medicine.packSize,
                ),
                const SizedBox(height: 8),
                _InfoRow(
                  label: context.tr('জেনেরিক', 'Generic'),
                  value: medicine.genericName.isEmpty
                      ? context.tr('উল্লেখ নেই', 'Not specified')
                      : medicine.genericName,
                ),
                const SizedBox(height: 8),
                _InfoRow(
                  label: context.tr('দাম', 'Price'),
                  value: medicine.price,
                  valueColor: PharmacyColors.green,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: PharmacyColors.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 15,
                  color: PharmacyColors.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr(
                      'দাম ও তথ্য অ্যাডমিন প্যানেল থেকে সরাসরি আসে। স্টক, ডেলিভারি ও পেমেন্ট ফার্মেসি পার্টনার নিশ্চিত করবে; অ্যাপে কোনো পেমেন্ট নেওয়া হয় না।',
                      'Price and details come directly from the Admin Panel. Stock, delivery and payment are confirmed by the pharmacy partner; no payment is taken in the app.',
                    ),
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.55,
                      color: PharmacyColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _TrustItem(
                icon: Icons.verified_user_outlined,
                label: context.tr('আসল ঔষধ', 'Genuine'),
              ),
              _TrustItem(
                icon: Icons.local_pharmacy_outlined,
                label: context.tr('ফার্মেসি তালিকা', 'Pharmacy listed'),
              ),
              _TrustItem(
                icon: Icons.shield_outlined,
                label: context.tr('নিরাপদ', 'Secure'),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: const BoxDecoration(
          color: PharmacyColors.surface,
          border: Border(top: BorderSide(color: PharmacyColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              QuantityStepper(
                medicineId: medicine.id,
                quantity: quantity == 0 ? 0 : quantity,
                onMinus: () => controller.decrement(medicine.id),
                onPlus: () => controller.increment(medicine.id),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    key: const Key('pharmacy-details-add'),
                    onPressed: () {
                      controller.increment(medicine.id);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              context.trRead(
                                'কার্টে যোগ হয়েছে',
                                'Added to cart',
                              ),
                            ),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: PharmacyColors.green,
                      foregroundColor: const Color(0xFF04170C),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    icon: const Icon(Icons.shopping_cart_outlined, size: 17),
                    label: Text(
                      quantity > 0
                          ? context.tr(
                              'আরও যোগ করুন · ${medicine.price}',
                              'Add more · ${medicine.price}',
                            )
                          : context.tr(
                              'কার্টে যোগ করুন · ${medicine.price}',
                              'Add to Cart · ${medicine.price}',
                            ),
                    ),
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.valueColor = PharmacyColors.ink,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              height: 1.4,
              color: PharmacyColors.faint,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 11,
              height: 1.4,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _TrustItem extends StatelessWidget {
  const _TrustItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 17, color: PharmacyColors.green),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 9, color: PharmacyColors.muted),
        ),
      ],
    );
  }
}
