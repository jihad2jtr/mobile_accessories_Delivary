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
import '../../state/theme_controller.dart';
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
                centerTitle: false,
                titleSpacing: 4,
                backgroundColor: AppColors.dockBlack,
                foregroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                systemOverlayStyle: SystemUiOverlayStyle.light,
                title: widget.titleWidget ??
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(7),
                            child: Image.asset(
                              'assets/images/logo.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            widget.title,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                leading: widget.leading ??
                    Builder(
                      builder: (ctx) {
                        final canPop = ModalRoute.of(ctx)?.canPop ?? false;
                        if (canPop) {
                          return const BackButton(color: Colors.white);
                        }
                        return IconButton(
                          icon: const Icon(
                            Icons.menu_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                          tooltip: 'القائمة المنسدلة',
                          onPressed: () => _openDropdownMenu(ctx, location),
                        );
                      },
                    ),
                actions: [
                  ...?widget.actions,
                  const Padding(
                    padding: EdgeInsetsDirectional.only(end: 6),
                    child: ExecutiveThemeToggleButton(),
                  ),
                  if (widget.actions == null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 12),
                      child: ExecutiveNotificationButton(
                        unread: unread,
                        onTap: () => context.push('/notifications'),
                      ),
                    )
                  else
                    const SizedBox(width: 6),
                ],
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

/// زر تبديل الوضع الليلي/النهاري في الشريط العلوي
class ExecutiveThemeToggleButton extends ConsumerWidget {
  const ExecutiveThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(themeModeProvider.notifier).toggle();
      },
      child: Tooltip(
        message: isDark ? 'الوضع النهاري' : 'الوضع الليلي',
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.darkSurface,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.darkBorder,
              width: 1,
            ),
          ),
          child: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            color: AppColors.gold,
            size: 21,
          ),
        ),
      ),
    );
  }
}

/// زر الإشعارات الدائري الداكن مع أيقونة جرس صفراء برتقالية ونقطة تنبيه
class ExecutiveNotificationButton extends StatelessWidget {
  const ExecutiveNotificationButton({
    super.key,
    required this.unread,
    required this.onTap,
  });

  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.darkSlate,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.darkBorder,
                width: 1,
              ),
            ),
            child: const Icon(
              Icons.notifications_rounded,
              color: AppColors.gold,
              size: 22,
            ),
          ),
          if (unread > 0)
            PositionedDirectional(
              top: -1,
              end: -1,
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: AppColors.badgeOrange,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.dockBlack, width: 1.8),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// رسام الشريط السفلي المنحني الفاخر مع نتوء ناعم متصل فوق التبويب النشط
class _CurvedDockPainter extends CustomPainter {
  const _CurvedDockPainter({
    required this.bumpCenterX,
    required this.color,
    this.bumpHeight = 16.0,
    this.bumpHalfWidth = 44.0,
  });

  final double bumpCenterX;
  final Color color;
  final double bumpHeight;
  final double bumpHalfWidth;
  static const double cornerRadius = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    final topY = bumpHeight;
    final w = size.width;
    final h = size.height;

    final path = Path();
    // البدء من الزاوية اليسرى بعد الانحناء العلوي
    path.moveTo(0, topY + cornerRadius);
    path.quadraticBezierTo(0, topY, cornerRadius, topY);

    final leftBump = (bumpCenterX - bumpHalfWidth).clamp(cornerRadius, w - cornerRadius);
    final rightBump = (bumpCenterX + bumpHalfWidth).clamp(cornerRadius, w - cornerRadius);

    path.lineTo(leftBump, topY);

    // النتوء المنحني الناعم (Cubic Bezier Bump)
    path.cubicTo(
      leftBump + bumpHalfWidth * 0.45,
      topY,
      bumpCenterX - bumpHalfWidth * 0.45,
      0,
      bumpCenterX,
      0,
    );
    path.cubicTo(
      bumpCenterX + bumpHalfWidth * 0.45,
      0,
      rightBump - bumpHalfWidth * 0.45,
      topY,
      rightBump,
      topY,
    );

    path.lineTo(w - cornerRadius, topY);
    path.quadraticBezierTo(w, topY, w, topY + cornerRadius);
    path.lineTo(w, h);
    path.lineTo(0, h);
    path.close();

