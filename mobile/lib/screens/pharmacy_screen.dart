import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../data/pharmacy_controller.dart';
import '../data/remote_content.dart';
import '../data/remote_content_controller.dart';
import 'pharmacy/checkout_page.dart';
import 'pharmacy/medicine_details_page.dart';
import 'pharmacy/order_tracking_page.dart';
import 'pharmacy/pharmacy_ui.dart';

/// RelaxMet Pharmacy.
///
/// Dark-navy commercial pharmacy experience: Home, Categories, Cart and Orders,
/// with Medicine details, Checkout and Order tracking pushed on top. Every
/// medicine and price comes from the Firestore `medicines` collection that the
/// Admin Panel writes to — nothing is hardcoded and no price is invented.
class PharmacyScreen extends StatefulWidget {
  const PharmacyScreen({super.key});

  @override
  State<PharmacyScreen> createState() => _PharmacyScreenState();
}

class _PharmacyScreenState extends State<PharmacyScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final remote = context.watch<RemoteContentController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';

    return Scaffold(
      key: const Key('pharmacy-screen'),
      backgroundColor: PharmacyColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _TopBar(
              tab: _tab,
              cartCount: controller.totalItems,
              onBack: _tab == 0
                  ? () => Navigator.of(context).maybePop()
                  : () => setState(() => _tab = 0),
              onCart: () => setState(() => _tab = 2),
            ),
            if (remote.isUsingCachedContent)
              _OfflineBanner(
                onRetry: () =>
                    context.read<RemoteContentController>().retry(),
              ),
            Expanded(
              child: switch (_tab) {
                0 => _HomeTab(
                  bengali: bengali,
                  loading: controller.isLoading ||
                      (controller.catalogueEmpty && remote.isLoading),
                  hasError:
                      controller.catalogueEmpty && remote.error != null,
                  onRetry: () =>
                      context.read<RemoteContentController>().retry(),
                  onOpenCategories: () => setState(() => _tab = 1),
                  onOpenAll: () => _openAllMedicines(context),
                  onOpenCart: () => setState(() => _tab = 2),
                ),
                1 => _CategoriesTab(
                  bengali: bengali,
                  loading: controller.isLoading ||
                      (controller.catalogueEmpty && remote.isLoading),
                  onOpenAll: _openAllMedicines,
                ),
                2 => PharmacyCartTab(
                  bengali: bengali,
                  onCheckout: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CheckoutPage(),
                    ),
                  ),
                  onBrowse: () => setState(() => _tab = 1),
                ),
                _ => _OrdersTab(bengali: bengali),
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: _BottomNav(
        index: _tab,
        cartCount: controller.totalItems,
        onSelect: (index) => setState(() => _tab = index),
      ),
    );
  }

  Future<void> _openAllMedicines(
    BuildContext context, {
    MedicineCategory? category,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AllMedicinesPage(initialCategory: category),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.tab,
    required this.cartCount,
    required this.onBack,
    required this.onCart,
  });

  final int tab;
  final int cartCount;
  final VoidCallback onBack;
  final VoidCallback onCart;

  static const _titles = [
    ('ফার্মেসি', 'Pharmacy'),
    ('ক্যাটাগরি', 'Medicine Categories'),
    ('আমার কার্ট', 'My Cart'),
    ('অর্ডার', 'Orders'),
  ];

  @override
  Widget build(BuildContext context) {
    final title = _titles[tab];
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            visualDensity: VisualDensity.compact,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 17,
              color: PharmacyColors.ink,
            ),
          ),
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: PharmacyColors.green.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: PharmacyColors.green.withValues(alpha: 0.35),
              ),
            ),
            child: const Icon(
              Icons.spa_rounded,
              size: 17,
              color: PharmacyColors.green,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(title.$1, title.$2),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: PharmacyColors.ink,
                  ),
                ),
                if (tab == 0)
                  const Text(
                    'Relax Your Mind',
                    style: TextStyle(
                      fontSize: 8.5,
                      letterSpacing: 0.3,
                      color: PharmacyColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: context.trRead('নোটিফিকেশন', 'Notifications'),
            onPressed: () {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(
                      context.trRead(
                        'নতুন কোনো ঘোষণা নেই।',
                        'No new announcements.',
                      ),
                    ),
                    duration: const Duration(seconds: 2),
                  ),
                );
            },
            icon: const Icon(
              Icons.notifications_none_rounded,
              size: 20,
              color: PharmacyColors.ink,
            ),
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                key: const Key('pharmacy-open-cart'),
                visualDensity: VisualDensity.compact,
                tooltip: context.trRead('কার্ট', 'Cart'),
                onPressed: onCart,
                icon: const Icon(
                  Icons.shopping_cart_outlined,
                  size: 20,
                  color: PharmacyColors.ink,
                ),
              ),
              if (cartCount > 0)
                Positioned(
                  right: 2,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: PharmacyColors.green,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '$cartCount',
                      key: const Key('pharmacy-cart-count'),
                      style: const TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF04170C),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('pharmacy-offline'),
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: PharmacyColors.amber.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: PharmacyColors.amber.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 15,
            color: PharmacyColors.amber,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.tr(
                'অফলাইন — সংরক্ষিত তালিকা দেখানো হচ্ছে।',
                'Offline — showing the saved catalogue.',
              ),
              style: const TextStyle(
                fontSize: 9.5,
                color: Color(0xFFFFDB9A),
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: PharmacyColors.amber,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(0, 26),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              context.tr('রিফ্রেশ', 'Refresh'),
              style: const TextStyle(fontSize: 9.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({
    required this.bengali,
    required this.loading,
    required this.hasError,
    required this.onRetry,
    required this.onOpenCategories,
    required this.onOpenAll,
    required this.onOpenCart,
  });

  final bool bengali;
  final bool loading;
  final bool hasError;
  final VoidCallback onRetry;
  final VoidCallback onOpenCategories;
  final VoidCallback onOpenAll;
  final VoidCallback onOpenCart;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    if (loading) {
      return const Center(
        child: CircularProgressIndicator(color: PharmacyColors.green),
      );
    }
    if (hasError) {
      return _ErrorState(onRetry: onRetry);
    }
    if (controller.catalogueEmpty) {
      return _EmptyState(onRetry: onRetry);
    }

    final categories = _categoriesPresent(controller);
    final preview = controller.medicines.take(8).toList(growable: false);

    return ListView(
      key: const Key('pharmacy-list'),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 22),
      children: [
        _HeroBanner(onShopNow: onOpenAll),
        const SizedBox(height: 12),
        _SearchLauncher(onTap: onOpenAll),
        const SizedBox(height: 14),
        SizedBox(
          height: 78,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final category in categories.take(5))
                _QuickCategory(
                  category: category,
                  bengali: bengali,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          AllMedicinesPage(initialCategory: category),
                    ),
                  ),
                ),
              _QuickCategory(
                label: context.tr('আরও', 'More'),
                icon: Icons.grid_view_rounded,
                color: PharmacyColors.muted,
                onTap: onOpenCategories,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('সব ঔষধ', 'All Medicines'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: PharmacyColors.ink,
                ),
              ),
            ),
            TextButton(
              key: const Key('pharmacy-see-all'),
              onPressed: onOpenAll,
              style: TextButton.styleFrom(
                foregroundColor: PharmacyColors.blue,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                children: [
                  Text(
                    context.tr('সব দেখুন', 'See All'),
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.arrow_forward_rounded, size: 13),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 238,
          ),
          itemCount: preview.length,
          itemBuilder: (context, index) {
            final medicine = preview[index];
            return MedicineGridCard(
              medicine: medicine,
              quantity: controller.quantityOf(medicine.id),
              bengali: bengali,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MedicineDetailsPage(medicine: medicine),
                ),
              ),
              onAdd: () {
                controller.increment(medicine.id);
                _addedToCart(context);
              },
              onMinus: () => controller.decrement(medicine.id),
              onPlus: () => controller.increment(medicine.id),
            );
          },
        ),
        const SizedBox(height: 14),
        _GenuineBanner(onTap: onOpenCategories),
        const SizedBox(height: 10),
        Center(
          child: TextButton.icon(
            onPressed: onOpenCart,
            style: TextButton.styleFrom(
              foregroundColor: PharmacyColors.muted,
            ),
            icon: const Icon(Icons.shopping_bag_outlined, size: 14),
            label: Text(
              context.tr(
                '${controller.totalItems}টি আইটেম · ${controller.subtotal}',
                '${controller.totalItems} items · ${controller.subtotal}',
              ),
              style: const TextStyle(fontSize: 10),
            ),
          ),
        ),
      ],
    );
  }

  static List<MedicineCategory> _categoriesPresent(
    PharmacyController controller,
  ) {
    final present = {
      for (final medicine in controller.medicines) medicine.category,
    };
    return [
      for (final category in MedicineCategory.values)
        if (present.contains(category)) category,
    ];
  }
}

