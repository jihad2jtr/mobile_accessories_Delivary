import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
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
                            ? Badge(
                                smallSize: 8,
                                child: const Icon(Icons.menu),
                              )
                            : const Icon(Icons.menu),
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

/// الشريط السفلي للمندوب:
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
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border.all(
          color: AppColors.border.withValues(alpha: 0.6),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // الصف الأساسي للعناصر الجانبية
              Row(
                children: [
                  // 1. Right (في اليمين في RTL): فواتيري
                  Expanded(
                    child: _DistributorBarItem(
                      icon: isInvoices
                          ? Icons.receipt_long
                          : Icons.receipt_long_outlined,
                      label: 'فواتيري',
                      isSelected: isInvoices,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (!isInvoices) context.go('/invoices');
                      },
                    ),
                  ),

                  // مساحة في المنتصف للزر البارز
                  const SizedBox(width: 84),

                  // 3. Left (في اليسار في RTL): مخزوني
                  Expanded(
                    child: _DistributorBarItem(
                      icon: isStock
                          ? Icons.inventory_2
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

              // 2. Center: زر إنشاء فاتورة البارز للأعلى بتصميم متطور
              Positioned(
                top: -20,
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
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.surface,
                  width: 3.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary
                        .withValues(alpha: _pressed ? 0.25 : 0.42),
                    blurRadius: _pressed ? 8 : 16,
                    spreadRadius: _pressed ? 0 : 1,
                    offset: Offset(0, _pressed ? 2 : 6),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 30,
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
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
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
    _Tab('/dashboard', 'اللوحة', Icons.dashboard_outlined),
    _Tab('/central-stock', 'المخزن', Icons.warehouse_outlined),
    _Tab('/orders', 'الفواتير', Icons.receipt_long_outlined, badgeCount: 1),
    _Tab('/fleet', 'الأسطول', Icons.local_shipping_outlined),
    _Tab('/more', 'المزيد', Icons.grid_view_outlined),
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
            icon: tab.badgeCount > 0
                ? AppIconTile(
                    icon: tab.icon,
                    color: AppColors.muted,
                    size: 34,
                    badge: unread,
                  )
                : Icon(tab.icon),
            selectedIcon: Icon(tab.icon, color: AppColors.primary),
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

/// القائمة الجانبية للتطبيق بتصميم عصري واحترافي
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
      width: 255,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadiusDirectional.horizontal(
          end: Radius.circular(18),
        ),
      ),
      child: Column(
        children: [
          _DrawerHeader(profile: profile, ctxAsync: ctxAsync),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
              children: [
                const _DrawerSectionHeader(title: 'العمليات والمبيعات'),
                _DrawerTile(
                  icon: Icons.dashboard_outlined,
                  selectedIcon: Icons.dashboard,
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
                  selectedIcon: Icons.storefront,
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
                  selectedIcon: Icons.map,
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
                  selectedIcon: Icons.account_balance_wallet,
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
                const SizedBox(height: 6),
                const _DrawerSectionHeader(title: 'الأدوات والإعدادات'),
                _DrawerTile(
                  icon: Icons.notifications_outlined,
                  selectedIcon: Icons.notifications,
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
                  selectedIcon: Icons.print,
                  title: 'إعدادات الطابعة',
                  subtitle: 'إدارة أجهزة طباعة الفواتير',
                  isSelected: location == '/printer',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/printer');
                  },
                ),
                _DrawerTile(
                  icon: Icons.person_outline,
                  selectedIcon: Icons.person,
                  title: 'حسابي والملف الشخصي',
                  subtitle: 'بيانات الحساب وتغيير الرمز',
                  isSelected: location == '/profile',
                  onTap: () {
                    Navigator.pop(context);
                    context.go('/profile');
                  },
                ),
                if (isAdmin) ...[
                  const SizedBox(height: 6),
                  const _DrawerSectionHeader(title: 'لوحة الإدارة والمستودع'),
                  _DrawerTile(
                    icon: Icons.warehouse_outlined,
                    selectedIcon: Icons.warehouse,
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
                    selectedIcon: Icons.local_shipping,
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
                    selectedIcon: Icons.inventory_2,
                    title: 'إدارة المنتجات',
                    subtitle: 'الأسعار والوحدات والباركود',
                    isSelected: location == '/products',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/products');
                    },
                  ),
                  _DrawerTile(
                    icon: Icons.people_outline,
                    selectedIcon: Icons.people,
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
      padding: const EdgeInsets.fromLTRB(4, 7, 4, 3),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.muted,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Divider(
              color: AppColors.border.withValues(alpha: 0.6),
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
        12,
        MediaQuery.of(context).padding.top + 8,
        12,
        10,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Avatar
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2.5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: isAdmin
                            ? const Color(0xFF8B5CF6).withValues(alpha: 0.22)
                            : AppColors.success.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: isAdmin
                              ? const Color(0xFF8B5CF6).withValues(alpha: 0.5)
                              : AppColors.success.withValues(alpha: 0.5),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isAdmin
                                ? Icons.admin_panel_settings
                                : Icons.verified_user_rounded,
                            size: 10,
                            color: isAdmin
                                ? const Color(0xFFA78BFA)
                                : const Color(0xFF34D399),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            isAdmin ? 'مدير النظام' : 'مندوب توزيع معتمد',
                            style: TextStyle(
                              color: isAdmin
                                  ? const Color(0xFFA78BFA)
                                  : const Color(0xFF34D399),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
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
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: const Icon(
                      Icons.local_shipping_outlined,
                      color: Colors.white,
                      size: 12,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${vehicle.name} · ${vehicle.plateNumber}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (route != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 5,
                            color: AppColors.success,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'رحلة نشطة',
                            style: TextStyle(
                              color: Color(0xFF34D399),
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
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
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(9),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            decoration: BoxDecoration(
              color: isSelected
                  ? effectiveColor.withValues(alpha: 0.1)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: isSelected
                    ? effectiveColor.withValues(alpha: 0.3)
                    : Colors.transparent,
                width: 1,
              ),
            ),
            child: Row(
              children: [
                // Squircle Icon Tile
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? effectiveColor
                        : AppColors.background,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: isSelected
                          ? effectiveColor
                          : AppColors.border.withValues(alpha: 0.7),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    isSelected ? (selectedIcon ?? icon) : icon,
                    color: isSelected ? Colors.white : AppColors.navy,
                    size: 15,
                  ),
                ),
                const SizedBox(width: 8),

                // Title + Subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected ? effectiveColor : AppColors.navy,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 9.5,
                            color: isSelected
                                ? effectiveColor.withValues(alpha: 0.8)
                                : AppColors.muted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),

                // Badge / Chevron
                if (badge != null && badge! > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                else
                  Icon(
                    Icons.chevron_left,
                    size: 14,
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
        10,
        6,
        10,
        MediaQuery.of(context).padding.bottom + 6,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(
            color: AppColors.border.withValues(alpha: 0.7),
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
              borderRadius: BorderRadius.circular(9),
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
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.22),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.logout, color: AppColors.danger, size: 17),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تسجيل الخروج',
                        style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_left,
                      color: AppColors.danger,
                      size: 14,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'مسار · لإدارة التوزيع v1.0.0',
            style: TextStyle(
              fontSize: 9.5,
              color: AppColors.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tab {
  const _Tab(this.path, this.label, this.icon, {this.badgeCount = 0});

  final String path;
  final String label;
  final IconData icon;
  final int badgeCount;
}

/// شاشة تصفّح بسيطة (بطاقة قابلة للنقر).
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            AppIconTile(icon: icon, color: color, size: 44, badge: badge),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_left, color: AppColors.muted),
          ],
        ),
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
