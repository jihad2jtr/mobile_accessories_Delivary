import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// لوحة الإدارة: الهوية التنفيذية الفاخرة (Executive Matte & Gold).
class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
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
              _WelcomeSearchRow(
                name: profile?.displayName ?? 'الادمن',
                onSearchTap: () => _openGlobalSearch(context, ref),
              ),
              const SizedBox(height: 16),
              _HeroSalesCard(stats: stats),
              const SizedBox(height: 14),
              _OperationalKpiRow(stats: stats),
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

  void _openGlobalSearch(BuildContext context, WidgetRef ref) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      builder: (_) => const _GlobalQuickSearchSheet(),
    );
  }
}

/// صف الترحيب + زر البحث المربع (Radius 14px)
class _WelcomeSearchRow extends StatelessWidget {
  const _WelcomeSearchRow({
    required this.name,
    required this.onSearchTap,
  });

  final String name;
  final VoidCallback onSearchTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'أهلاً، $name',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ofTextPrimary(context),
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'نظرة عامة على مؤشرات وعمليات التوزيع',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.ofTextSecondary(context),
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: onSearchTap,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.ofSurface(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.ofBorder(context), width: 1),
              boxShadow: AppShadows.subtle,
            ),
            child: Icon(
              Icons.search_rounded,
              color: AppColors.ofTextPrimary(context),
              size: 24,
            ),
          ),
        ),
      ],
    );
  }
}

/// البطاقة الرئيسية البارزة (Hero Sales Card)
class _HeroSalesCard extends StatelessWidget {
  const _HeroSalesCard({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: AppColors.heroDarkGradient,
        border: Border.all(
          color: AppColors.gold.withValues(alpha: 0.45),
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1AE5C158),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
          BoxShadow(
            color: Color(0x2410161F),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          children: [
            // شريط علوي رفيع متوهج بالذهبي/الكهرماني
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 3,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.gold,
                      AppColors.amber,
                      AppColors.gold,
                    ],
                  ),
                ),
              ),
            ),

            // نقش هندسي دائري شبكي خفيف وشفاف في الخلفية على اليسار
            Positioned.directional(
              textDirection: Directionality.of(context),
              end: -26,
              top: -18,
              child: SizedBox(
                width: 170,
                height: 170,
                child: CustomPaint(
                  painter: _GeometricWireframeRingPainter(),
                ),
              ),
            ),

            // محتوى البطاقة
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_outlined,
                          color: AppColors.gold,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'مبيعات اليوم',
                        style: TextStyle(
                          color: AppColors.gold,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    Fmt.moneyWithCurrency(stats.todaySalesTotal),
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _HeroMetricItem(
                          icon: Icons.receipt_long_outlined,
                          label: 'فواتير جديدة',
                          value: '${stats.newInvoices}',
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 24,
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                      Expanded(
                        child: _HeroMetricItem(
                          icon: Icons.route_outlined,
                          label: 'رحلات مفتوحة',
                          value: '${stats.openRoutes}',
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

class _HeroMetricItem extends StatelessWidget {
  const _HeroMetricItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: AppColors.gold, size: 15),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.75),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            fontFeatures: AppTypography.tabularFigures,
          ),
        ),
      ],
    );
  }
}

