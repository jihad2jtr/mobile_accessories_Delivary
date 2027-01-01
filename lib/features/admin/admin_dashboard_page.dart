import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/user_models.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// لوحة الإدارة: الهوية التنفيذية الفاخرة (Executive Matte & Gold).
class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(dashboardStatsProvider);

    return AppShell(
      title: 'اللوحة',
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardStatsProvider);
          await ref.read(dashboardStatsProvider.future);
        },
        child: statsAsync.when(
          loading: () => const LoadingView(message: 'جاري تحميل المؤشرات'),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(dashboardStatsProvider),
          ),
          data: (stats) => ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 104),
            children: [
              _SalesSummaryCard(
                stats: stats,
                onSearchTap: () => _openGlobalSearch(context),
              ),
              const SizedBox(height: 22),
              const _QuickSectionsHeader(),
              const SizedBox(height: 12),
              _QuickGrid(stats: stats),
            ],
          ),
        ),
      ),
    );
  }

  void _openGlobalSearch(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.ofSurface(context),
      builder: (_) => const _GlobalQuickSearchSheet(),
    );
  }
}

/// Compact sales summary with the operational counters in one card.
class _SalesSummaryCard extends StatelessWidget {
  const _SalesSummaryCard({required this.stats, required this.onSearchTap});

  final DashboardStats stats;
  final VoidCallback onSearchTap;

