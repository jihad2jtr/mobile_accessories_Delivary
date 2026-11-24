import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// هيكل التطبيق: شريط علوي + جسم + قائمة جانبية + شريط تنقّل سفلي حسب الدور.
class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    this.title = '',
    this.titleWidget,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.showAppBar = true,
    this.leading,
    this.drawer,
  });

  final String title;
  final Widget? titleWidget;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final bool showAppBar;
  final Widget? leading;
  final Widget? drawer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final isAdmin = profile?.isAdmin ?? false;
    final location = GoRouterState.of(context).matchedLocation;
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return Scaffold(
      drawer: drawer ?? const AppDrawer(),
      appBar: showAppBar
          ? AppBar(
              title: titleWidget ?? Text(title),
              leading: leading ??
                  Builder(
                    builder: (ctx) {
                      final canPop = ModalRoute.of(ctx)?.canPop ?? false;
                      if (canPop) {
                        return const BackButton();
                      }
                      return IconButton(
                        icon: unread > 0
                            ? const Badge(
                                smallSize: 8,
                                child: Icon(Icons.menu_rounded),
                              )
                            : const Icon(Icons.menu_rounded),
                        tooltip: 'القائمة الجانبية',
                        onPressed: () => Scaffold.of(ctx).openDrawer(),
                      );
                    },
                  ),
              actions: actions,
            )
          : null,
      body: body,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: isAdmin
          ? _AdminBottomBar(location: location, unread: unread)
          : _DistributorBottomBar(location: location),
    );
  }
}

