import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/pharmacy_controller.dart';
import '../data/remote_content.dart';
import '../data/remote_content_controller.dart';
import '../widgets/app_ui.dart';

/// Live pharmacy catalogue.
///
/// Every medicine shown here comes from the Firestore `medicines` collection that
/// the Admin Panel writes to. Nothing is hardcoded: when an admin adds, edits,
/// prices, unpublishes or deactivates a medicine the app reflects it on the next
/// snapshot, and the cart is pruned so it can never hold a hidden item.
class PharmacyScreen extends StatefulWidget {
  const PharmacyScreen({super.key});

  @override
  State<PharmacyScreen> createState() => _PharmacyScreenState();
}

class _PharmacyScreenState extends State<PharmacyScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  MedicineCategory? _category;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<RemoteMedicine> _visible(PharmacyController controller) {
    return controller.medicines.where((medicine) {
      if (_category != null && medicine.category != _category) return false;
      return medicine.matches(_query);
    }).toList(growable: false);
  }

  List<MedicineCategory> _availableCategories(PharmacyController controller) {
    final present = {for (final medicine in controller.medicines) medicine.category};
    return [
      for (final category in MedicineCategory.values)
        if (present.contains(category)) category,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final remote = context.watch<RemoteContentController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';

    final loading =
        controller.isLoading || (controller.catalogueEmpty && remote.isLoading);
    final hasError = controller.catalogueEmpty && remote.error != null;
    final visible = _visible(controller);

    return Scaffold(
      key: const Key('pharmacy-screen'),
      appBar: AppBar(
        title: Text(context.tr('ফার্মেসি', 'Pharmacy')),
        actions: [
          _CartButton(count: controller.totalItems, onTap: () => _openCart(context)),
          PopupMenuButton<String>(
            key: const Key('pharmacy-menu'),
            enabled: controller.hasOrders || !controller.cartEmpty,
            onSelected: (value) {
              if (value == 'orders') {
                _openOrders(context);
              } else if (value == 'cart') {
                controller.clearCart();
              }
            },
            itemBuilder: (context) => [
              if (controller.hasOrders)
                PopupMenuItem(
                  value: 'orders',
                  child: Text(
                    context.trRead('অর্ডার ইতিহাস', 'Order history'),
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
          child: Column(
            children: [
              if (remote.isUsingCachedContent)
                _Banner(
                  key: const Key('pharmacy-offline'),
                  icon: Icons.cloud_off_outlined,
                  color: const Color(0xFF8A6420),
                  text: context.tr(
                    'অফলাইন — সংরক্ষিত ঔষধ তালিকা দেখানো হচ্ছে। সর্বশেষ দাম ও নতুন ঔষধ দেখতে ইন্টারনেট সংযুক্ত করুন।',
                    'Offline — showing the saved catalogue. Connect to the internet for the latest prices and new medicines.',
                  ),
                ),
              Expanded(
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : hasError
                    ? _ErrorState(onRetry: () => context.read<RemoteContentController>().retry())
                    : controller.catalogueEmpty
                    ? _EmptyState(
                        key: const Key('pharmacy-empty'),
                        onRetry: () => context.read<RemoteContentController>().retry(),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 26),
                        children: [
                          TextField(
                            key: const Key('pharmacy-search'),
                            controller: _searchController,
                            onChanged: (value) =>
                                setState(() => _query = value),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: context.tr(
                                'ঔষধের নাম বা জেনেরিক খুঁজুন',
                                'Search by brand or generic name',
                              ),
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      key: const Key('pharmacy-search-clear'),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _query = '');
                                      },
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _CategoryRow(
                            categories: _availableCategories(controller),
                            selected: _category,
                            total: controller.medicines.length,
                            onSelect: (value) =>
                                setState(() => _category = value),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.tr(
                                    '${visible.length}টি ঔষধ',
                                    '${visible.length} medicines',
                                  ),
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(color: AppColors.muted),
                                ),
                              ),
                              StatusPill(
                                label: context.tr(
                                  'অ্যাডমিন তালিকা',
                                  'Admin catalogue',
                                ),
                                icon: Icons.verified_outlined,
                                color: AppColors.teal,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (visible.isEmpty)
                            GlassPanel(
                              key: const Key('pharmacy-no-results'),
                              padding: const EdgeInsets.all(22),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.search_off_rounded,
                                    color: AppColors.faint,
                                    size: 30,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    context.tr(
                                      'এই নামে কোনো ঔষধ পাওয়া যায়নি।',
                                      'No medicine matches this search.',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          for (final medicine in visible)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _MedicineCard(
                                medicine: medicine,
                                quantity: controller.quantityOf(medicine.id),
                                bengali: bengali,
                                onOpen: () => _openDetails(context, medicine),
                                onAdd: () => controller.increment(medicine.id),
                                onPlus: () => controller.increment(medicine.id),
                                onMinus: () => controller.decrement(medicine.id),
                              ),
                            ),
                          const SizedBox(height: 8),
                          const _PharmacyNotice(),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _CartBar(
        count: controller.totalItems,
        subtotal: controller.subtotal,
        enabled: !controller.cartEmpty,
        onOpen: () => _openCart(context),
      ),
    );
  }

  Future<void> _openDetails(
    BuildContext context,
    RemoteMedicine medicine,
  ) async {
    final controller = context.read<PharmacyController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheetContext) => _MedicineDetailsSheet(
        medicine: medicine,
        bengali: bengali,
        quantity: controller.quantityOf(medicine.id),
        onAdd: () {
          controller.increment(medicine.id);
          Navigator.of(sheetContext).pop();
        },
      ),
    );
  }

  Future<void> _openCart(BuildContext context) async {
    final controller = context.read<PharmacyController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheetContext) => ChangeNotifierProvider<PharmacyController>.value(
        value: controller,
        child: _CartSheet(bengali: bengali),
      ),
    );
  }

  Future<void> _openOrders(BuildContext context) async {
    final controller = context.read<PharmacyController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheetContext) => ChangeNotifierProvider<PharmacyController>.value(
        value: controller,
        child: _OrdersSheet(bengali: bengali),
      ),
    );
  }
}

class _CartButton extends StatelessWidget {
  const _CartButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton(
            key: const Key('pharmacy-open-cart'),
            tooltip: context.trRead('কার্ট', 'Cart'),
            onPressed: onTap,
            icon: const Icon(Icons.shopping_bag_outlined),
          ),
          if (count > 0)
            Positioned(
              right: 2,
              top: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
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
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    super.key,
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.amberSoft,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 11,
                height: 1.45,
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassPanel(
          key: const Key('pharmacy-error'),
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SoftIconBadge(
                icon: Icons.wifi_off_rounded,
                color: AppColors.coral,
                size: 46,
                iconSize: 22,
              ),
              const SizedBox(height: 14),
              Text(
                context.tr(
                  'ঔষধ তালিকা আনা যায়নি',
                  'Could not load the medicine catalogue',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'ইন্টারনেট সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।',
                  'Check the internet connection and try again.',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('pharmacy-retry'),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(context.tr('আবার চেষ্টা', 'Try again')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassPanel(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SoftIconBadge(
                icon: Icons.medication_outlined,
                color: AppColors.tealDark,
                size: 46,
                iconSize: 22,
              ),
              const SizedBox(height: 14),
              Text(
                context.tr('এখনো কোনো ঔষধ প্রকাশিত হয়নি', 'No medicines published yet'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'অ্যাডমিন প্যানেল থেকে ঔষধ যোগ করে Published রাখলে এখানে দেখা যাবে।',
                  'Medicines added in the Admin Panel and marked Published appear here.',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(context.tr('রিফ্রেশ', 'Refresh')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.categories,
    required this.selected,
    required this.total,
    required this.onSelect,
  });

  final List<MedicineCategory> categories;
  final MedicineCategory? selected;
  final int total;
  final ValueChanged<MedicineCategory?> onSelect;

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    Widget chip(MedicineCategory? category, String label, Key key) {
      final isSelected = selected == category;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          key: key,
          selected: isSelected,
          label: Text(label),
          onSelected: (_) => onSelect(category),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            chip(
              null,
              context.tr('সব ($total)', 'All ($total)'),
              const Key('pharmacy-category-all'),
            ),
            for (final category in categories)
              chip(
                category,
                category.label(bengali),
                Key('pharmacy-category-${category.name}'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Category-driven palette so the fallback placeholder still looks like part of
/// the RelaxMet identity without any external or watermarked imagery.
({IconData icon, Color color, Color background}) _categoryStyle(
  MedicineCategory category,
) {
  return switch (category) {
    MedicineCategory.painRelief => (
      icon: Icons.healing_rounded,
      color: const Color(0xFFB3544F),
      background: AppColors.peachSoft,
    ),
    MedicineCategory.antibiotic => (
      icon: Icons.coronavirus_outlined,
      color: const Color(0xFF3F7C9B),
      background: const Color(0xFFDCEAF2),
    ),
    MedicineCategory.gastric => (
      icon: Icons.science_outlined,
      color: const Color(0xFF8A6420),
      background: AppColors.amberSoft,
    ),
    MedicineCategory.respiratory => (
      icon: Icons.air_rounded,
      color: const Color(0xFF4E7F6B),
      background: AppColors.mintSoft,
    ),
    MedicineCategory.vitamin => (
      icon: Icons.eco_outlined,
      color: const Color(0xFF6B7F32),
      background: const Color(0xFFE7EFD2),
    ),
    MedicineCategory.diabetes => (
      icon: Icons.water_drop_outlined,
      color: const Color(0xFF9B5C7A),
      background: AppColors.roseSoft,
    ),
    MedicineCategory.heart => (
      icon: Icons.favorite_outline_rounded,
      color: const Color(0xFFAC4A55),
      background: AppColors.roseSoft,
    ),
    MedicineCategory.skin => (
      icon: Icons.spa_outlined,
      color: const Color(0xFF9A6A3C),
      background: AppColors.peachSoft,
    ),
    MedicineCategory.eyeEar => (
      icon: Icons.visibility_outlined,
      color: const Color(0xFF4E6E9B),
      background: const Color(0xFFDDE6F4),
    ),
    MedicineCategory.neuro => (
      icon: Icons.psychology_outlined,
      color: const Color(0xFF6B5AAE),
      background: AppColors.lavenderSoft,
    ),
    MedicineCategory.sexualHealth => (
      icon: Icons.male_rounded,
      color: const Color(0xFF3F6E8C),
      background: const Color(0xFFDCEAF2),
    ),
    MedicineCategory.firstAid => (
      icon: Icons.medical_services_outlined,
      color: const Color(0xFFB3544F),
      background: AppColors.peachSoft,
    ),
    MedicineCategory.other => (
      icon: Icons.medication_outlined,
      color: AppColors.tealDark,
      background: AppColors.tealSoft,
    ),
  };
}

class _MedicineImage extends StatelessWidget {
  const _MedicineImage({
    required this.medicine,
    required this.size,
    this.radius = 16,
  });

  final RemoteMedicine medicine;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final style = _categoryStyle(medicine.category);
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: style.color.withValues(alpha: 0.18)),
      ),
      child: Center(
        child: Icon(style.icon, size: size * 0.42, color: style.color),
      ),
    );
    final url = medicine.imageUrl;
    if (url == null || url.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : placeholder,
        errorBuilder: (context, error, stackTrace) => placeholder,
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({
    required this.medicine,
    required this.quantity,
    required this.bengali,
    required this.onOpen,
    required this.onAdd,
    required this.onPlus,
    required this.onMinus,
  });

  final RemoteMedicine medicine;
  final int quantity;
  final bool bengali;
  final VoidCallback onOpen;
  final VoidCallback onAdd;
  final VoidCallback onPlus;
  final VoidCallback onMinus;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      key: Key('pharmacy-card-${medicine.id}'),
      padding: const EdgeInsets.all(14),
      radius: 20,
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MedicineImage(medicine: medicine, size: 74),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medicine.name(bengali),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 14.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        medicine.category.label(bengali),
                        if (medicine.packSize.isNotEmpty) medicine.packSize,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          medicine.price,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.tealDark,
                          ),
                        ),
                        if (medicine.prescriptionRequired)
                          StatusPill(
                            label: context.tr('Rx প্রয়োজন', 'Rx required'),
                            icon: Icons.assignment_outlined,
                            color: AppColors.coral,
                          ),
                        StatusPill(
                          label: context.tr('তালিকায় আছে', 'Listed'),
                          icon: Icons.check_circle_outline,
                          color: AppColors.teal,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (quantity == 0)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: Key('pharmacy-add-${medicine.id}'),
                onPressed: onAdd,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  backgroundColor: AppColors.tealSoft,
                  side: BorderSide(
                    color: AppColors.teal.withValues(alpha: 0.22),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(context.tr('কার্টে যোগ করুন', 'Add to cart')),
              ),
            )
          else
            Row(
              children: [
                IconButton.outlined(
                  key: Key('pharmacy-minus-${medicine.id}'),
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
                  child: Text(
                    '$quantity',
                    key: Key('pharmacy-qty-${medicine.id}'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                IconButton.filled(
                  key: Key('pharmacy-plus-${medicine.id}'),
                  onPressed: onPlus,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  constraints: const BoxConstraints.tightFor(
                    width: 38,
                    height: 38,
                  ),
                ),
                const Spacer(),
                Text(
                  context.tr('কার্টে আছে', 'In cart'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tealDark,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _MedicineDetailsSheet extends StatelessWidget {
  const _MedicineDetailsSheet({
    required this.medicine,
    required this.bengali,
    required this.quantity,
    required this.onAdd,
  });

  final RemoteMedicine medicine;
  final bool bengali;
  final int quantity;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final description = medicine.description(bengali);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _MedicineImage(medicine: medicine, size: 96, radius: 20),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          medicine.name(bengali),
                          key: const Key('pharmacy-details-name'),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontSize: 16.5),
                        ),
                        if (medicine.genericName.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            medicine.genericName,
                            style: const TextStyle(
                              fontSize: 11.5,
                              height: 1.45,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          medicine.price,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.tealDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusPill(
                    label: medicine.category.label(bengali),
                    icon: Icons.local_pharmacy_outlined,
                    color: AppColors.teal,
                  ),
                  if (medicine.packSize.isNotEmpty)
                    StatusPill(
                      label: medicine.packSize,
                      icon: Icons.inventory_2_outlined,
                      color: AppColors.lavender,
                    ),
                  StatusPill(
                    label: medicine.prescriptionRequired
                        ? context.tr(
                            'প্রেসক্রিপশন প্রয়োজন',
                            'Prescription required',
                          )
                        : context.tr(
                            'প্রেসক্রিপশন ছাড়া',
                            'No prescription needed',
                          ),
                    icon: Icons.assignment_outlined,
                    color: medicine.prescriptionRequired
                        ? AppColors.coral
                        : AppColors.teal,
                  ),
                  StatusPill(
                    label: context.tr('প্রকাশিত', 'Published'),
                    icon: Icons.verified_outlined,
                    color: AppColors.teal,
                  ),
                ],
              ),
              if (description != null) ...[
                const SizedBox(height: 16),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 16),
              GlassPanel(
                padding: const EdgeInsets.all(14),
                color: AppColors.surfaceAlt,
                shadow: const [],
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr(
                          'দাম ও তালিকা অ্যাডমিন প্যানেল থেকে সরাসরি আসে। স্টক, ডেলিভারি ও পেমেন্ট ফার্মেসি পার্টনার নিশ্চিত করবে। প্রেসক্রিপশন-ভিত্তিক ঔষধ রেজিস্টার্ড ফার্মেসি ছাড়া দেওয়া হয় না।',
                          'Name and price come directly from the Admin Panel catalogue. Stock, delivery and payment are confirmed by the pharmacy partner. Prescription medicines are dispensed only by a registered pharmacy.',
                        ),
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.55,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              GradientButton(
                onPressed: onAdd,
                child: Text(
                  quantity > 0
                      ? context.tr('আরও একটি যোগ করুন', 'Add one more')
                      : context.tr('কার্টে যোগ করুন', 'Add to cart'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CartSheet extends StatelessWidget {
  const _CartSheet({required this.bengali});

  final bool bengali;

  Future<void> _placeOrder(BuildContext context) async {
    final controller = context.read<PharmacyController>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(bengali ? 'অর্ডার নিশ্চিত করবেন?' : 'Confirm order?'),
        content: Text(
          bengali
              ? 'এই অর্ডারটি শুধু এই ডিভাইসে সংরক্ষিত হবে। পেমেন্ট নেওয়া হয় না এবং কোনো ফার্মেসিতে স্বয়ংক্রিয়ভাবে পাঠানো হয় না।'
              : 'This order is saved on this device only. No payment is taken and nothing is sent to a pharmacy automatically.',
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
    final messenger = ScaffoldMessenger.of(context);
    final order = await controller.placeOrder();
    if (order == null || !context.mounted) return;
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            bengali
                ? 'অর্ডার সংরক্ষিত হয়েছে — পেমেন্ট নেওয়া হয়নি, ফার্মেসিতে পাঠানো হয়নি।'
                : 'Order saved — no payment taken and nothing was sent to a pharmacy.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final lines = controller.lines;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('আপনার কার্ট', 'Your cart'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                StatusPill(
                  label: context.tr(
                    '${controller.totalItems}টি',
                    '${controller.totalItems} items',
                  ),
                  icon: Icons.shopping_bag_outlined,
                  color: AppColors.teal,
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (lines.isEmpty)
              GlassPanel(
                key: const Key('pharmacy-cart-empty'),
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    const Icon(
                      Icons.shopping_bag_outlined,
                      color: AppColors.faint,
                      size: 30,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr('কার্ট এখন খালি', 'Your cart is empty'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              )
            else ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: lines.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final line = lines[index];
                    final medicine = line.medicine;
                    return Row(
                      children: [
                        _MedicineImage(
                          medicine: medicine,
                          size: 46,
                          radius: 12,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                medicine.name(bengali),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatMinorUnits(
                                  line.subtotalCents,
                                  medicine.currency,
                                ),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.tealDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: Key('pharmacy-cart-minus-${medicine.id}'),
                          onPressed: () => controller.decrement(medicine.id),
                          icon: const Icon(Icons.remove_circle_outline, size: 20),
                        ),
                        Text(
                          '${line.quantity}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        IconButton(
                          key: Key('pharmacy-cart-plus-${medicine.id}'),
                          onPressed: () => controller.increment(medicine.id),
                          icon: const Icon(Icons.add_circle_outline, size: 20),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              GlassPanel(
                key: const Key('pharmacy-order-summary'),
                padding: const EdgeInsets.all(16),
                shadow: const [],
                color: AppColors.surfaceAlt,
                child: Column(
                  children: [
                    _SummaryRow(
                      label: context.tr('আইটেম', 'Items'),
                      value: '${controller.totalItems}',
                    ),
                    const SizedBox(height: 8),
                    _SummaryRow(
                      label: context.tr('সাবটোটাল', 'Subtotal'),
                      value: controller.subtotal,
                    ),
                    const SizedBox(height: 8),
                    _SummaryRow(
                      label: context.tr('ডেলিভারি', 'Delivery'),
                      value: context.tr('ফার্মেসি নির্ধারণ করবে', 'Set by pharmacy'),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1),
                    ),
                    _SummaryRow(
                      label: context.tr('মোট', 'Total'),
                      value: controller.subtotal,
                      emphasized: true,
                    ),
                  ],
                ),
              ),
              if (controller.prescriptionItemCount > 0) ...[
                const SizedBox(height: 12),
                _PrescriptionNote(
                  count: controller.prescriptionItemCount,
                  bengali: bengali,
                ),
              ],
              const SizedBox(height: 16),
              GradientButton(
                key: const Key('pharmacy-place-order'),
                onPressed: lines.isEmpty ? null : () => _placeOrder(context),
                child: Text(context.tr('অর্ডার সংরক্ষণ করুন', 'Save order')),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  context.tr(
                    'পেমেন্ট অ্যাপের ভেতরে নেওয়া হয় না।',
                    'Payment is not collected inside the app.',
                  ),
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.faint,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PrescriptionNote extends StatelessWidget {
  const _PrescriptionNote({required this.count, required this.bengali});

  final int count;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.all(13),
      color: AppColors.roseSoft,
      shadow: const [],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.assignment_outlined,
            size: 18,
            color: Color(0xFFAC4A55),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              bengali
                  ? '${count}টি ঔষধের প্রেসক্রিপশন প্রয়োজন। রেজিস্টার্ড ফার্মেসি প্রেসক্রিপশন যাচাই করে ঔষধ দেবে।'
                  : '$count item(s) require a prescription. A registered pharmacy will verify it before dispensing.',
              style: const TextStyle(
                fontSize: 11,
                height: 1.5,
                color: Color(0xFF8C3B44),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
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
              color: emphasized ? AppColors.ink : AppColors.muted,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: emphasized ? 14 : 12,
            fontWeight: FontWeight.w800,
            color: emphasized ? AppColors.tealDark : AppColors.ink,
          ),
        ),
      ],
    );
  }
}

class _OrdersSheet extends StatelessWidget {
  const _OrdersSheet({required this.bengali});

  final bool bengali;

  Future<void> _clear(BuildContext context) async {
    final controller = context.read<PharmacyController>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(bengali ? 'অর্ডার ইতিহাস মুছবেন?' : 'Clear order history?'),
        content: Text(
          bengali
              ? 'এই ডিভাইসে সংরক্ষিত সব অর্ডার মুছে যাবে।'
              : 'All orders stored on this device will be removed.',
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
    final orders = controller.orders;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('অর্ডার ইতিহাস', 'Order history'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (orders.isNotEmpty)
                  TextButton.icon(
                    key: const Key('pharmacy-clear-orders'),
                    onPressed: () => _clear(context),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(context.tr('মুছুন', 'Clear')),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (orders.isEmpty)
              GlassPanel(
                padding: const EdgeInsets.all(20),
                child: Text(
                  context.tr('এখনো কোনো অর্ডার নেই।', 'No orders yet.'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: orders.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) =>
                      _OrderCard(order: orders[index], bengali: bengali),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.bengali});

  final PharmacyOrder order;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<PharmacyController>();
    final names = order.lines
        .map((line) {
          final name = controller.medicineById(line.medicineId)?.name(bengali);
          final label = name ?? (bengali ? 'অপ্রকাশিত ঔষধ' : 'Unpublished medicine');
          return bengali
              ? '$label × ${line.quantity}'
              : '$label × ${line.quantity}';
        })
        .join(', ');
    return GlassPanel(
      padding: const EdgeInsets.all(16),
      radius: 20,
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
                color: const Color(0xFF8A6420),
              ),
            ],
          ),
          const SizedBox(height: 10),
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
              '${order.itemCount}টি আইটেম · ${order.total} · শুধু ডিভাইসে সংরক্ষিত',
              '${order.itemCount} items · ${order.total} · stored on this device only',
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

class _CartBar extends StatelessWidget {
  const _CartBar({
    required this.count,
    required this.subtotal,
    required this.enabled,
    required this.onOpen,
  });

  final int count;
  final String subtotal;
  final bool enabled;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.line)),
        boxShadow: AppShadows.nav,
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.tealSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.teal.withValues(alpha: 0.18),
                ),
              ),
              child: const Icon(
                Icons.shopping_bag_outlined,
                size: 22,
                color: AppColors.tealDark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    enabled
                        ? context.tr('$countটি আইটেম', '$count items')
                        : context.tr('কার্ট খালি', 'Cart is empty'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  if (enabled)
                    Text(
                      subtotal,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tealDark,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: const Key('pharmacy-open-cart-button'),
              onPressed: enabled ? onOpen : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              child: Text(context.tr('কার্ট দেখুন', 'View cart')),
            ),
          ],
        ),
      ),
    );
  }
}

class _PharmacyNotice extends StatelessWidget {
  const _PharmacyNotice();

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.all(15),
      radius: 18,
      color: AppColors.surfaceAlt,
      shadow: const [],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.health_and_safety_outlined,
            size: 18,
            color: AppColors.muted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.tr(
                'ঔষধ, দাম ও প্রেসক্রিপশন তথ্য অ্যাডমিন প্যানেল থেকে সরাসরি আসে। কোনো ডোজ বা চিকিৎসা পরামর্শ এখানে দেওয়া হয় না; সন্দেহ হলে চিকিৎসকের পরামর্শ নিন।',
                'Medicine, price and prescription data come directly from the Admin Panel. No dosing or treatment advice is given here; consult a doctor when unsure.',
              ),
              style: const TextStyle(
                fontSize: 10.5,
                height: 1.5,
                color: AppColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
