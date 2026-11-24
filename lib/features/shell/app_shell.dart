import 'dart:ui';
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
class AppShell extends ConsumerStatefulWidget {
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
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _openDropdownMenu(BuildContext shellContext, String currentLocation) {
    HapticFeedback.lightImpact();
    showGeneralDialog(
      context: shellContext,
      barrierDismissible: true,
      barrierLabel: 'إغلاق القائمة',
      barrierColor: const Color(0x40192231),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return SafeArea(
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                top: kToolbarHeight + 4,
                start: 8,
                end: 8,
                bottom: 12,
              ),
              child: Material(
                color: Colors.transparent,
                child: AppDropdownMenuCard(
                  currentLocation: currentLocation,
                  onNavigate: (path, {bool push = false}) {
                    Navigator.of(dialogContext).pop();
                    if (shellContext.mounted) {
                      if (push) {
                        shellContext.push(path);
                      } else {
                        shellContext.go(path);
                      }
                    }
                  },
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.06),
            end: Offset.zero,
          ).animate(curved),
          child: FadeTransition(
            opacity: curved,
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final isAdmin = profile?.isAdmin ?? false;
    final location = GoRouterState.of(context).matchedLocation;
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    final homeLocation = isAdmin ? '/dashboard' : '/home';
    final isHome = location == homeLocation;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        // 1. إذا كانت القائمة الجانبية مفتوحة، يتم إغلاقها أولاً
        if (_scaffoldKey.currentState?.isDrawerOpen == true) {
          _scaffoldKey.currentState?.closeDrawer();
          return;
        }

        // 2. إذا كان المستخدم في أي صفحة غير الرئيسية (فواتيري، مخزوني، حسابي، الخ)، يعود إلى الرئيسية
        if (!isHome) {
          if (context.mounted) {
            context.go(homeLocation);
          }
          return;
        }

        // 3. إذا كان في الصفحة الرئيسية، يظهر حوار تأكيد الخروج من التطبيق
        if (context.mounted) {
          final shouldExit = await AppFeedback.confirm(
            context,
            title: 'الخروج من التطبيق',
            message: 'هل تريد تأكيد إغلاق تطبيق مسار والخروج؟',
            confirmLabel: 'تأكيد الخروج',
            cancelLabel: 'إلغاء',
          );
          if (shouldExit && context.mounted) {
            await SystemNavigator.pop();
          }
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawerScrimColor: const Color(0x73192231),
        drawer: widget.drawer,
        appBar: widget.showAppBar
            ? AppBar(
                title: widget.titleWidget ??
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset(
                            'assets/images/logo.png',
                            width: 26,
                            height: 26,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(widget.title),
                      ],
                    ),
                leading: widget.leading ??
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
                          tooltip: 'القائمة المنسدلة',
                          onPressed: () => _openDropdownMenu(ctx, location),
                        );
                      },
                    ),
                actions: widget.actions,
              )
            : null,
        body: widget.body,
        floatingActionButton: widget.floatingActionButton,
        bottomNavigationBar: isAdmin
            ? _AdminBottomBar(location: location, unread: unread)
            : _DistributorBottomBar(location: location),
      ),
    );
  }
}

/// الشريط السفلي للمندوب بتصميم عائم مع زر إنشاء فاتورة بارز بالكامل بدون أي قص
class _DistributorBottomBar extends StatelessWidget {
  const _DistributorBottomBar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final isInvoices =
        location == '/invoices' || location.startsWith('/invoices/');
    final isStock = location == '/stock';