  @override
  Widget build(BuildContext context) {
    final hasLowStock = stats.lowStockProducts > 0;

    return Container(
      key: const Key('admin-sales-summary-card'),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: AppColors.ofBorder(context), width: 1),
        boxShadow: AppShadows.subtle,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.borderMd,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 3,
                decoration: const BoxDecoration(
                  gradient: AppColors.primaryGradient,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_outlined,
                        color: AppColors.primary,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'مبيعات اليوم',
                        style: TextStyle(
                          color: AppColors.ofTextSecondary(context),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          Fmt.moneyWithCurrency(stats.todaySalesTotal),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: AppColors.ofTextPrimary(context),
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'البحث السريع',
                        onPressed: onSearchTap,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 30,
                          height: 30,
                        ),
                        icon: Icon(
                          Icons.search_rounded,
                          color: AppColors.ofTextSecondary(context),
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Divider(color: AppColors.ofBorder(context), height: 1),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: _SalesMetricItem(
                          icon: Icons.receipt_long_outlined,
                          label: 'فواتير جديدة',
                          value: '${stats.newInvoices}',
                        ),
                      ),
                      Expanded(
                        child: _SalesMetricItem(
                          icon: Icons.route_outlined,
                          label: 'رحلات مفتوحة',
                          value: '${stats.openRoutes}',
                        ),
                      ),
                      Expanded(
                        child: _SalesMetricItem(
                          icon: Icons.storefront_rounded,
                          label: 'المحلات',
                          value: '${stats.shops}',
                          onTap: () => context.push('/shops'),
                        ),
                      ),
                      Expanded(
                        child: _SalesMetricItem(
                          icon: Icons.people_alt_rounded,
                          label: 'المندوبون',
                          value: '${stats.distributors}',
                          onTap: () => context.push('/users'),
                        ),
                      ),
                      Expanded(
                        child: _SalesMetricItem(
                          icon: hasLowStock
                              ? Icons.warning_amber_rounded
                              : Icons.check_circle_outline_rounded,
                          label: 'أصناف منخفضة',
                          value: '${stats.lowStockProducts}',
                          accent: hasLowStock
                              ? AppColors.ofDanger(context)
                              : AppColors.ofSuccess(context),
                          onTap: () => context.go('/central-stock'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalesMetricItem extends StatelessWidget {
  const _SalesMetricItem({
    required this.icon,
    required this.label,
    required this.value,
    this.accent,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = accent ?? AppColors.primary;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 13),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.ofTextPrimary(context),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              height: 1.1,
              color: AppColors.ofTextSecondary(context),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;

    return Material(
      color: AppColors.transparent,
      borderRadius: AppRadius.borderSm,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        borderRadius: AppRadius.borderSm,
        child: content,
      ),
    );
  }
}

/// عنوان قسم "الأقسام / التحكم السريع" مع خط عمودي ذهبي قصير
class _QuickSectionsHeader extends StatelessWidget {
  const _QuickSectionsHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 30,
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'الأقسام',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.ofTextPrimary(context),
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'التحكم السريع',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.ofMuted(context),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// شبكة الأقسام الرئيسية
class _QuickGrid extends ConsumerWidget {
  const _QuickGrid({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadChats =
        ref.watch(unreadChatCountProvider(false)).valueOrNull ?? 0;
    final items = <_QuickGridItemData>[
      // الصف الأول: الأسطول | الخريطة الحية | المحلات
      _QuickGridItemData(
        icon: Icons.local_shipping_outlined,
        label: 'الأسطول',
        color: AppColors.sky,
        badge: stats.openRoutes > 0 ? stats.openRoutes : null,
        onTap: () => context.go('/fleet'),
      ),
      _QuickGridItemData(
        icon: Icons.map_outlined,
        label: 'الخريطة الحية',
        color: AppColors.sky,
        onTap: () => context.push('/live-map'),
      ),
      _QuickGridItemData(
        icon: Icons.storefront_outlined,
        label: 'المحلات',
        color: AppColors.primary,
        subtitle: '${stats.shops} محل',
        onTap: () => context.push('/shops'),
      ),
      // الصف الثاني: المخزن العام | المنتجات | حركات المخزون
      _QuickGridItemData(
        icon: Icons.warehouse_outlined,
        label: 'المخزن العام',
        color: AppColors.teal,
        badge: stats.lowStockProducts > 0 ? stats.lowStockProducts : null,
        onTap: () => context.go('/central-stock'),
      ),
      _QuickGridItemData(
        icon: Icons.inventory_2_outlined,
        label: 'المنتجات',
        color: AppColors.coral,
        badge: stats.products > 0 ? stats.products : null,
        subtitle: '${stats.products} صنف',
        onTap: () => context.push('/products'),
      ),
      _QuickGridItemData(
        icon: Icons.smartphone_outlined,
        label: 'الجوالات',
        color: AppColors.primary,
        subtitle: 'الأسعار والمواصفات',
        onTap: () => context.push('/phones'),
      ),
      _QuickGridItemData(
        icon: Icons.swap_vert_circle_outlined,
        label: 'حركات المخزون',
        color: AppColors.primary,
        onTap: () => context.push('/stock-movements'),
      ),
      // الصف الثالث: الفواتير | المصروفات | العروض
      _QuickGridItemData(
        icon: Icons.receipt_long_outlined,
        label: 'الفواتير',
        color: AppColors.primary,
        badge: stats.newInvoices > 0 ? stats.newInvoices : null,
        onTap: () => context.go('/orders'),
      ),
      _QuickGridItemData(
        icon: Icons.account_balance_wallet_outlined,
        label: 'المصروفات',
        color: AppColors.coral,
        onTap: () => context.push('/expenses'),
      ),
      _QuickGridItemData(
        icon: Icons.local_offer_outlined,
        label: 'العروض',
        color: AppColors.coral,
        subtitle: 'صور وكميات وفاتورة',
        onTap: () => context.push('/offers'),
      ),
      _QuickGridItemData(
        icon: Icons.forum_outlined,
        label: 'محادثات العملاء',
        color: AppColors.sky,
        badge: unreadChats > 0 ? unreadChats : null,
        subtitle: 'شات وفواتير',
        onTap: () => context.push('/chats'),
      ),
      _QuickGridItemData(
        icon: Icons.newspaper_rounded,
        label: 'الأخبار والمنشورات',
        color: AppColors.coral,
        subtitle: 'منشورات وعروض',
        onTap: () => context.push('/admin-posts'),
      ),
      _QuickGridItemData(
        icon: Icons.campaign_outlined,
        label: 'إشعارات عامة',
        color: AppColors.primary,
        subtitle: 'إشعارات بالصور',
        onTap: () => context.push('/broadcast-notifications'),
      ),
      // الصف الرابع: المستخدمون | واتساب الدخول
      _QuickGridItemData(
        icon: Icons.people_outline_rounded,
        label: 'المستخدمون',
        color: AppColors.teal,
        badge: stats.distributors > 0 ? stats.distributors : null,
        subtitle: '${stats.distributors} مستخدم',
        onTap: () => context.push('/users'),
      ),
      _QuickGridItemData(
        icon: Icons.chat_outlined,
        label: 'واتساب الدخول',
        color: AppColors.success,
        subtitle: 'رقم طلب الحساب',
        onTap: () => context.push('/whatsapp-settings'),
      ),
      _QuickGridItemData(
        icon: Icons.currency_exchange_rounded,
        label: 'العملة والصرف',
        color: AppColors.primary,
        subtitle: 'الافتراضية والتقريب',
        onTap: () => context.push('/exchange-rate'),
      ),
      _QuickGridItemData(
        icon: Icons.verified_user_outlined,
        label: 'الضمان',
        color: AppColors.teal,
        subtitle: 'ضمان المنتجات',
        onTap: () => context.push('/warranties'),
      ),
      _QuickGridItemData(
        icon: Icons.system_update_rounded,
        label: 'إدارة التحديثات',
        color: AppColors.primary,
        subtitle: 'تحديث التطبيق',
        onTap: () => context.push('/app-updates'),
      ),
      _QuickGridItemData(
        icon: Icons.view_carousel_outlined,
        label: 'صفحات العميل',
        color: AppColors.info,
        subtitle: 'إضافة وتخصيص',
        onTap: () => context.push('/customer-pages-settings'),
      ),
    ];

    return GridView.builder(
      itemCount: items.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.88,
      ),
      itemBuilder: (context, i) => SectionGridCard(
        icon: items[i].icon,
        label: items[i].label,
        color: items[i].color,
        badge: items[i].badge,
        subtitle: items[i].subtitle,
        onTap: items[i].onTap,
      ),
    );
  }
}

class _QuickGridItemData {
  const _QuickGridItemData({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.primary,
    this.badge,
    this.subtitle,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final int? badge;
  final String? subtitle;
}

/// نافذة البحث الشامل السريع من الشاشة الرئيسية
class _GlobalQuickSearchSheet extends ConsumerStatefulWidget {
  const _GlobalQuickSearchSheet();

  @override
  ConsumerState<_GlobalQuickSearchSheet> createState() =>
      _GlobalQuickSearchSheetState();
}

class _GlobalQuickSearchSheetState
    extends ConsumerState<_GlobalQuickSearchSheet> {
  final _ctrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final products = ref.watch(productsProvider).valueOrNull ?? const [];
    final shops = ref.watch(shopsProvider).valueOrNull ?? const [];
    final invoices = ref.watch(allInvoicesProvider).valueOrNull ?? const [];

    final matchedProducts = q.isEmpty
        ? const []
        : products
              .where(
                (p) =>
                    p.name.toLowerCase().contains(q) ||
                    (p.sku ?? '').toLowerCase().contains(q) ||
                    (p.barcode ?? '').toLowerCase().contains(q),
              )
              .take(5)
              .toList();

    final matchedShops = q.isEmpty
        ? const []
        : shops
              .where(
                (s) =>
                    s.name.toLowerCase().contains(q) ||
                    (s.area ?? '').toLowerCase().contains(q),
              )
              .take(5)
              .toList();

    final matchedInvoices = q.isEmpty
        ? const []
        : invoices
              .where(
                (i) =>
                    i.numberLabel.toLowerCase().contains(q) ||
                    (i.shopName ?? '').toLowerCase().contains(q),
              )
              .take(5)
              .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (ctx, scrollCtrl) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            children: [
              AppSearchField(
                controller: _ctrl,
                hintText: 'ابحث عن منتج، محل، أو رقم فاتورة...',
                onChanged: (v) => setState(() => _query = v),
                onClear: () => setState(() => _query = ''),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: q.isEmpty
                    ? const EmptyState(
                        icon: Icons.search_rounded,
                        message:
                            'اكتب اسم منتج، محل، أو رقم فاتورة للبحث السريع',
                      )
                    : (matchedProducts.isEmpty &&
                          matchedShops.isEmpty &&
                          matchedInvoices.isEmpty)
                    ? const EmptyState(
                        icon: Icons.search_off_rounded,
                        message: 'لا توجد نتائج مطابقة',
                      )
                    : ListView(
                        controller: scrollCtrl,
                        children: [
                          if (matchedInvoices.isNotEmpty) ...[
                            const SectionTitle(
                              'الفواتير',
                              icon: Icons.receipt_long_outlined,
                            ),
                            UnifiedList(
                              children: [
                                for (final inv in matchedInvoices)
                                  ListTile(
                                    leading: const Icon(
                                      Icons.receipt_long_outlined,
                                      color: AppColors.amber,
                                    ),
                                    title: Text(
                                      '${inv.numberLabel} · ${inv.shopName ?? 'محل'}',
                                    ),
                                    subtitle: Text(
                                      '${inv.status.label} · ${Fmt.moneyWithCurrency(inv.total)}',
                                    ),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      context.push('/invoice/${inv.id}');
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (matchedShops.isNotEmpty) ...[
                            const SectionTitle(
                              'المحلات',
                              icon: Icons.storefront_outlined,
                            ),
                            UnifiedList(
                              children: [
                                for (final s in matchedShops)
                                  ListTile(
                                    leading: const Icon(
                                      Icons.storefront_outlined,
                                      color: AppColors.amber,
                                    ),
                                    title: Text(s.name),
                                    subtitle: Text(s.area ?? s.phone ?? ''),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      context.push('/shop/${s.id}');
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (matchedProducts.isNotEmpty) ...[
                            const SectionTitle(
                              'المنتجات',
                              icon: Icons.inventory_2_outlined,
                            ),
                            UnifiedList(
                              children: [
                                for (final p in matchedProducts)
                                  ListTile(
                                    leading: Icon(
                                      Icons.inventory_2_outlined,
                                      color: AppColors.ofTextPrimary(context),
                                    ),
                                    title: Text(p.name),
                                    subtitle: Text(
                                      '${p.sku ?? ''} · ${Fmt.moneyWithCurrency(p.salePrice)}',
                                    ),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      context.push('/products');
                                    },
                                  ),
                              ],
                            ),
                          ],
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