    // ظل علوي ناعم
    canvas.drawShadow(
      path,
      const Color(0x40161616),
      10,
      false,
    );

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CurvedDockPainter oldDelegate) =>
      oldDelegate.bumpCenterX != bumpCenterX || oldDelegate.color != color;
}

/// الشريط السفلي للمندوب بتصميم الشريط الداكن المنحني والزر الذهبي العائم
class _DistributorBottomBar extends StatelessWidget {
  const _DistributorBottomBar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final isInvoices =
        location == '/invoices' || location.startsWith('/invoices/');
    final isStock = location == '/stock';
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return SizedBox(
      height: 82 + bottomPadding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final centerX = width / 2;

          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _CurvedDockPainter(
                    bumpCenterX: centerX,
                    color: AppColors.dockDark,
                    bumpHeight: 16,
                    bumpHalfWidth: 46,
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: bottomPadding,
                height: 64,
                child: Row(
                  children: [
                    // فواتيري (في اليمين في RTL)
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
                    // مساحة للزر الذهبي المركزي
                    const SizedBox(width: 92),
                    // مخزوني (في اليسار في RTL)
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
              Positioned(
                bottom: 24 + bottomPadding,
                child: _ElevatedInvoiceButton(
                  onTap: () => context.push('/invoice/new'),
                ),
              ),
              Positioned(
                bottom: 6 + bottomPadding,
                child: const Text(
                  'إنشاء فاتورة',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.gold,
                  ),
                ),
              ),
            ],
          );
        },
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
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.dockBlack, width: 3),
            boxShadow: AppShadows.fabGlow,
          ),
          child: const Icon(
            Icons.add_rounded,
            color: AppColors.dockBlack,
            size: 30,
          ),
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
    final color = isSelected ? AppColors.primary : AppColors.ofMuted(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 25),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// الشريط السفلي المنحني للإدارة: أسود فحمي + زر مختار أصفر برتقالي + حركة انتقال سلسة
class _AdminBottomBar extends StatefulWidget {
  const _AdminBottomBar({required this.location, required this.unread});

  final String location;
  final int unread;

  @override
  State<_AdminBottomBar> createState() => _AdminBottomBarState();
}

