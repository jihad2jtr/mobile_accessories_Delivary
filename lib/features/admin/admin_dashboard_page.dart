import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// لوحة الإدارة: مؤشرات سريعة + روابط للأقسام.
class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final statsAsync = ref.watch(dashboardStatsProvider);
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return AppShell(
      title: 'اللوحة',
      actions: [
        IconButton(
          tooltip: 'الإشعارات',
          onPressed: () => context.push('/notifications'),
          icon: unread > 0
              ? Badge.count(
                  count: unread,
                  child: const Icon(Icons.notifications_outlined),
                )
              : const Icon(Icons.notifications_outlined),
        ),
      ],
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            children: [
              _Greeting(name: profile?.displayName ?? 'الإدارة'),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'مبيعات اليوم',
                      value: Fmt.money(stats.todaySalesTotal),
                      icon: Icons.payments_outlined,
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      label: 'فواتير جديدة',
                      value: '${stats.newInvoices}',
                      icon: Icons.fiber_new_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      label: 'رحلات مفتوحة',
                      value: '${stats.openRoutes}',
                      icon: Icons.route_outlined,
                      color: AppColors.info,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'مندوبون',
                      value: '${stats.distributors}',
                      icon: Icons.people_outline,
                      color: AppColors.navyLight,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      label: 'محلات',
                      value: '${stats.shops}',
                      icon: Icons.storefront_outlined,
                      color: AppColors.warning,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      label: 'أصناف منخفضة',
                      value: '${stats.lowStockProducts}',
                      icon: Icons.warning_amber_rounded,
                      color: stats.lowStockProducts > 0
                          ? AppColors.danger
                          : AppColors.success,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const SectionTitle('الأقسام', icon: Icons.grid_view_outlined),
              _QuickGrid(stats: stats),
            ],
          ),
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.name});

  final String name;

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
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'نظرة عامة على مؤشرات وعمليات التوزيع',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const AppIconTile(
          icon: Icons.dashboard_rounded,
          color: AppColors.primary,
          size: 44,
        ),
      ],
    );
  }
}

class _QuickGrid extends StatelessWidget {
  const _QuickGrid({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, Color, int, VoidCallback)>[
      (
        Icons.receipt_long_outlined,
        'الفواتير',
        AppColors.primary,
        stats.newInvoices,
        () => context.go('/orders'),
      ),
      (
        Icons.warehouse_outlined,
        'المخزن العام',
        AppColors.info,
        stats.lowStockProducts,
        () => context.go('/central-stock'),
      ),
      (
        Icons.local_shipping_outlined,
        'الأسطول',
        AppColors.success,
        stats.openRoutes,
        () => context.go('/fleet'),
      ),
      (
        Icons.map_outlined,
        'الخريطة الحية',
        AppColors.navyLight,
        0,
        () => context.push('/live-map'),
      ),
      (
        Icons.swap_vert_outlined,
        'حركات المخزون',
        AppColors.warning,
        0,
        () => context.push('/stock-movements'),
      ),
      (
        Icons.account_balance_wallet_outlined,
        'المصروفات',
        const Color(0xFF10B981),
        0,
        () => context.push('/expenses'),
      ),
      (
        Icons.inventory_2_outlined,
        'المنتجات',
        AppColors.primaryDark,
        stats.products,
        () => context.push('/products'),
      ),
      (
        Icons.storefront_outlined,
        'المحلات',
        AppColors.warning,
        stats.shops,
        () => context.push('/shops'),
      ),
      (
        Icons.people_outline,
        'المستخدمون',
        AppColors.navyLight,
        stats.distributors,
        () => context.push('/users'),
      ),
    ];

    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 6,
      crossAxisSpacing: 6,
      childAspectRatio: 0.78,
      children: [
        for (final item in items)
          AppIconTile(
            icon: item.$1,
            label: item.$2,
            color: item.$3,
            badge: item.$4 > 0 ? item.$4 : null,
            onTap: item.$5,
          ),
      ],
    );
  }
}