void _addedToCart(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          context.trRead('কার্টে যোগ হয়েছে', 'Added to cart'),
          style: const TextStyle(fontSize: 12),
        ),
      ),
    );
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.onShopNow});

  final VoidCallback onShopNow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2456D8), Color(0xFF12306F)],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('সুস্থ থাকুন\nসুস্থ থাকুন', 'Stay well,\nstay healthy'),
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr(
                    'RelaxMet Pharmacy\nAlways With You',
                    'RelaxMet Pharmacy\nAlways With You',
                  ),
                  style: const TextStyle(
                    fontSize: 9.5,
                    height: 1.5,
                    color: Color(0xFFD3E0FF),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 32,
                  child: FilledButton(
                    key: const Key('pharmacy-shop-now'),
                    onPressed: onShopNow,
                    style: FilledButton.styleFrom(
                      backgroundColor: PharmacyColors.green,
                      foregroundColor: const Color(0xFF04170C),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Text(context.tr('কিনুন', 'Shop Now')),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: const [
                Icon(
                  Icons.medication_liquid_rounded,
                  size: 44,
                  color: Colors.white,
                ),
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: Icon(
                    Icons.verified_rounded,
                    size: 20,
                    color: PharmacyColors.green,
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

class _SearchLauncher extends StatelessWidget {
  const _SearchLauncher({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('pharmacy-search-launcher'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: PharmacyColors.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: PharmacyColors.line),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              size: 18,
              color: PharmacyColors.muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.tr('ঔষধ খুঁজুন...', 'Search medicine...'),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: PharmacyColors.faint,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickCategory extends StatelessWidget {
  const _QuickCategory({
    this.category,
    this.label,
    required this.onTap,
    this.icon,
    this.color,
    this.bengali = true,
  });

  final MedicineCategory? category;
  final String? label;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final tone = color ??
        (category == null
            ? PharmacyColors.muted
            : pharmacyCategoryColor(category!));
    final glyph = icon ??
        (category == null ? Icons.medication_rounded : pharmacyCategoryIcon(category!));
    final text = label ??
        (category == null ? '' : category!.label(bengali));
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 66,
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: PharmacyColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PharmacyColors.line),
                ),
                child: Icon(glyph, size: 20, color: tone),
              ),
              const SizedBox(height: 5),
              Text(
                text,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 8.5,
                  height: 1.25,
                  color: PharmacyColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GenuineBanner extends StatelessWidget {
  const _GenuineBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF14743E), Color(0xFF1FA35A)],
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.verified_user_rounded,
              size: 34,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('১০০% আসল ঔষধ', '100% Genuine Medicine'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    context.tr(
                      'অ্যাডমিন প্যানেলের যাচাইকৃত ফার্মেসি তালিকা',
                      'Verified pharmacy catalogue from the Admin Panel',
                    ),
                    style: const TextStyle(
                      fontSize: 9,
                      height: 1.4,
                      color: Color(0xFFD8F5E3),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 13,
              color: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoriesTab extends StatelessWidget {
  const _CategoriesTab({
    required this.bengali,
    required this.loading,
    required this.onOpenAll,
  });

  final bool bengali;
  final bool loading;
  final void Function(BuildContext context, {MedicineCategory? category})
      onOpenAll;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final counts = <MedicineCategory, int>{};
    for (final medicine in controller.medicines) {
      counts.update(medicine.category, (value) => value + 1, ifAbsent: () => 1);
    }
    final categories = [
      for (final category in MedicineCategory.values)
        if (counts.containsKey(category)) category,
    ];

    return ListView(
      key: const Key('pharmacy-categories-tab'),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 22),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2456D8), Color(0xFF102B63)],
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(
                        'আপনার প্রিয় ফার্মেসি\nএখন আরো সুবিধাজনক',
                        'Your favourite pharmacy,\nnow even easier',
                      ),
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'RelaxMet Pharmacy',
                      style: TextStyle(
                        fontSize: 9.5,
                        color: Color(0xFFD3E0FF),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.local_pharmacy_rounded,
                size: 46,
                color: Colors.white70,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: PharmacyColors.green),
            ),
          )
        else if (categories.isEmpty)
          Text(
            context.tr(
              'এখনো কোনো ঔষধ প্রকাশিত হয়নি।',
              'No medicines published yet.',
            ),
            style: const TextStyle(fontSize: 11, color: PharmacyColors.muted),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 9,
              mainAxisSpacing: 9,
              mainAxisExtent: 84,
            ),
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final category = categories[index];
              final color = pharmacyCategoryColor(category);
              return InkWell(
                key: Key('pharmacy-category-${category.name}'),
                onTap: () => onOpenAll(context, category: category),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  decoration: BoxDecoration(
                    color: PharmacyColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: PharmacyColors.line),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        pharmacyCategoryIcon(category),
                        size: 22,
                        color: color,
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          category.label(bengali),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 8.5,
                            height: 1.25,
                            color: PharmacyColors.muted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${counts[category]}',
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 16),
        _GenuineBanner(
          onTap: () => onOpenAll(context),
        ),
      ],
    );
  }
}

/// Full catalogue with search and filters. Pushed from Home/Categories.
class AllMedicinesPage extends StatefulWidget {
  const AllMedicinesPage({super.key, this.initialCategory});

  final MedicineCategory? initialCategory;

  @override
  State<AllMedicinesPage> createState() => _AllMedicinesPageState();
}

class _AllMedicinesPageState extends State<AllMedicinesPage> {
  final _searchController = TextEditingController();
  late MedicineCategory? _category = widget.initialCategory;
  bool _rxOnly = false;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final present = <MedicineCategory>{
      for (final medicine in controller.medicines) medicine.category,
    };
    final categories = [
      for (final category in MedicineCategory.values)
        if (present.contains(category)) category,
    ];
    final visible = controller.medicines.where((medicine) {
      if (_category != null && medicine.category != _category) return false;
      if (_rxOnly && !medicine.prescriptionRequired) return false;
      return medicine.matches(_query);
    }).toList(growable: false);

    return Scaffold(
      backgroundColor: PharmacyColors.background,
      appBar: AppBar(
        backgroundColor: PharmacyColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: PharmacyColors.ink,
        title: Text(
          context.tr('সব ঔষধ', 'All Medicines'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        key: const Key('pharmacy-all-medicines'),
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 22),
        children: [
          TextField(
            key: const Key('pharmacy-search'),
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            autofocus: false,
            style: const TextStyle(fontSize: 12, color: PharmacyColors.ink),
            cursorColor: PharmacyColors.blue,
            decoration: InputDecoration(
              hintText: context.tr('ঔষধ খুঁজুন...', 'Search medicine...'),
              hintStyle: const TextStyle(
                fontSize: 11.5,
                color: PharmacyColors.faint,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 18,
                color: PharmacyColors.muted,
              ),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      key: const Key('pharmacy-search-clear'),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close_rounded, size: 16),
                      color: PharmacyColors.muted,
                    ),
              filled: true,
              fillColor: PharmacyColors.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: const BorderSide(color: PharmacyColors.line),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: const BorderSide(color: PharmacyColors.blue),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 30,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChip(
                  label: context.tr('সব', 'All'),
                  selected: _category == null && !_rxOnly,
                  onTap: () => setState(() {
                    _category = null;
                    _rxOnly = false;
                  }),
                  key: const Key('pharmacy-filter-all'),
                ),
                _FilterChip(
                  label: context.tr('প্রেসক্রিপশন', 'Rx Only'),
                  selected: _rxOnly,
                  onTap: () => setState(() => _rxOnly = !_rxOnly),
                  key: const Key('pharmacy-filter-rx'),
                ),
                for (final category in categories)
                  _FilterChip(
                    label: category.label(bengali),
                    selected: _category == category,
                    onTap: () => setState(
                      () => _category = _category == category ? null : category,
                    ),
                    key: Key('pharmacy-filter-${category.name}'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr(
              '${visible.length}টি ঔষধ পাওয়া গেছে',
              '${visible.length} medicines found',
            ),
            style: const TextStyle(
              fontSize: 9.5,
              color: PharmacyColors.faint,
            ),
          ),
          const SizedBox(height: 8),
          if (visible.isEmpty)
            Container(
              key: const Key('pharmacy-no-results'),
              padding: const EdgeInsets.symmetric(vertical: 44),
              decoration: BoxDecoration(
                color: PharmacyColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: PharmacyColors.line),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.search_off_rounded,
                    size: 28,
                    color: PharmacyColors.faint,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.tr(
                      'এই ফিল্টারে কোনো ঔষধ নেই।',
                      'No medicine matches these filters.',
                    ),
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: PharmacyColors.muted,
                    ),
                  ),
                ],
              ),
            )
          else
            for (final medicine in visible)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: MedicineListCard(
                  medicine: medicine,
                  quantity: controller.quantityOf(medicine.id),
                  bengali: bengali,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MedicineDetailsPage(medicine: medicine),
                    ),
                  ),
                  onAdd: () {
                    controller.increment(medicine.id);
                    _addedToCart(context);
                  },
                  onMinus: () => controller.decrement(medicine.id),
                  onPlus: () => controller.increment(medicine.id),
                ),
              ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? PharmacyColors.blue : PharmacyColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? PharmacyColors.blue : PharmacyColors.line,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : PharmacyColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _OrdersTab extends StatelessWidget {
  const _OrdersTab({required this.bengali});

  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PharmacyController>();
    final orders = controller.orders;
    return ListView(
      key: const Key('pharmacy-orders-tab'),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 22),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('অর্ডার ইতিহাস', 'Order history'),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PharmacyColors.muted,
                ),
              ),
            ),
            if (orders.isNotEmpty)
              TextButton.icon(
                key: const Key('pharmacy-clear-orders'),
                onPressed: () => _clear(context),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFFF8A8D),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.delete_outline, size: 15),
                label: Text(
                  context.tr('মুছুন', 'Clear'),
                  style: const TextStyle(fontSize: 10),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (orders.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 46),
            decoration: BoxDecoration(
              color: PharmacyColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PharmacyColors.line),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.receipt_long_outlined,
                  size: 32,
                  color: PharmacyColors.faint,
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('এখনো কোনো অর্ডার নেই', 'No orders yet'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PharmacyColors.muted,
                  ),
                ),
              ],
            ),
          )
        else
          for (final order in orders)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: InkWell(
                key: Key('pharmacy-order-${order.id}'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => OrderTrackingPage(order: order),
                  ),
                ),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: PharmacyColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: PharmacyColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              order.id,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: PharmacyColors.ink,
                              ),
                            ),
                          ),
                          PharmacyPill(
                            label: context.tr('সংরক্ষিত', 'Saved'),
                            color: PharmacyColors.green,
                            icon: Icons.check_circle_outline,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${pharmacyDate(order.placedAt, bengali)} · '
                        '${context.tr('${order.itemCount}টি আইটেম', '${order.itemCount} items')}',
                        style: const TextStyle(
                          fontSize: 9.5,
                          color: PharmacyColors.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        order.lines
                            .map((line) {
                              final name =
                                  controller.medicineById(line.medicineId)?.name(bengali);
                              return '${name ?? line.medicineId} × ${line.quantity}';
                            })
                            .join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 9.5,
                          color: PharmacyColors.faint,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          PriceTag(amount: order.total, fontSize: 13),
                          const Spacer(),
                          Text(
                            context.tr('ট্র্যাকিং দেখুন', 'View tracking'),
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: PharmacyColors.blue,
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 10,
                            color: PharmacyColors.blue,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Future<void> _clear(BuildContext context) async {
    final controller = context.read<PharmacyController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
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
              backgroundColor: PharmacyColors.red,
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
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.index,
    required this.cartCount,
    required this.onSelect,
  });

  final int index;
  final int cartCount;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String, Key)>[
      (
        Icons.home_rounded,
        context.tr('হোম', 'Home'),
        context.trRead('হোম', 'Home'),
        const Key('pharmacy-tab-home'),
      ),
      (
        Icons.grid_view_rounded,
        context.tr('ক্যাটাগরি', 'Categories'),
        context.trRead('ক্যাটাগরি', 'Categories'),
        const Key('pharmacy-tab-categories'),
      ),
      (
        Icons.shopping_cart_rounded,
        context.tr('কার্ট', 'Cart'),
        context.trRead('কার্ট', 'Cart'),
        const Key('pharmacy-tab-cart'),
      ),
      (
        Icons.receipt_long_rounded,
        context.tr('অর্ডার', 'Orders'),
        context.trRead('অর্ডার', 'Orders'),
        const Key('pharmacy-tab-orders'),
      ),
    ];
    return Container(
      decoration: const BoxDecoration(
        color: PharmacyColors.surface,
        border: Border(top: BorderSide(color: PharmacyColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    key: items[i].$4,
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              items[i].$1,
                              size: 20,
                              color: i == index
                                  ? PharmacyColors.blue
                                  : PharmacyColors.faint,
                            ),
                            if (i == 2 && cartCount > 0)
                              Positioned(
                                right: -8,
                                top: -5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: PharmacyColors.green,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '$cartCount',
                                    style: const TextStyle(
                                      fontSize: 7.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF04170C),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          items[i].$2,
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: i == index
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: i == index
                                ? PharmacyColors.blue
                                : PharmacyColors.faint,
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

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 34,
              color: PharmacyColors.muted,
            ),
            const SizedBox(height: 12),
            Text(
              context.tr(
                'ঔষধ তালিকা আনা যায়নি',
                'Could not load the medicine catalogue',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: PharmacyColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr(
                'ইন্টারনেট সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।',
                'Check the internet connection and try again.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                height: 1.5,
                color: PharmacyColors.muted,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('pharmacy-retry'),
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: PharmacyColors.blue,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(
                context.tr('আবার চেষ্টা', 'Try again'),
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          key: const Key('pharmacy-empty'),
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.medication_outlined,
              size: 34,
              color: PharmacyColors.muted,
            ),
            const SizedBox(height: 12),
            Text(
              context.tr('এখনো কোনো ঔষধ প্রকাশিত হয়নি', 'No medicines published yet'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: PharmacyColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr(
                'অ্যাডমিন প্যানেলে ঔষধ যোগ করে Published রাখলে এখানে দেখা যাবে।',
                'Medicines added in the Admin Panel and marked Published appear here.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                height: 1.5,
                color: PharmacyColors.muted,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: PharmacyColors.blue,
                side: const BorderSide(color: PharmacyColors.blue),
              ),
              child: Text(
                context.tr('রিফ্রেশ', 'Refresh'),
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