class _AdminBottomBarState extends State<_AdminBottomBar> {
  static int _lastSelectedIndex = 0;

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
  ];

  late int _fromIndex;

  @override
  void initState() {
    super.initState();
    _fromIndex = _lastSelectedIndex;
    final current = _indexFor(widget.location, _tabs);
    _lastSelectedIndex = current;
  }

  @override
  void didUpdateWidget(covariant _AdminBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _indexFor(widget.location, _tabs);
    if (next != _lastSelectedIndex) {
      _fromIndex = _lastSelectedIndex;
      _lastSelectedIndex = next;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = _indexFor(widget.location, _tabs);
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return SizedBox(
      height: 84 + bottomPadding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final slotWidth = width / _tabs.length;

          double xForIndex(int idx) {
            final visual = isRtl ? (_tabs.length - 1 - idx) : idx;
            return slotWidth * (visual + 0.5);
          }

          final beginX = xForIndex(_fromIndex);
          final endX = xForIndex(currentIndex);

          return TweenAnimationBuilder<double>(
            key: ValueKey('dock_${_fromIndex}_$currentIndex'),
            tween: Tween<double>(begin: beginX, end: endX),
            duration: const Duration(milliseconds: 340),
            curve: Curves.easeOutBack,
            builder: (context, animX, _) {
              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  // خلفية الشريط السوداء مع النتوء المنحني المتحرك بسلاسة
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _CurvedDockPainter(
                        bumpCenterX: animX,
                        color: AppColors.dockBlack,
                        bumpHeight: 17,
                        bumpHalfWidth: 46,
                      ),
                    ),
                  ),
                  // عناصر التبويبات
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: bottomPadding,
                    height: 64,
                    child: Row(
                      children: [
                        for (var i = 0; i < _tabs.length; i++)
                          Expanded(
                            child: _AdminDockItem(
                              tab: _tabs[i],
                              isSelected: i == currentIndex,
                              showDot:
                                  _tabs[i].badgeCount > 0 && widget.unread > 0,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                if (i != currentIndex) {
                                  context.go(_tabs[i].path);
                                }
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  // الدائرة الصفراء البرتقالية البارزة فوق التبويب النشط
                  Positioned(
                    left: animX - 28,
                    bottom: 26 + bottomPadding,
                    child: GestureDetector(
                      onTap: () => HapticFeedback.selectionClick(),
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: AppColors.dockBlack, width: 3),
                          boxShadow: AppShadows.fabGlow,
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          transitionBuilder: (child, anim) => ScaleTransition(
                            scale: anim,
                            child: child,
                          ),
                          child: Icon(
                            _tabs[currentIndex].activeIcon,
                            key: ValueKey(_tabs[currentIndex].path),
                            color: AppColors.dockBlack,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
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

class _AdminDockItem extends StatelessWidget {
  const _AdminDockItem({
    required this.tab,
    required this.isSelected,
    required this.showDot,
    required this.onTap,
  });

  final _Tab tab;
  final bool isSelected;
  final bool showDot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (!isSelected) ...[
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      tab.icon,
                      color: AppColors.ofMuted(context),
                      size: 24,
                    ),
                    if (showDot)
                      PositionedDirectional(
                        top: -2,
                        end: -3,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: AppColors.badgeOrange,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
              ],
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: isSelected ? 11.5 : 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.ofMuted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.ofBorder(context),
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
                        badgeColor: AppColors.purple,
                        badgeBgColor: AppColors.purpleSoft,
                        isSelected: location == '/invoices',
                        onTap: () => _navigate('/invoices'),
                      ),
                      _CompactDrawerTile(
                        icon: Icons.inventory_2_rounded,
                        title: 'مخزوني',
                        badgeText: stockCount > 0 ? '$stockCount' : null,
                        badgeColor: AppColors.primary,
                        badgeBgColor: AppColors.primarySoft,
                        isSelected: location == '/stock',
                        onTap: () => _navigate('/stock'),
                      ),
                      _CompactDrawerTile(
                        icon: Icons.store_rounded,
                        title: 'المحلات والعملاء',
                        badgeText: shopsCount > 0 ? '$shopsCount' : null,
                        badgeColor: AppColors.info,
                        badgeBgColor: AppColors.infoSoft,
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
                        badgeColor: AppColors.danger,
                        badgeBgColor: AppColors.dangerSoft,
                        isSelected: location == '/notifications',
                        onTap: () => _navigate('/notifications', push: true),
                      ),
                      _CompactDrawerTile(
                        icon: Icons.print_rounded,
                        title: 'إعدادات الطابعة',
                        badgeText: 'متصل',
                        badgeColor: AppColors.success,
                        badgeBgColor: AppColors.successSoft,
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
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        border: Border(
          bottom: BorderSide(color: AppColors.ofBorder(context), width: 1.0),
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
                      color: AppColors.ofSurface(context),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppColors.ofBorder(context),
                        width: 0.8,
                      ),
                    ),
                    child: Image.asset(
                      'assets/images/logo.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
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
                  decoration: BoxDecoration(
                    color: AppColors.ofSurfaceSubtle(context),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    color: AppColors.ofMuted(context),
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
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.ofSurface(context), width: 1.5),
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
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: AppColors.ofTextPrimary(context),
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
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ofMuted(context),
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
                        : AppColors.ofMuted(context),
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
                            : AppColors.ofTextSecondary(context),
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: AppColors.ofMuted(context),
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
              color: isSelected ? AppColors.ofSelectedTile(context) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: isSelected
                  ? Border.all(color: AppColors.ofSelectedTileBorder(context), width: 1.0)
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
                      : AppColors.ofMuted(context),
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
                          : AppColors.ofTextPrimary(context),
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
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        border: Border(top: BorderSide(color: AppColors.ofBorder(context), width: 1.0)),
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
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.dangerBorder,
                    width: 1.0,
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      color: AppColors.danger,
                      size: 15,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'تسجيل الخروج',
                      style: TextStyle(
                        color: AppColors.danger,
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
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                    letterSpacing: -0.1,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.ofMuted(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(
            Icons.chevron_left_rounded,
            color: AppColors.ofMuted(context),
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
