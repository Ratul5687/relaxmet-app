import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../data/pharmacy_controller.dart';
import '../../data/remote_content.dart';
import 'order_tracking_page.dart';
import 'pharmacy_ui.dart';

class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final lines = controller.lines;

    return Scaffold(
      backgroundColor: PharmacyColors.background,
      appBar: AppBar(
        backgroundColor: PharmacyColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: PharmacyColors.ink,
        title: Text(
          context.tr('চেকআউট', 'Checkout'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      body: lines.isEmpty
          ? Center(
              child: Text(
                context.tr('কার্ট খালি', 'Your cart is empty'),
                style: const TextStyle(color: PharmacyColors.muted),
              ),
            )
          : ListView(
              key: const Key('pharmacy-checkout-page'),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                _AddressCard(bengali: bengali),
                const SizedBox(height: 14),
                _SectionCard(
                  title: context.tr('অর্ডার সারাংশ', 'Order Summary'),
                  child: Column(
                    children: [
                      for (final line in lines)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              MedicineThumb(
                                medicine: line.medicine,
                                size: 38,
                                radius: 9,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      line.medicine.name(bengali),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: PharmacyColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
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
                              const SizedBox(width: 8),
                              Text(
                                formatMinorUnits(
                                  line.subtotalCents,
                                  line.medicine.currency,
                                ),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: PharmacyColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const Divider(height: 18, color: PharmacyColors.line),
                      _Row(
                        label: context.tr('সাবটোটাল', 'Subtotal'),
                        value: controller.subtotal,
                      ),
                      const SizedBox(height: 9),
                      _Row(
                        label: context.tr('ডেলিভারি ফি', 'Delivery Fee'),
                        value: context.tr(
                          'ফার্মেসি নির্ধারণ করবে',
                          'Set by pharmacy',
                        ),
                        muted: true,
                      ),
                      const Divider(height: 18, color: PharmacyColors.line),
                      _Row(
                        label: context.tr('সর্বমোট', 'Total Amount'),
                        value: controller.subtotal,
                        emphasized: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: context.tr('পেমেন্ট পদ্ধতি', 'Payment Method'),
                  child: Column(
                    children: [
                      _PaymentTile(
                        icon: Icons.payments_outlined,
                        title: context.tr('ক্যাশ অন ডেলিভারি', 'Cash on Delivery'),
                        subtitle: context.tr(
                          'পেমেন্ট চালু হয়নি — ফার্মেসি নিশ্চিত করবে',
                          'Not active yet — confirmed by the pharmacy',
                        ),
                        selected: false,
                        enabled: false,
                      ),
                      const SizedBox(height: 8),
                      _PaymentTile(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'bKash',
                        subtitle: context.tr('শীঘ্রই আসছে', 'Coming soon'),
                        selected: false,
                        enabled: false,
                      ),
                      const SizedBox(height: 8),
                      _PaymentTile(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'Nagad',
                        subtitle: context.tr('শীঘ্রই আসছে', 'Coming soon'),
                        selected: false,
                        enabled: false,
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: PharmacyColors.amber.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: PharmacyColors.amber.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 14,
                              color: PharmacyColors.amber,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'অ্যাপে কোনো অনলাইন পেমেন্ট চালু নেই। অর্ডারটি এই ডিভাইসে সংরক্ষিত হবে এবং কোনো ফার্মেসিতে স্বয়ংক্রিয়ভাবে পাঠানো হবে না।',
                                  'No online payment is active. The order is saved on this device and is not sent to a pharmacy automatically.',
                                ),
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  height: 1.55,
                                  color: Color(0xFFFFDB9A),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    key: const Key('pharmacy-place-order'),
                    onPressed: () => _placeOrder(context, controller, bengali),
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
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: Text(
                      context.tr('অর্ডার সংরক্ষণ করুন', 'Place Order'),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    context.tr(
                      'কোনো পেমেন্ট নেওয়া হচ্ছে না — শুধু ডিভাইসে সংরক্ষণ।',
                      'No payment is taken — this only saves the order on your device.',
                    ),
                    style: const TextStyle(
                      fontSize: 9,
                      color: PharmacyColors.faint,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _placeOrder(
    BuildContext context,
    PharmacyController controller,
    bool bengali,
  ) async {
    if (!controller.hasAddress) {
      await _editAddress(context, controller, bengali);
      if (!context.mounted || !controller.hasAddress) return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(bengali ? 'অর্ডার নিশ্চিত করবেন?' : 'Confirm order?'),
        content: Text(
          bengali
              ? 'অর্ডারটি এই ডিভাইসে সংরক্ষিত হবে। পেমেন্ট নেওয়া হবে না এবং কোনো ফার্মেসিতে স্বয়ংক্রিয়ভাবে পাঠানো হবে না।'
              : 'The order will be saved on this device. No payment is taken and nothing is sent to a pharmacy automatically.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(bengali ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('pharmacy-confirm-order'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(bengali ? 'সংরক্ষণ করুন' : 'Save order'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final order = await controller.placeOrder();
    if (order == null || !context.mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (routeContext) => OrderTrackingPage(order: order),
      ),
    );
  }
}

Future<void> _editAddress(
  BuildContext context,
  PharmacyController controller,
  bool bengali,
) async {
  final existing = controller.address;
  final nameController = TextEditingController(text: existing?.name ?? '');
  final phoneController = TextEditingController(text: existing?.phone ?? '');
  final lineController = TextEditingController(text: existing?.line ?? '');
  final formKey = GlobalKey<FormState>();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: PharmacyColors.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        16,
        18,
        MediaQuery.of(sheetContext).viewInsets.bottom + 20,
      ),
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              bengali ? 'ডেলিভারি ঠিকানা' : 'Delivery address',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: PharmacyColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            _DarkField(
              controller: nameController,
              label: bengali ? 'নাম' : 'Name',
              validator: (value) => (value ?? '').trim().isEmpty
                  ? (bengali ? 'নাম লিখুন' : 'Enter a name')
                  : null,
            ),
            const SizedBox(height: 10),
            _DarkField(
              controller: phoneController,
              label: bengali ? 'মোবাইল নম্বর' : 'Mobile number',
              keyboardType: TextInputType.phone,
              validator: (value) {
                final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                if (digits.length != 11) {
                  return bengali
                      ? '১১ সংখ্যার নম্বর দিন'
                      : 'Enter an 11 digit number';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            _DarkField(
              controller: lineController,
              label: bengali ? 'ঠিকানা' : 'Address',
              maxLines: 3,
              validator: (value) => (value ?? '').trim().isEmpty
                  ? (bengali ? 'ঠিকানা লিখুন' : 'Enter an address')
                  : null,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                key: const Key('pharmacy-save-address'),
                onPressed: () async {
                  if (formKey.currentState?.validate() != true) return;
                  await controller.saveAddress(
                    PharmacyAddress(
                      name: nameController.text.trim(),
                      phone: phoneController.text.trim(),
                      line: lineController.text.trim(),
                    ),
                  );
                  if (sheetContext.mounted) Navigator.of(sheetContext).pop();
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
                child: Text(bengali ? 'ঠিকানা সংরক্ষণ করুন' : 'Save address'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  nameController.dispose();
  phoneController.dispose();
  lineController.dispose();
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.bengali});

  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final address = controller.address;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PharmacyColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PharmacyColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.location_on_outlined,
            size: 18,
            color: PharmacyColors.blue,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('ডেলিভারি ঠিকানা', 'Delivery Address'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: PharmacyColors.muted,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('pharmacy-change-address'),
                      onPressed: () =>
                          _editAddress(context, controller, bengali),
                      style: TextButton.styleFrom(
                        foregroundColor: PharmacyColors.blue,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 26),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        address == null
                            ? context.tr('যোগ করুন', 'Add')
                            : context.tr('পরিবর্তন', 'Change'),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  address == null
                      ? context.tr(
                          'ডেলিভারির জন্য নাম, মোবাইল ও ঠিকানা যোগ করুন।',
                          'Add a name, mobile number and address for delivery.',
                        )
                      : '${address.name} · ${address.phone}\n${address.line}',
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: PharmacyColors.ink,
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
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
            title,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: PharmacyColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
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
              fontSize: emphasized ? 12.5 : 11,
              fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
              color: emphasized ? PharmacyColors.ink : PharmacyColors.muted,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: emphasized ? 14.5 : 11,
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

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: selected
            ? PharmacyColors.blue.withValues(alpha: 0.12)
            : PharmacyColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected
              ? PharmacyColors.blue.withValues(alpha: 0.45)
              : PharmacyColors.line,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 17,
            color: enabled ? PharmacyColors.blue : PharmacyColors.faint,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: enabled ? PharmacyColors.ink : PharmacyColors.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 9,
                    color: PharmacyColors.faint,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            size: 16,
            color: selected ? PharmacyColors.blue : PharmacyColors.faint,
          ),
        ],
      ),
    );
  }
}

class _DarkField extends StatelessWidget {
  const _DarkField({
    required this.controller,
    required this.label,
    this.keyboardType,
    this.maxLines = 1,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;
  final int maxLines;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      style: const TextStyle(fontSize: 12, color: PharmacyColors.ink),
      cursorColor: PharmacyColors.blue,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          fontSize: 11.5,
          color: PharmacyColors.muted,
        ),
        filled: true,
        fillColor: PharmacyColors.surfaceAlt,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: PharmacyColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: PharmacyColors.blue),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
        ),
      ),
    );
  }
}