    return SafeArea(
      top: false,
      child: SizedBox(
        height: 92,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            // 1. هيكل الشريط الزجاجي العائم الحر
            Positioned(
              left: 16,
              right: 16,
              bottom: 8,
              height: 64,
              child: Container(
                decoration: const BoxDecoration(
                  borderRadius: AppRadius.teardropBar,
                  boxShadow: AppShadows.floatingBar,
                ),
                child: ClipRRect(
                  borderRadius: AppRadius.teardropBar,
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface.withValues(alpha: 0.96),
                        borderRadius: AppRadius.teardropBar,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.8),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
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

                          // مساحة مخصصة للزر العائم في المنتصف
                          const SizedBox(width: 76),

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
                    ),
                  ),
                ),
              ),
            ),

            // 2. زر إنشاء فاتورة البارز العائم (خارج الـ ClipRRect تماماً لمنع أي قص نهائياً)
            Positioned(
              bottom: 12,
              child: _ElevatedInvoiceButton(
                onTap: () => context.push('/invoice/new'),
              ),
            ),
          ],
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
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: AppRadius.teardropFab,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: _pressed
                    ? [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : AppShadows.fabGlow,
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'إنشاء فاتورة',
              style: TextStyle(
                fontSize: 10,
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
        borderRadius: AppRadius.teardropActiveTab,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: AppMotion.normal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primarySoft
                      : Colors.transparent,
                  borderRadius: AppRadius.teardropActiveTab,
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(height: 1.5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
              const SizedBox(height: 1.5),
              // حجز مساحة النقطة دائماً لمنع أي تغير في الارتفاع أو overflow عند الاختيار
              AnimatedOpacity(
                duration: const Duration(milliseconds: 150),
                opacity: isSelected ? 1.0 : 0.0,
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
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

/// شريط التنقل السفلي للإدارة
class _AdminBottomBar extends StatelessWidget {
  const _AdminBottomBar({required this.location, required this.unread});

  final String location;
  final int unread;

  static const _tabs = [
    _Tab(
      '/dashboard',
      'اللوحة',
      Icons.dashboard_outlined,
      activeIcon: Icons.dashboard_rounded,
    ),
    _Tab(
      '/central-stock',
      'المخزن',
      Icons.warehouse_outlined,
      activeIcon: Icons.warehouse_rounded,
    ),
    _Tab(
      '/orders',
      'الفواتير',
      Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      badgeCount: 1,
    ),
    _Tab(
      '/fleet',
      'الأسطول',
      Icons.local_shipping_outlined,
      activeIcon: Icons.local_shipping_rounded,
    ),
    _Tab(
      '/more',
      'المزيد',
      Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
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
                ? Badge.count(count: unread, child: Icon(tab.icon))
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

/// القائمة المنسدلة الذكية والمدمجة (Compact Dropdown Menu)
class AppDropdownMenuCard extends ConsumerStatefulWidget {
  const AppDropdownMenuCard({
    super.key,
    this.currentLocation,
    this.onNavigate,
  });

  final String? currentLocation;
  final void Function(String path, {bool push})? onNavigate;

  @override
  ConsumerState<AppDropdownMenuCard> createState() =>
      _AppDropdownMenuCardState();
}

class _AppDropdownMenuCardState extends ConsumerState<AppDropdownMenuCard> {
  bool _operationsExpanded = true;
  bool _toolsExpanded = false;
  bool _adminExpanded = false;
  String? _lastLocation;

  void _syncExpandedSections(String location, bool isAdmin) {
    if (_lastLocation == location) return;
    _lastLocation = location;

    final isOps =
        location == '/home' ||
        location == '/dashboard' ||
        location == '/invoices' ||
        location.startsWith('/invoices/') ||
        location == '/stock' ||
        location == '/shops' ||
        location.startsWith('/shop/') ||
        location == '/live-map' ||
        location == '/expenses';

    final isTools =
        location == '/notifications' ||
        location == '/printer' ||
        location == '/profile';

    final isAdminRoute =
        location == '/central-stock' ||
        location == '/fleet' ||
        location == '/products' ||
        location == '/users';

    if (isOps) {
      _operationsExpanded = true;
    } else if (isTools) {
      _toolsExpanded = true;
    } else if (isAdminRoute && isAdmin) {
      _adminExpanded = true;
    }
  }

  void _navigate(String path, {bool push = false}) {
    if (widget.onNavigate != null) {
      widget.onNavigate!(path, push: push);
    } else {
      Navigator.of(context).pop();
      if (push) {
        context.push(path);
      } else {
        context.go(path);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final ctxAsync = ref.watch(myContextProvider);
    final ctx = ctxAsync.valueOrNull;
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final location = widget.currentLocation ?? '';
    final isAdmin = profile?.isAdmin ?? false;

    _syncExpandedSections(location, isAdmin);

    // قراءة البيانات الحية للشارات السريعة
    final vehicleId = ctx?.vehicle?.id;
    final stockRows = vehicleId != null
        ? ref.watch(vehicleStockProvider(vehicleId)).valueOrNull
        : null;
    final stockCount = stockRows?.length ?? 0;
    final myInvoices = profile?.id != null
        ? ref.watch(myInvoicesProvider(profile!.id)).valueOrNull
        : null;
    final invoicesCount = myInvoices?.length ?? 0;
    final shops = ref.watch(shopsProvider).valueOrNull;
    final shopsCount = shops?.length ?? 0;

    return Container(
      width: 295,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.80,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2E192231),
            blurRadius: 32,
            offset: Offset(0, 12),
          ),
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DropdownMenuHeader(profile: profile, ctxAsync: ctxAsync),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                children: [
                  // 1. قسم العمليات والمبيعات (منسدل)
                  _DropdownSection(
                    title: 'العمليات والمبيعات',
                    icon: Icons.storefront_rounded,
                    isExpanded: _operationsExpanded,
                    onToggle: () {
                      setState(() {
                        _operationsExpanded = !_operationsExpanded;
                      });
                    },
                    children: [
                      _CompactDrawerTile(
                        icon: Icons.dashboard_rounded,
                        title: 'الرئيسية',
                        isSelected:
                            location == '/home' || location == '/dashboard',
                        onTap: () =>
                            _navigate(isAdmin ? '/dashboard' : '/home'),
                      ),
                      _CompactDrawerTile(
                        icon: Icons.receipt_long_rounded,
                        title: 'فواتيري',
                        badgeText: invoicesCount > 0 ? '$invoicesCount' : null,
                        badgeColor: const Color(0xFF7C3AED),
                        badgeBgColor: const Color(0xFFF3E8FF),
                        isSelected: location == '/invoices',
                        onTap: () => _navigate('/invoices'),
                      ),
                      _CompactDrawerTile(
                        icon: Icons.inventory_2_rounded,
                        title: 'مخزوني',
                        badgeText: stockCount > 0 ? '$stockCount' : null,
                        badgeColor: const Color(0xFFD97706),
                        badgeBgColor: const Color(0xFFFEF3C7),
                        isSelected: location == '/stock',
                        onTap: () => _navigate('/stock'),
                      ),
                      _CompactDrawerTile(
                        icon: Icons.store_rounded,
                        title: 'المحلات والعملاء',
                        badgeText: shopsCount > 0 ? '$shopsCount' : null,
                        badgeColor: const Color(0xFF0284C7),
                        badgeBgColor: const Color(0xFFE0F2FE),
                        isSelected:
                            location == '/shops' ||
                            location.startsWith('/shop/'),
                        onTap: () => _navigate('/shops', push: true),
                      ),
                      _CompactDrawerTile(
                        icon: Icons.map_rounded,
                        title: 'الخريطة والمحلات',
                        isSelected: location == '/live-map',
                        onTap: () => _navigate('/live-map', push: true),
                      ),
                      _CompactDrawerTile(
                        icon: Icons.account_balance_wallet_rounded,
                        title: 'المصروفات',
                        isSelected: location == '/expenses',
                        onTap: () => _navigate('/expenses', push: true),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),

                  // 2. قسم الأدوات والإعدادات (منسدل)
                  _DropdownSection(
                    title: 'الأدوات والإعدادات',
                    icon: Icons.tune_rounded,
                    isExpanded: _toolsExpanded,
                    onToggle: () {
                      setState(() {
                        _toolsExpanded = !_toolsExpanded;
                      });
                    },
                    children: [
                      _CompactDrawerTile(
                        icon: Icons.notifications_rounded,
                        title: 'التنبيهات',
                        badgeText: unread > 0 ? '$unread' : null,
                        badgeColor: const Color(0xFFE11D48),
                        badgeBgColor: const Color(0xFFFFE4E6),
                        isSelected: location == '/notifications',
                        onTap: () => _navigate('/notifications', push: true),
                      ),
                      _CompactDrawerTile(
                        icon: Icons.print_rounded,
                        title: 'إعدادات الطابعة',
                        badgeText: 'متصل',
                        badgeColor: const Color(0xFF10B981),
                        badgeBgColor: const Color(0xFFECFDF5),
                        isSelected: location == '/printer',
                        onTap: () => _navigate('/printer', push: true),
                      ),
                      _CompactDrawerTile(
                        icon: Icons.person_rounded,
                        title: 'الملف الشخصي',
                        isSelected: location == '/profile',
                        onTap: () => _navigate('/profile'),
                      ),
                    ],
                  ),

                  // 3. قسم الإدارة والمستودع (للأدمن فقط)
                  if (isAdmin) ...[
                    const SizedBox(height: 6),
                    _DropdownSection(
                      title: 'الإدارة والمستودع',
                      icon: Icons.admin_panel_settings_rounded,
                      isExpanded: _adminExpanded,
                      onToggle: () {
                        setState(() {
                          _adminExpanded = !_adminExpanded;
                        });
                      },
                      children: [
                        _CompactDrawerTile(
                          icon: Icons.warehouse_rounded,
                          title: 'المخزن العام',
                          isSelected: location == '/central-stock',
                          onTap: () => _navigate('/central-stock'),
                        ),
                        _CompactDrawerTile(
                          icon: Icons.local_shipping_rounded,
                          title: 'الأسطول والسيارات',
                          isSelected: location == '/fleet',
                          onTap: () => _navigate('/fleet'),
                        ),
                        _CompactDrawerTile(
                          icon: Icons.inventory_2_rounded,
                          title: 'إدارة المنتجات',
                          isSelected: location == '/products',
                          onTap: () => _navigate('/products', push: true),
                        ),
                        _CompactDrawerTile(
                          icon: Icons.people_rounded,
                          title: 'إدارة المستخدمين',
                          isSelected: location == '/users',
                          onTap: () => _navigate('/users', push: true),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            _DropdownMenuFooter(ref: ref),
          ],
        ),
      ),
    );
  }
}

/// توافقية مع أي استخدام لـ AppDrawer
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppDropdownMenuCard();
  }
}

class _DropdownMenuHeader extends StatelessWidget {
  const _DropdownMenuHeader({required this.profile, required this.ctxAsync});

  final Profile? profile;
  final AsyncValue<MyContext> ctxAsync;

  @override
  Widget build(BuildContext context) {
    final ctx = ctxAsync.valueOrNull;
    final vehicle = ctx?.vehicle;
    final name = profile?.displayName ?? 'المستخدم';
    final initial = name.trim().isNotEmpty ? name.trim().characters.first : 'م';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFF1F5F9), width: 1.0),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // رأس القائمة: شارة وشعار الجملاني + زر الإغلاق الدائري
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color(0xFFFED7AA),
                        width: 0.8,
                      ),
                    ),
                    child: Image.asset(
                      'assets/images/logo.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'الجملاني للأكسسوارات',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF64748B),
                    size: 16,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // هوية المستخدم المختصرة مع حالة الاتصال
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: Color(0xFF1E293B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Icon(
                          Icons.verified_rounded,
                          color: AppColors.primary,
                          size: 13,
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      vehicle != null
                          ? '${vehicle.name} · ${vehicle.plateNumber}'
                          : (profile?.isAdmin == true
                              ? 'مدير النظام'
                              : 'سيارة مبيعات'),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DropdownSection extends StatelessWidget {
  const _DropdownSection({
    required this.title,
    required this.icon,
    required this.isExpanded,
    required this.onToggle,
    required this.children,
  });

  final String title;
  final IconData icon;
  final bool isExpanded;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // عنوان القسم القابل للطي
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onToggle();
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: isExpanded
                        ? AppColors.primary
                        : const Color(0xFF64748B),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isExpanded
                            ? AppColors.primary
                            : const Color(0xFF475569),
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // محتوى القسم المنسدل
        AnimatedCrossFade(
          firstChild: const SizedBox(width: double.infinity),
          secondChild: Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, bottom: 2),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
          crossFadeState: isExpanded
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 200),
          sizeCurve: Curves.easeOutCubic,
        ),
      ],
    );
  }
}

class _CompactDrawerTile extends StatelessWidget {
  const _CompactDrawerTile({
    required this.icon,
    required this.title,
    required this.isSelected,
    required this.onTap,
    this.badgeText,
    this.badgeColor,
    this.badgeBgColor,
  });

  final IconData icon;
  final String title;
  final bool isSelected;
  final VoidCallback onTap;
  final String? badgeText;
  final Color? badgeColor;
  final Color? badgeBgColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFFFF7ED) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: isSelected
                  ? Border.all(color: const Color(0xFFFED7AA), width: 1.0)
                  : null,
            ),
            child: Row(
              children: [
                if (isSelected)
                  Container(
                    width: 4,
                    height: 4,
                    margin: const EdgeInsetsDirectional.only(end: 5),
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                Icon(
                  icon,
                  size: 16,
                  color: isSelected
                      ? AppColors.primary
                      : const Color(0xFF64748B),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? AppColors.primary
                          : const Color(0xFF1E293B),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (badgeText != null && badgeText!.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBgColor ?? AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badgeText!,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: badgeColor ?? AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DropdownMenuFooter extends StatelessWidget {
  const _DropdownMenuFooter({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFF1F5F9), width: 1.0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // زر تسجيل الخروج المصغر والآمن
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                final confirm = await AppFeedback.confirm(
                  context,
                  title: 'تسجيل الخروج',
                  message: 'هل تريد إنهاء الوردية وتسجيل الخروج؟',
                  confirmLabel: 'تأكيد الخروج',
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFFEE2E2),
                    width: 1.0,
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      color: Color(0xFFEF4444),
                      size: 15,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'تسجيل الخروج',
                      style: TextStyle(
                        color: Color(0xFFEF4444),
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'الجملاني للأكسسوارات • v1.0',
            style: TextStyle(
              fontSize: 9,
              color: Color(0xFF94A3B8),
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