/// الشريط السفلي للمندوب بتصميم متقن وانسيابي:
/// اليمين: فواتيري | الوسط: إنشاء فاتورة (بارز للأعلى) | اليسار: مخزوني
class _DistributorBottomBar extends StatelessWidget {
  const _DistributorBottomBar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final isInvoices =
        location == '/invoices' || location.startsWith('/invoices/');
    final isStock = location == '/stock';

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        border: Border(top: BorderSide(color: AppColors.border, width: 0.9)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: AppHeights.bottomBar,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Row(
                children: [
                  // 1. فواتيري (في اليمين في اتجاه RTL)
                  Expanded(
                    child: _DistributorBarItem(
                      icon: isInvoices
                          ? Icons.receipt_long_rounded
                          : Icons.receipt_long_outlined,
                      label: 'فواتيري',
                      isSelected: isInvoices,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (!isInvoices) context.go('/invoices');
                      },
                    ),
                  ),

                  // مساحة الزر المركزي البارز
                  const SizedBox(width: 86),

                  // 3. مخزوني (في اليسار في اتجاه RTL)
                  Expanded(
                    child: _DistributorBarItem(
                      icon: isStock
                          ? Icons.inventory_2_rounded
                          : Icons.inventory_2_outlined,
                      label: 'مخزوني',
                      isSelected: isStock,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (!isStock) context.go('/stock');
                      },
                    ),
                  ),
                ],
              ),

              // 2. زر إنشاء فاتورة البارز للأعلى بتصميم عصري فخم
              Positioned(
                top: -18,
                child: _ElevatedInvoiceButton(
                  onTap: () => context.push('/invoice/new'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ElevatedInvoiceButton extends StatefulWidget {
  const _ElevatedInvoiceButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_ElevatedInvoiceButton> createState() => _ElevatedInvoiceButtonState();
}

class _ElevatedInvoiceButtonState extends State<_ElevatedInvoiceButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.mediumImpact();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.93 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: AppColors.surface,
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: _pressed ? 0.16 : 0.28),
                    blurRadius: _pressed ? 6 : 12,
                    offset: Offset(0, _pressed ? 2 : 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              'إنشاء فاتورة',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DistributorBarItem extends StatelessWidget {
  const _DistributorBarItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.primary : AppColors.muted;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: AppMotion.normal,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primarySoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شريط التنقل السفلي للإدارة
class _AdminBottomBar extends StatelessWidget {
  const _AdminBottomBar({required this.location, required this.unread});

  final String location;
  final int unread;

  static const _tabs = [
    _Tab('/dashboard', 'اللوحة', Icons.dashboard_outlined, activeIcon: Icons.dashboard_rounded),
    _Tab('/central-stock', 'المخزن', Icons.warehouse_outlined, activeIcon: Icons.warehouse_rounded),
    _Tab('/orders', 'الفواتير', Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded, badgeCount: 1),
    _Tab('/fleet', 'الأسطول', Icons.local_shipping_outlined, activeIcon: Icons.local_shipping_rounded),
    _Tab('/more', 'المزيد', Icons.grid_view_outlined, activeIcon: Icons.grid_view_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final currentIndex = _indexFor(location, _tabs);

    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: (i) {
        HapticFeedback.selectionClick();
        if (i != currentIndex) {
          context.go(_tabs[i].path);
        }
      },
      destinations: [
        for (final tab in _tabs)
          NavigationDestination(
            icon: tab.badgeCount > 0 && unread > 0
                ? Badge.count(
                    count: unread,
                    child: Icon(tab.icon),
                  )
                : Icon(tab.icon),
            selectedIcon: Icon(tab.activeIcon, color: AppColors.primary),
            label: tab.label,
          ),
      ],
    );
  }

  static int _indexFor(String location, List<_Tab> tabs) {
    for (var i = 0; i < tabs.length; i++) {
      if (location == tabs[i].path || location.startsWith('${tabs[i].path}/')) {
        return i;
      }
    }
    return 0;
  }
}

class _Tab {
  const _Tab(
    this.path,
    this.label,
    this.icon, {
    this.activeIcon = Icons.circle,
    this.badgeCount = 0,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final int badgeCount;
}

/// القائمة الجانبية للتطبيق بتصميم عصري وأنيق
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final ctxAsync = ref.watch(myContextProvider);
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final location = GoRouterState.of(context).matchedLocation;
    final isAdmin = profile?.isAdmin ?? false;

    return Drawer(
      width: 280,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadiusDirectional.horizontal(
          end: Radius.circular(AppRadius.xl),
        ),
      ),
      child: Column(
        children: [
          _DrawerHeader(profile: profile, ctxAsync: ctxAsync),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
              children: [
                const _DrawerSectionHeader(title: 'العمليات والمبيعات'),
                _DrawerTile(
                  icon: Icons.dashboard_outlined,
                  selectedIcon: Icons.dashboard_rounded,
                  title: 'الرئيسية',
                  subtitle: 'لوحة التحكم والعمليات',
                  isSelected: location == '/home' || location == '/dashboard',
                  onTap: () {
                    Navigator.pop(context);
                    context.go(isAdmin ? '/dashboard' : '/home');
                  },
                ),
                _DrawerTile(
                  icon: Icons.storefront_outlined,
                  selectedIcon: Icons.storefront_rounded,
                  title: 'المحلات والعملاء',
                  subtitle: 'سجل العملاء والديون',
                  isSelected:
                      location == '/shops' || location.startsWith('/shop/'),
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/shops');
                  },
                ),
                _DrawerTile(
                  icon: Icons.map_outlined,
                  selectedIcon: Icons.map_rounded,
                  title: 'الخريطة والمحلات',
                  subtitle: 'تتبع مواقع المحلات والسيارات',
                  isSelected: location == '/live-map',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/live-map');
                  },
                ),
                _DrawerTile(
                  icon: Icons.account_balance_wallet_outlined,
                  selectedIcon: Icons.account_balance_wallet_rounded,
                  title: 'المصروفات',
                  subtitle: isAdmin
                      ? 'سجل ومتابعة مصروفات المندوبين'
                      : 'تسجيل ومتابعة مصروفاتي',
                  isSelected: location == '/expenses',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/expenses');
                  },
                ),
                const SizedBox(height: 8),
                const _DrawerSectionHeader(title: 'الأدوات والإعدادات'),
                _DrawerTile(
                  icon: Icons.notifications_outlined,
                  selectedIcon: Icons.notifications_rounded,
                  title: 'التنبيهات',
                  subtitle: 'تنبيهات النظام والإشعارات',
                  badge: unread > 0 ? unread : null,
                  isSelected: location == '/notifications',
                  onTap: () {
                    Navigator.pop(context);
                    context.go('/notifications');
                  },
                ),
                _DrawerTile(
                  icon: Icons.print_outlined,
                  selectedIcon: Icons.print_rounded,
                  title: 'إعدادات الطابعة',
                  subtitle: 'إدارة أجهزة طباعة الفواتير',
                  isSelected: location == '/printer',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/printer');
                  },
                ),
                _DrawerTile(
                  icon: Icons.person_outline_rounded,
                  selectedIcon: Icons.person_rounded,
                  title: 'حسابي والملف الشخصي',
                  subtitle: 'بيانات الحساب وتغيير الرمز',
                  isSelected: location == '/profile',
                  onTap: () {
                    Navigator.pop(context);
                    context.go('/profile');
                  },
                ),
                if (isAdmin) ...[
                  const SizedBox(height: 8),
                  const _DrawerSectionHeader(title: 'لوحة الإدارة والمستودع'),
                  _DrawerTile(
                    icon: Icons.warehouse_outlined,
                    selectedIcon: Icons.warehouse_rounded,
                    title: 'المخزن العام',
                    subtitle: 'المستودع الرئيسي والتحميل',
                    isSelected: location == '/central-stock',
                    onTap: () {
                      Navigator.pop(context);
                      context.go('/central-stock');
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.local_shipping_outlined,
                    selectedIcon: Icons.local_shipping_rounded,
                    title: 'الأسطول والسيارات',
                    subtitle: 'إسناد السيارات ومخزون المندوبين',
                    isSelected: location == '/fleet',
                    onTap: () {
                      Navigator.pop(context);
                      context.go('/fleet');
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.inventory_2_outlined,
                    selectedIcon: Icons.inventory_2_rounded,
                    title: 'إدارة المنتجات',
                    subtitle: 'الأسعار والوحدات والباركود',
                    isSelected: location == '/products',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/products');
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.people_outline_rounded,
                    selectedIcon: Icons.people_rounded,
                    title: 'إدارة المستخدمين',
                    subtitle: 'المندوبين وحسابات الإدارة',
                    isSelected: location == '/users',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/users');
                    },
                  ),
                ],
              ],
            ),
          ),
          _DrawerFooter(ref: ref),
        ],
      ),
    );
  }
}