/// رسام النقش الهندسي الدائري الشبكي الخفيف في خلفية البطاقة الرئيسية
class _GeometricWireframeRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = AppColors.gold.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final r in [34.0, 52.0, 70.0]) {
      canvas.drawCircle(center, r, paint);
    }

    final spokePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    for (var i = 0; i < 8; i++) {
      final angle = (math.pi / 4) * i;
      final p1 = Offset(
        center.dx + 22 * math.cos(angle),
        center.dy + 22 * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + 76 * math.cos(angle),
        center.dy + 76 * math.sin(angle),
      );
      canvas.drawLine(p1, p2, spokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// صف الإحصائيات الثلاثي (3-Column KPI Stats Row)
class _OperationalKpiRow extends StatelessWidget {
  const _OperationalKpiRow({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final hasLowStock = stats.lowStockProducts > 0;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1) المحلات
          Expanded(
            child: _KpiCenterCard(
              onTap: () => context.push('/shops'),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.storefront_rounded,
                      color: AppColors.primary,
                      size: 25,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${stats.shops}',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ofTextPrimary(context),
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'المحلات',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),

          // 2) المندوبون
          Expanded(
            child: _KpiCenterCard(
              onTap: () => context.push('/users'),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.ofTextPrimary(context).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.people_alt_rounded,
                      color: AppColors.ofTextPrimary(context),
                      size: 25,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${stats.distributors}',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ofTextPrimary(context),
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'المندوبون',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),

          // 3) أصناف منخفضة
          Expanded(
            child: _KpiCenterCard(
              onTap: () => context.go('/central-stock'),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: hasLowStock
                          ? AppColors.dangerSoft
                          : AppColors.successSoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: hasLowStock
                            ? AppColors.danger.withValues(alpha: 0.25)
                            : AppColors.successBorder,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          hasLowStock
                              ? Icons.warning_amber_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 13,
                          color: hasLowStock
                              ? AppColors.danger
                              : AppColors.success,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${stats.lowStockProducts} أصناف',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: hasLowStock
                                ? AppColors.danger
                                : AppColors.success,
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'أصناف منخفضة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasLowStock ? 'تحتاج إعادة توريد' : 'المخزون مستقر',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.ofMuted(context),
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCenterCard extends StatelessWidget {
  const _KpiCenterCard({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ofSurface(context),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap?.call();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.ofBorder(context), width: 1),
            boxShadow: AppShadows.subtle,
          ),
          child: child,
        ),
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

/// شبكة الأقسام الرئيسية 3×3 (9 بطاقات متساوية تماماً)
class _QuickGrid extends StatelessWidget {
  const _QuickGrid({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final items = <_QuickGridItemData>[
      // الصف الأول: الفواتير | المخزن العام (شارة) | الأسطول
      _QuickGridItemData(
        icon: Icons.receipt_long_outlined,
        label: 'الفواتير',
        badge: stats.newInvoices > 0 ? stats.newInvoices : null,
        onTap: () => context.go('/orders'),
      ),
      _QuickGridItemData(
        icon: Icons.warehouse_outlined,
        label: 'المخزن العام',
        badge: stats.lowStockProducts > 0 ? stats.lowStockProducts : null,
        onTap: () => context.go('/central-stock'),
      ),
      _QuickGridItemData(
        icon: Icons.local_shipping_outlined,
        label: 'الأسطول',
        badge: stats.openRoutes > 0 ? stats.openRoutes : null,
        onTap: () => context.go('/fleet'),
      ),
      // الصف الثاني: المصروفات | حركات المخزون | الخريطة الحية
      _QuickGridItemData(
        icon: Icons.account_balance_wallet_outlined,
        label: 'المصروفات',
        onTap: () => context.push('/expenses'),
      ),
      _QuickGridItemData(
        icon: Icons.swap_vert_circle_outlined,
        label: 'حركات المخزون',
        onTap: () => context.push('/stock-movements'),
      ),
      _QuickGridItemData(
        icon: Icons.map_outlined,
        label: 'الخريطة الحية',
        onTap: () => context.push('/live-map'),
      ),
      // الصف الثالث: المستخدمون | المحلات | المنتجات
      _QuickGridItemData(
        icon: Icons.people_outline_rounded,
        label: 'المستخدمون',
        badge: stats.distributors > 0 ? stats.distributors : null,
        subtitle: '${stats.distributors} مستخدم',
        onTap: () => context.push('/users'),
      ),
      _QuickGridItemData(
        icon: Icons.storefront_outlined,
        label: 'المحلات',
        subtitle: '${stats.shops} محل',
        onTap: () => context.push('/shops'),
      ),
      _QuickGridItemData(
        icon: Icons.inventory_2_outlined,
        label: 'المنتجات',
        badge: stats.products > 0 ? stats.products : null,
        subtitle: '${stats.products} صنف',
        onTap: () => context.push('/products'),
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
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, i) => _ExecutiveGridCard(item: items[i]),
    );
  }
}

class _QuickGridItemData {
  const _QuickGridItemData({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge,
    this.subtitle,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int? badge;
  final String? subtitle;
}

class _ExecutiveGridCard extends StatelessWidget {
  const _ExecutiveGridCard({required this.item});

  final _QuickGridItemData item;

  @override
  Widget build(BuildContext context) {
    final txtPrimary = AppColors.ofTextPrimary(context);
    final mutedCol = AppColors.ofMuted(context);

    return Material(
      color: AppColors.ofSurface(context),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          item.onTap();
        },
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.ofBorder(context), width: 1),
            boxShadow: AppShadows.subtle,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // المحتوى الرئيسي في المنتصف
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // أيقونة ثنائية اللون أكبر وأوضح
                      SizedBox(
                        width: 52,
                        height: 48,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              right: 5,
                              bottom: 2,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                            Icon(
                              item.icon,
                              size: 36,
                              color: txtPrimary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: txtPrimary,
                          height: 1.2,
                        ),
                      ),
                      if (item.subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle!,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w400,
                            color: mutedCol,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // شارة العدّاد البرتقالية الدائرية في الزاوية العلوية
              if (item.badge != null && item.badge! > 0)
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: const BoxDecoration(
                      color: AppColors.badgeOrange,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      item.badge! > 99 ? '99+' : '${item.badge}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                        fontFeatures: AppTypography.tabularFigures,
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
            .where((p) =>
                p.name.toLowerCase().contains(q) ||
                (p.sku ?? '').toLowerCase().contains(q) ||
                (p.barcode ?? '').toLowerCase().contains(q))
            .take(5)
            .toList();

    final matchedShops = q.isEmpty
        ? const []
        : shops
            .where((s) =>
                s.name.toLowerCase().contains(q) ||
                (s.area ?? '').toLowerCase().contains(q))
            .take(5)
            .toList();

    final matchedInvoices = q.isEmpty
        ? const []
        : invoices
            .where((i) =>
                i.numberLabel.toLowerCase().contains(q) ||
                (i.shopName ?? '').toLowerCase().contains(q))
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
                        message: 'اكتب اسم منتج، محل، أو رقم فاتورة للبحث السريع',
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
                                const SectionTitle('الفواتير',
                                    icon: Icons.receipt_long_outlined),
                                UnifiedList(
                                  children: [
                                    for (final inv in matchedInvoices)
                                      ListTile(
                                        leading: const Icon(
                                            Icons.receipt_long_outlined,
                                            color: AppColors.amber),
                                        title: Text(
                                            '${inv.numberLabel} · ${inv.shopName ?? 'محل'}'),
                                        subtitle: Text(
                                            '${inv.status.label} · ${Fmt.moneyWithCurrency(inv.total)}'),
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
                                const SectionTitle('المحلات',
                                    icon: Icons.storefront_outlined),
                                UnifiedList(
                                  children: [
                                    for (final s in matchedShops)
                                      ListTile(
                                        leading: const Icon(
                                            Icons.storefront_outlined,
                                            color: AppColors.amber),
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
                                const SectionTitle('المنتجات',
                                    icon: Icons.inventory_2_outlined),
                                UnifiedList(
                                  children: [
                                    for (final p in matchedProducts)
                                      ListTile(
                                        leading: const Icon(
                                            Icons.inventory_2_outlined,
                                            color: AppColors.textPrimary),
                                        title: Text(p.name),
                                        subtitle: Text(
                                            '${p.sku ?? ''} · ${Fmt.moneyWithCurrency(p.salePrice)}'),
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