class _DrawerSectionHeader extends StatelessWidget {
  const _DrawerSectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: AppColors.muted,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Divider(
              color: AppColors.border,
              thickness: 0.8,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerHeader extends StatelessWidget {
  const _DrawerHeader({required this.profile, required this.ctxAsync});

  final Profile? profile;
  final AsyncValue<MyContext> ctxAsync;

  @override
  Widget build(BuildContext context) {
    final ctx = ctxAsync.valueOrNull;
    final vehicle = ctx?.vehicle;
    final route = ctx?.route;
    final name = profile?.displayName ?? 'المستخدم';
    final isAdmin = profile?.isAdmin == true;
    final initial = name.trim().isNotEmpty ? name.trim().characters.first : 'م';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        14,
        MediaQuery.of(context).padding.top + 10,
        14,
        14,
      ),
      decoration: const BoxDecoration(
        color: AppColors.deepInk,
        border: Border(
          bottom: BorderSide(color: AppColors.primary, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                    width: 1,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isAdmin
                            ? AppColors.info.withValues(alpha: 0.22)
                            : AppColors.success.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                        border: Border.all(
                          color: isAdmin
                              ? AppColors.infoBorder.withValues(alpha: 0.40)
                              : AppColors.successBorder.withValues(alpha: 0.40),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isAdmin
                                ? Icons.admin_panel_settings_rounded
                                : Icons.verified_user_rounded,
                            size: 11,
                            color: isAdmin
                                ? AppColors.infoBorder
                                : AppColors.successBorder,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isAdmin ? 'مدير النظام' : 'مندوب توزيع معتمد',
                            style: TextStyle(
                              color: isAdmin
                                  ? AppColors.infoBorder
                                  : AppColors.successBorder,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (vehicle != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3.5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.local_shipping_outlined,
                      color: Colors.white,
                      size: 13,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      '${vehicle.name} · ${vehicle.plateNumber}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (route != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 5,
                            color: AppColors.successBorder,
                          ),
                          SizedBox(width: 3.5),
                          Text(
                            'رحلة نشطة',
                            style: TextStyle(
                              color: AppColors.successBorder,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    this.selectedIcon,
    required this.title,
    this.subtitle,
    required this.isSelected,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String title;
  final String? subtitle;
  final bool isSelected;
  final VoidCallback onTap;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    const effectiveColor = AppColors.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: AnimatedContainer(
            duration: AppMotion.normal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(
                color: isSelected ? AppColors.primaryBorder : Colors.transparent,
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? effectiveColor
                        : AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                    border: Border.all(
                      color: isSelected
                          ? effectiveColor
                          : AppColors.border,
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    isSelected ? (selectedIcon ?? icon) : icon,
                    color: isSelected ? Colors.white : AppColors.textSecondary,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w600,
                          color: isSelected
                              ? AppColors.primaryDark
                              : AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.4,
                            color: isSelected
                                ? AppColors.primaryDark.withValues(alpha: 0.75)
                                : AppColors.muted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (badge != null && badge! > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                else
                  Icon(
                    Icons.chevron_left_rounded,
                    size: 16,
                    color: isSelected
                        ? effectiveColor
                        : AppColors.muted.withValues(alpha: 0.5),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawerFooter extends StatelessWidget {
  const _DrawerFooter({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        8,
        12,
        MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(
            color: AppColors.border,
            width: 1,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                final confirm = await AppFeedback.confirm(
                  context,
                  title: 'تسجيل الخروج',
                  message: 'هل تريد بالتأكيد تسجيل الخروج من التطبيق؟',
                  confirmLabel: 'تسجيل الخروج',
                  destructive: true,
                );
                if (!confirm) return;

                final authNotifier = ref.read(authControllerProvider.notifier);
                if (context.mounted) {
                  Navigator.of(context).pop();
                }

                try {
                  await authNotifier.signOut();
                } catch (e) {
                  debugPrint('Sign out error: $e');
                }
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.dangerBorder,
                    width: 0.9,
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.logout_rounded, color: AppColors.danger, size: 18),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'تسجيل الخروج',
                        style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_left_rounded,
                      color: AppColors.danger,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'مسار · لإدارة التوزيع v1.0.0',
            style: TextStyle(
              fontSize: 10,
              color: AppColors.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// شاشة تصفّح بسيطة (بطاقة قابلة للنقر) بتصميم فخم ومتناسق.
class NavCard extends StatelessWidget {
  const NavCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.color = AppColors.primary,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color color;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(13),
      child: Row(
        children: [
          AppIconTile(icon: icon, color: color, size: 42, badge: badge),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                    letterSpacing: -0.1,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Icon(
            Icons.chevron_left_rounded,
            color: AppColors.muted,
            size: 20,
          ),
        ],
      ),
    );
  }
}

/// شاشة عامة تعرض رسالة أن الحساب بانتظار التحقق أو بلا بيانات.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({
    super.key,
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return AppShell(
      title: title,
      body: EmptyState(message: message),
    );
  }
}
