import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/user_models.dart';
import '../../data/services/app_update_service.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/theme_controller.dart';
import '../../widgets/app_widgets.dart';
import '../customer/design/customer_design_system.dart';
import '../customer/state/customer_cart_provider.dart';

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

/// يفتح القائمة المنسدلة الذكية من أي صفحة داخل التطبيق.
void openAppDropdownMenu(BuildContext shellContext, String currentLocation) {
  HapticFeedback.lightImpact();
  showGeneralDialog(
    context: shellContext,
    barrierDismissible: true,
    barrierLabel: 'إغلاق القائمة',
    barrierColor: AppColors.scrim.withValues(alpha: 0.35),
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
              color: AppColors.transparent,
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
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

class _AppShellState extends ConsumerState<AppShell> {
  static String? _promptedUpdateVersion;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  String? _installedVersion;
  String? _autoDownloadStartedForVersion;

  @override
  void initState() {
    super.initState();
    _loadInstalledVersion();
  }

  Future<void> _loadInstalledVersion() async {
    try {
      final v = await AppUpdateService().getCurrentVersion();
      if (mounted && v.trim().isNotEmpty) {
        setState(() => _installedVersion = v.trim());
      }
    } catch (_) {
      // Ignore version lookup failures on unsupported platforms/tests.
    }
  }

  Future<void> _showAutoUpdateDialog(AppUpdateConfig cfg, String apkPath) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.system_update_rounded, color: AppColors.primary),
            SizedBox(width: 8),
            Expanded(child: Text('تحديث جديد متوفر')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'يوجد إصدار جديد متوفر (${cfg.version}). هل تريد التحديث الآن؟',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ofTextPrimary(dCtx),
              ),
            ),
            if (cfg.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                cfg.notes.trim(),
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.ofTextSecondary(dCtx),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('لاحقاً'),
          ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.of(dCtx).pop();
              await const AppUpdateService().installApk(apkPath);
            },
            icon: const Icon(Icons.install_mobile_rounded, size: 18),
            label: const Text('تحديث الآن'),
          ),
        ],
      ),
    );
  }

  void _openDropdownMenu(BuildContext shellContext, String currentLocation) =>
      openAppDropdownMenu(shellContext, currentLocation);

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    if (profile != null && profile.isPermanentlyBanned) {
      return Scaffold(
        backgroundColor: AppColors.ofBg(context),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.block_rounded,
                    size: 64,
                    color: AppColors.ofDanger(context),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'تم حظر هذا الحساب نهائياً',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'يرجى التواصل مع الإدارة للمزيد من التفاصيل.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () =>
                        ref.read(authControllerProvider.notifier).signOut(),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('تسجيل الخروج'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final isAdmin = profile?.isAdmin ?? false;
    final updateCfg = ref.watch(appUpdateConfigProvider).valueOrNull;
    if (!isAdmin &&
        updateCfg != null &&
        _installedVersion != null &&
        updateCfg.isForceUpdateRequired(_installedVersion!)) {
      return PopScope(
        canPop: false,
        child: _ForceUpdateBlockedView(
          config: updateCfg,
          currentVersion: _installedVersion!,
        ),
      );
    }

    // بدء التحميل التلقائي في الخلفية فور توفر إصدار أحدث وعرض نافذة التثبيت للمستخدم (عميل / مندوب / أدمن)
    if (updateCfg != null &&
        _installedVersion != null &&
        updateCfg.isNewerThan(_installedVersion!) &&
        _autoDownloadStartedForVersion != updateCfg.version) {
      _autoDownloadStartedForVersion = updateCfg.version;
      Future.microtask(() async {
        try {
          final apkPath =
              await const AppUpdateService().downloadUpdateIfAvailable(updateCfg);
          if (!mounted || apkPath == null) return;
          if (_promptedUpdateVersion == updateCfg.version) return;
          _promptedUpdateVersion = updateCfg.version;
          await _showAutoUpdateDialog(updateCfg, apkPath);
        } catch (_) {
          // تجاهل بصمت في حال تعذّر التحميل التلقائي
        }
      });
    }

    final isCustomer = profile?.isCustomer ?? false;
    final location = GoRouterState.of(context).matchedLocation;
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final homeLocation = isAdmin
        ? '/dashboard'
        : (isCustomer ? '/customer-home' : '/home');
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
        drawerScrimColor: AppColors.scrim.withValues(alpha: 0.45),
        drawer: widget.drawer,
        appBar: widget.showAppBar
            ? AppBar(
                centerTitle: false,
                titleSpacing: 4,
                backgroundColor: isCustomer
                    ? CustomerColors.card(context)
                    : AppColors.ofSurface(context),
                foregroundColor: AppColors.ofTextPrimary(context),
                surfaceTintColor: AppColors.transparent,
                elevation: 0,
                shape: Border(
                  bottom: BorderSide(
                    color: AppColors.ofBorder(context),
                    width: 0.9,
                  ),
                ),
                systemOverlayStyle: isDark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark,
                title:
                    widget.titleWidget ??
                    Text(
                      widget.title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                leading:
                    widget.leading ??
                    Builder(
                      builder: (ctx) {
                        final canPop = ModalRoute.of(ctx)?.canPop ?? false;
                        if (canPop) {
                          return BackButton(
                            color: AppColors.ofTextPrimary(context),
                          );
                        }
                        return IconButton(
                          icon: Container(
                            width: 32,
                            height: 32,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: AppColors.ofBorder(context),
                                width: 0.8,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: Image.asset(
                                'assets/images/logo.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          tooltip: 'فتح القائمة الجانبية',
                          onPressed: () => _openDropdownMenu(ctx, location),
                        );
                      },
                    ),
                actions: [
                  ...?widget.actions,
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
        bottomNavigationBar: isCustomer
            ? _CustomerBottomBar(location: location)
            : AppFloatingDock(
                child: isAdmin
                    ? _AdminBottomBar(location: location, unread: unread)
                    : _DistributorBottomBar(location: location),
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
              color: AppColors.ofSurfaceSubtle(context),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ofBorder(context), width: 1),
            ),
            child: const Icon(
              Icons.notifications_rounded,
              color: AppColors.primary,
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
                  border: Border.all(
                    color: AppColors.ofSurface(context),
                    width: 1.8,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// شريط تنقّل سفلي احترافي موحّد لصفحات العميل (المتجر · طلباتي · السلة · الضمان).
class _CustomerBottomBar extends ConsumerWidget {
  const _CustomerBottomBar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isHome = location == '/customer-home';
    final isRequests = location == '/customer-requests';
    final isCart = location == '/customer-cart';
    final isChat = location == '/customer-chat' || location.startsWith('/chat/');
    final unreadChat = ref.watch(unreadChatCountProvider(true)).valueOrNull ?? 0;

    final pendingCount =
        ref
            .watch(invoiceRequestsProvider)
            .valueOrNull
            ?.where((r) => r.status == InvoiceRequestStatus.pending)
            .length ??
        0;

    final cartState = ref.watch(customerCartProvider);
    final stock = ref.watch(customerLineContextProvider).valueOrNull?.stock;
    final allProducts = cartState.unlimitedIds.isNotEmpty
        ? ref.watch(activeProductsProvider).valueOrNull
        : null;
    final cartCount = stock != null
        ? CustomerCartSummary.fromStock(
            cartState,
            stock,
            allProducts: allProducts,
          ).totalUnits
        : cartState.totalRawUnits;

    return Container(
      decoration: BoxDecoration(
        color: CustomerColors.card(context),
        border: Border(
          top: BorderSide(color: CustomerColors.border(context), width: 0.9),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Positioned.fill(
                child: Row(
                  children: [
                    _CustomerNavItem(
                      icon: isHome
                          ? Icons.storefront_rounded
                          : Icons.storefront_outlined,
                      label: 'المتجر',
                      isSelected: isHome,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (!isHome) context.go('/customer-home');
                      },
                    ),
                    _CustomerNavItem(
                      icon: isRequests
                          ? Icons.receipt_long_rounded
                          : Icons.receipt_long_outlined,
                      label: 'طلباتي',
                      badgeCount: pendingCount,
                      badgeColor: CustomerColors.navyMid,
                      isSelected: isRequests,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (!isRequests) context.go('/customer-requests');
                      },
                    ),
                    const SizedBox(width: 72),
                    _CustomerNavItem(
                      icon: isChat
                          ? Icons.chat_bubble_rounded
                          : Icons.chat_bubble_outline_rounded,
                      label: 'المحادثة',
                      badgeCount: unreadChat,
                      badgeColor: CustomerColors.danger,
                      isSelected: isChat,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (!isChat) context.push('/customer-chat');
                      },
                    ),
                    _CustomerNavItem(
                      icon: location == '/notifications'
                          ? Icons.notifications_rounded
                          : Icons.notifications_outlined,
                      label: 'الإشعارات',
                      isSelected: location == '/notifications',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (location != '/notifications') {
                          context.push('/notifications');
                        }
                      },
                    ),
                  ],
                ),
              ),
              Positioned(
                top: -14,
                child: _ElevatedCustomerCartButton(
                  isSelected: isCart,
                  cartCount: cartCount,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (!isCart) context.go('/customer-cart');
                  },
                ),
              ),
              Positioned(
                bottom: 3,
                child: IgnorePointer(
                  child: Text(
                    'السلة',
                    style: TextStyle(
                      fontFamily: CustomerText.fontFamily,
                      fontSize: 10.5,
                      fontWeight: isCart ? FontWeight.w700 : FontWeight.w600,
                      color: isCart
                          ? CustomerColors.brandOrangeDark
                          : CustomerColors.textSecondary(context),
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

class _ElevatedCustomerCartButton extends StatelessWidget {
  const _ElevatedCustomerCartButton({
    required this.isSelected,
    required this.cartCount,
    required this.onTap,
  });

  final bool isSelected;
  final int cartCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  CustomerColors.brandOrange,
                  CustomerColors.brandOrangeDark,
                ],
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: CustomerColors.card(context),
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: CustomerColors.brandOrange.withValues(
                    alpha: isSelected ? 0.45 : 0.28,
                  ),
                  blurRadius: isSelected ? 14 : 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              isSelected
                  ? Icons.shopping_cart_rounded
                  : Icons.shopping_cart_outlined,
              color: Colors.white,
              size: 24,
            ),
          ),
          if (cartCount > 0)
            PositionedDirectional(
              top: -2,
              end: -2,
              child: Container(
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: CustomerColors.navy,
                  borderRadius: CustomerRadius.borderPill,
                  border: Border.all(color: Colors.white, width: 1.4),
                ),
                alignment: Alignment.center,
                child: Text(
                  cartCount > 99 ? '99+' : '$cartCount',
                  style: const TextStyle(
                    fontFamily: CustomerText.fontFamily,
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CustomerNavItem extends StatelessWidget {
  const _CustomerNavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.badgeCount = 0,
    this.badgeColor = CustomerColors.brandOrange,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final int badgeCount;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    final activeColor = CustomerColors.brandOrange;
    final inactiveColor = CustomerColors.textMuted(context);
    final color = isSelected ? activeColor : inactiveColor;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 2.5,
              width: isSelected ? 28 : 0,
              decoration: BoxDecoration(
                color: activeColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(icon, size: 22, color: color),
                      if (badgeCount > 0)
                        PositionedDirectional(
                          top: -5,
                          end: -10,
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 16,
                              minHeight: 16,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: CustomerRadius.borderPill,
                              border: Border.all(
                                color: CustomerColors.card(context),
                                width: 1.4,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              badgeCount > 99 ? '99+' : '$badgeCount',
                              style: const TextStyle(
                                fontFamily: CustomerText.fontFamily,
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: CustomerText.fontFamily,
                      fontSize: 11,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: color,
                      height: 1.2,
                    ),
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

class _DistributorBottomBar extends StatelessWidget {
  const _DistributorBottomBar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final isInvoices =
        location == '/invoices' || location.startsWith('/invoices/');
    final isStock = location == '/stock';

    return SizedBox(
      height: 72,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned.fill(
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
            top: -14,
            child: _ElevatedInvoiceButton(
              onTap: () => context.push('/invoice/new'),
            ),
          ),
          Positioned(
            bottom: 4,
            child: Text(
              'إنشاء فاتورة',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ofTextSecondary(context),
              ),
            ),
          ),
        ],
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
            border: Border.all(color: AppColors.ofSurface(context), width: 3),
            boxShadow: AppShadows.fabGlow,
          ),
          child: const Icon(
            Icons.add_rounded,
            color: AppColors.white,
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
    final selectedColor = AppColors.white;
    final unselectedColor = AppColors.ofTextSecondary(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Material(
        color: AppColors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(
              gradient: isSelected ? AppColors.activePillGradient : null,
              borderRadius: BorderRadius.circular(AppRadius.md),
              boxShadow: isSelected ? AppShadows.fabGlow : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: isSelected ? selectedColor : unselectedColor,
                  size: 23,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? selectedColor : unselectedColor,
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

/// شريط عائم للإدارة بحبوب نشطة بتدرج Coral-Orange.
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
  ];

  @override
  Widget build(BuildContext context) {
    final currentIndex = _indexFor(location);

    return SizedBox(
      height: 72,
      child: Row(
        children: [
          for (var i = 0; i < _tabs.length; i++)
            Expanded(
              child: _AdminDockItem(
                tab: _tabs[i],
                isSelected: i == currentIndex,
                showDot: _tabs[i].badgeCount > 0 && unread > 0,
                onTap: () {
                  HapticFeedback.selectionClick();
                  if (i != currentIndex) context.go(_tabs[i].path);
                },
              ),
            ),
        ],
      ),
    );
  }

  static int _indexFor(String location) {
    for (var i = 0; i < _tabs.length; i++) {
      if (location == _tabs[i].path ||
          location.startsWith('${_tabs[i].path}/')) {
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
      child: Material(
        color: AppColors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            decoration: BoxDecoration(
              gradient: isSelected ? AppColors.activePillGradient : null,
              borderRadius: BorderRadius.circular(AppRadius.md),
              boxShadow: isSelected ? AppShadows.fabGlow : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      isSelected ? tab.activeIcon : tab.icon,
                      color: isSelected
                          ? AppColors.white
                          : AppColors.ofTextSecondary(context),
                      size: 23,
                    ),
                    if (showDot)
                      PositionedDirectional(
                        top: -2,
                        end: -3,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.coralLight,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isSelected ? 10.5 : 10,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? AppColors.white
                        : AppColors.ofTextSecondary(context),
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
  const AppDropdownMenuCard({super.key, this.currentLocation, this.onNavigate});

  final String? currentLocation;
  final void Function(String path, {bool push})? onNavigate;

  @override
  ConsumerState<AppDropdownMenuCard> createState() =>
      _AppDropdownMenuCardState();
}

class _AppDropdownMenuCardState extends ConsumerState<AppDropdownMenuCard> {
  // الصفحات المتاحة من الشاشة الرئيسية لا تتكرر في القائمة الجانبية.
  static const _adminHomeRoutes = <String>{
    '/orders',
    '/central-stock',
    '/fleet',
    '/expenses',
    '/stock-movements',
    '/live-map',
    '/users',
    '/shops',
    '/products',
    '/phones',
    '/offers',
    '/whatsapp-settings',
    '/exchange-rate',
    '/warranties',
    '/customer-pages-settings',
  };
  static const _distributorHomeRoutes = <String>{
    '/invoice/new',
    '/invoices',
    '/stock',
    '/expenses',
    '/shops',
    '/live-map',
  };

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
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final location = widget.currentLocation ?? '';
    final isAdmin = profile?.isAdmin ?? false;
    final isCustomer = profile?.isCustomer ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (isCustomer) {
      return _CustomerDropdownMenuCard(
        profile: profile,
        currentLocation: location,
        unread: unread,
        onNavigate: _navigate,
      );
    }

    final homeRoutes = isAdmin ? _adminHomeRoutes : _distributorHomeRoutes;

    return Container(
      width: 295,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.80,
      ),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.ofBorder(context), width: 0.9),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xl),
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
                  _CompactDrawerTile(
                    icon: isCustomer
                        ? Icons.storefront_rounded
                        : Icons.dashboard_rounded,
                    title: isCustomer ? 'المتجر' : 'الرئيسية',
                    isSelected:
                        location == '/home' ||
                        location == '/dashboard' ||
                        location == '/customer-home',
                    onTap: () => _navigate(
                      isAdmin
                          ? '/dashboard'
                          : (isCustomer ? '/customer-home' : '/home'),
                    ),
                  ),
                  if (isCustomer) ...[
                    _CompactDrawerTile(
                      icon: Icons.receipt_long_rounded,
                      title: 'طلباتي',
                      isSelected: location == '/customer-requests',
                      onTap: () => _navigate('/customer-requests'),
                    ),
                    _CompactDrawerTile(
                      icon: Icons.shopping_cart_rounded,
                      title: 'سلة التسوق',
                      isSelected: location == '/customer-cart',
                      onTap: () => _navigate('/customer-cart'),
                    ),
                  ],
                  if (!isCustomer)
                    _CompactDrawerTile(
                      icon: Icons.forum_outlined,
                      title: 'محادثات العملاء',
                      badgeText:
                          (ref.watch(unreadChatCountProvider(false)).valueOrNull ??
                                  0) >
                              0
                          ? '${ref.watch(unreadChatCountProvider(false)).valueOrNull}'
                          : null,
                      badgeColor: AppColors.primary,
                      badgeBgColor: AppColors.primarySoft,
                      isSelected: location == '/chats',
                      onTap: () => _navigate('/chats', push: true),
                    ),
                  if (!homeRoutes.contains('/notifications'))
                    _CompactDrawerTile(
                      icon: Icons.notifications_rounded,
                      title: 'التنبيهات',
                      badgeText: unread > 0 ? '$unread' : null,
                      badgeColor: AppColors.danger,
                      badgeBgColor: AppColors.dangerSoft,
                      isSelected: location == '/notifications',
                      onTap: () => _navigate('/notifications', push: true),
                    ),
                  if (!isCustomer && !homeRoutes.contains('/printer'))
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
                    icon: Icons.qr_code_scanner_rounded,
                    title: 'فحص حالة الضمان',
                    isSelected: location == '/warranty-check',
                    onTap: () => _navigate('/warranty-check', push: true),
                  ),
                  if (!isCustomer)
                    _CompactDrawerTile(
                      icon: Icons.person_rounded,
                      title: 'الملف الشخصي',
                      isSelected: location == '/profile',
                      onTap: () => _navigate('/profile', push: true),
                    ),
                  _CompactDrawerTile(
                    icon: Icons.system_update_rounded,
                    title: 'البحث عن تحديثات',
                    isSelected: false,
                    onTap: () {
                      final rootCtx =
                          Navigator.of(context, rootNavigator: true).context;
                      Navigator.of(context).pop();
                      showDialog<void>(
                        context: rootCtx,
                        builder: (_) => const _CustomerUpdateCheckDialog(),
                      );
                    },
                  ),
                  _CompactDrawerTile(
                    icon: isDark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                    title: isDark ? 'الوضع النهاري' : 'الوضع الليلي',
                    isSelected: false,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(themeModeProvider.notifier).toggle();
                    },
                  ),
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

class _DropdownMenuHeader extends ConsumerWidget {
  const _DropdownMenuHeader({required this.profile, required this.ctxAsync});

  final Profile? profile;
  final AsyncValue<MyContext> ctxAsync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctx = ctxAsync.valueOrNull;
    final vehicle = ctx?.vehicle;
    final name = profile?.displayName ?? 'المستخدم';
    final initial = name.trim().isNotEmpty ? name.trim().characters.first : 'م';
    final model = vehicle?.model?.trim();
    final isCustomer = profile?.isCustomer == true;
    final customerShopName = isCustomer
        ? ref.watch(customerLineContextProvider).valueOrNull?.shop?.name
        : null;
    final vehicleLabel = isCustomer
        ? ((customerShopName != null && customerShopName.trim().isNotEmpty)
              ? customerShopName.trim()
              : 'حساب عميل')
        : (vehicle != null
              ? [
                  vehicle.name,
                  if (model != null && model.isNotEmpty) model,
                ].join(' · ')
              : (profile?.isAdmin == true
                    ? 'مدير النظام'
                    : 'لم تُسند إليك سيارة'));

    final isDark = AppColors.isDark(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF9A3412), Color(0xFF431407)]
              : const [Color(0xFFF97316), Color(0xFFFB923C)],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // رأس القائمة: شارة وشعار الجملاني + زر الإغلاق الدائري
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Image.asset(
                        'assets/images/logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        'الجملاني للأكسسوارات',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.22),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: AppColors.white,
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
                      color: AppColors.white,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: AppColors.primaryDark,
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
                        border: Border.all(
                          color: AppColors.white,
                          width: 1.5,
                        ),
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
                              color: AppColors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Icon(
                          Icons.verified_rounded,
                          color: AppColors.white,
                          size: 13,
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      vehicleLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: AppColors.white.withValues(alpha: 0.90),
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
    final isDark = AppColors.isDark(context);
    final selectedBg =
        isDark ? AppColors.primarySoftDark : AppColors.primarySoft;
    final selectedFg = isDark ? AppColors.primaryLight : AppColors.primaryDark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Material(
        color: AppColors.transparent,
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
              color: isSelected ? selectedBg : null,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Row(
              children: [
                if (isSelected)
                  Container(
                    width: 4,
                    height: 4,
                    margin: const EdgeInsetsDirectional.only(end: 5),
                    decoration: BoxDecoration(
                      color: selectedFg,
                      shape: BoxShape.circle,
                    ),
                  ),
                Icon(
                  icon,
                  size: 16,
                  color: isSelected
                      ? selectedFg
                      : AppColors.ofTextSecondary(context),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? selectedFg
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
        border: Border(
          top: BorderSide(color: AppColors.ofBorder(context), width: 0.9),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // زر تسجيل الخروج المصغر والآمن
          Material(
            color: AppColors.transparent,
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
                  color: AppColors.ofDanger(context).withValues(
                    alpha: AppColors.isDark(context) ? 0.16 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.ofDanger(context).withValues(alpha: 0.30),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      color: AppColors.ofDanger(context),
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'تسجيل الخروج',
                      style: TextStyle(
                        color: AppColors.ofDanger(context),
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
          Text(
            'الجملاني للأكسسوارات • v1.0',
            style: TextStyle(
              fontSize: 9,
              color: AppColors.ofMuted(context),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// القائمة المنسدلة للعميل بنفس نمط المتجر العصري:
/// تدرج برتقالي علوي مع شعار وهوية العميل + قائمة بيضاء نظيفة + زر خروج أنيق.
class _CustomerDropdownMenuCard extends ConsumerWidget {
  const _CustomerDropdownMenuCard({
    required this.profile,
    required this.currentLocation,
    required this.unread,
    required this.onNavigate,
  });

  final Profile? profile;
  final String currentLocation;
  final int unread;
  final void Function(String path, {bool push}) onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = CustomerColors.isDark(context);
    final customerCtx = ref.watch(customerLineContextProvider).valueOrNull;
    final shopName = customerCtx?.shop?.name.trim();
    final name = profile?.displayName ?? 'العميل';
    final initial = name.trim().isNotEmpty ? name.trim().characters.first : 'ع';

    final pendingCount = ref
            .watch(invoiceRequestsProvider)
            .valueOrNull
            ?.where((r) => r.status == InvoiceRequestStatus.pending)
            .length ??
        0;

    final cartState = ref.watch(customerCartProvider);
    final allProducts = cartState.unlimitedIds.isNotEmpty
        ? ref.watch(activeProductsProvider).valueOrNull
        : null;
    final cartCount = customerCtx != null
        ? CustomerCartSummary.fromStock(
            cartState,
            customerCtx.stock,
            allProducts: allProducts,
          ).totalUnits
        : cartState.totalRawUnits;

    return Container(
      width: 240,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.68,
      ),
      decoration: BoxDecoration(
        color: CustomerColors.card(context),
        borderRadius: CustomerRadius.borderLg,
        border: Border.all(color: CustomerColors.border(context), width: 0.9),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: CustomerRadius.borderLg,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // الترويسة البرتقالية المتدرجة المدمجة
            Container(
              padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? const [Color(0xFF9A3412), Color(0xFF431407)]
                      : const [Color(0xFFF97316), Color(0xFFFB923C)],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Image.asset(
                          'assets/images/logo.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'الجملاني للاتصالات',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: CustomerText.fontFamily,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: CustomerRadius.borderPill,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initial,
                          style: const TextStyle(
                            fontFamily: CustomerText.fontFamily,
                            color: CustomerColors.brandOrangeDark,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: CustomerText.fontFamily,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              (shopName != null && shopName.isNotEmpty)
                                  ? shopName
                                  : 'حساب عميل',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: CustomerText.fontFamily,
                                fontSize: 10.5,
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // عناصر القائمة البيضاء النظيفة
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                children: [
                  _CustomerMenuTile(
                    icon: Icons.storefront_rounded,
                    title: 'المتجر',
                    isSelected: currentLocation == '/customer-home',
                    onTap: () => onNavigate('/customer-home'),
                  ),
                  _CustomerMenuTile(
                    icon: Icons.receipt_long_rounded,
                    title: 'طلباتي',
                    badgeText: pendingCount > 0 ? '$pendingCount' : null,
                    badgeColor: CustomerColors.navyMid,
                    isSelected: currentLocation == '/customer-requests',
                    onTap: () => onNavigate('/customer-requests'),
                  ),
                  _CustomerMenuTile(
                    icon: Icons.shopping_cart_rounded,
                    title: 'سلة التسوق',
                    badgeText: cartCount > 0 ? '$cartCount' : null,
                    badgeColor: CustomerColors.brandOrange,
                    isSelected: currentLocation == '/customer-cart',
                    onTap: () => onNavigate('/customer-cart'),
                  ),
                  _CustomerMenuTile(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'محادثة الإدارة',
                    badgeText:
                        (ref.watch(unreadChatCountProvider(true)).valueOrNull ??
                                0) >
                            0
                        ? '${ref.watch(unreadChatCountProvider(true)).valueOrNull}'
                        : null,
                    badgeColor: CustomerColors.danger,
                    isSelected: currentLocation == '/customer-chat',
                    onTap: () => onNavigate('/customer-chat', push: true),
                  ),
                  _CustomerMenuTile(
                    icon: Icons.notifications_rounded,
                    title: 'التنبيهات',
                    badgeText: unread > 0 ? '$unread' : null,
                    badgeColor: CustomerColors.danger,
                    isSelected: currentLocation == '/notifications',
                    onTap: () => onNavigate('/notifications', push: true),
                  ),
                  _CustomerMenuTile(
                    icon: Icons.qr_code_scanner_rounded,
                    title: 'فحص حالة الضمان',
                    isSelected: currentLocation == '/warranty-check',
                    onTap: () => onNavigate('/warranty-check'),
                  ),
                  _CustomerMenuTile(
                    icon: Icons.system_update_rounded,
                    title: 'البحث عن تحديثات',
                    isSelected: false,
                    onTap: () {
                      final rootCtx = Navigator.of(context, rootNavigator: true).context;
                      Navigator.of(context).pop();
                      showDialog<void>(
                        context: rootCtx,
                        builder: (_) => const _CustomerUpdateCheckDialog(),
                      );
                    },
                  ),
                  _CustomerMenuTile(
                    icon: isDark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                    title: isDark ? 'الوضع النهاري' : 'الوضع الليلي',
                    isSelected: false,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(themeModeProvider.notifier).toggle();
                    },
                  ),
                ],
              ),
            ),

            // تذييل القائمة وزر تسجيل الخروج
            Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              decoration: BoxDecoration(
                color: CustomerColors.canvas(context),
                border: Border(
                  top: BorderSide(color: CustomerColors.border(context)),
                ),
              ),
              child: CustomerButton(
                label: 'تسجيل الخروج',
                icon: Icons.logout_rounded,
                variant: CustomerButtonVariant.danger,
                height: 34,
                fontSize: 11.5,
                isFullWidth: true,
                onPressed: () async {
                  final confirm = await AppFeedback.confirm(
                    context,
                    title: 'تسجيل الخروج',
                    message: 'هل تريد تسجيل الخروج من حسابك؟',
                    confirmLabel: 'تأكيد الخروج',
                    destructive: true,
                  );
                  if (!confirm) return;
                  final authNotifier = ref.read(
                    authControllerProvider.notifier,
                  );
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                  try {
                    await authNotifier.signOut();
                  } catch (e) {
                    debugPrint('Sign out error: $e');
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerMenuTile extends StatelessWidget {
  const _CustomerMenuTile({
    required this.icon,
    required this.title,
    required this.isSelected,
    required this.onTap,
    this.badgeText,
    this.badgeColor = CustomerColors.brandOrange,
  });

  final IconData icon;
  final String title;
  final bool isSelected;
  final VoidCallback onTap;
  final String? badgeText;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    final fg = isSelected
        ? CustomerColors.primaryText(context)
        : CustomerColors.textPrimary(context);
    final iconCol = isSelected
        ? CustomerColors.brandOrange
        : CustomerColors.textSecondary(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: isSelected
            ? CustomerColors.primarySoft(context)
            : Colors.transparent,
        borderRadius: CustomerRadius.borderSm,
        child: InkWell(
          borderRadius: CustomerRadius.borderSm,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6.5),
            child: Row(
              children: [
                Icon(icon, size: 17, color: iconCol),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: CustomerText.fontFamily,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ),
                if (badgeText != null && badgeText!.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: CustomerRadius.borderPill,
                    ),
                    child: Text(
                      badgeText!,
                      style: const TextStyle(
                        fontFamily: CustomerText.fontFamily,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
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

class _CustomerUpdateCheckDialog extends ConsumerStatefulWidget {
  const _CustomerUpdateCheckDialog();

  @override
  ConsumerState<_CustomerUpdateCheckDialog> createState() =>
      _CustomerUpdateCheckDialogState();
}

class _CustomerUpdateCheckDialogState
    extends ConsumerState<_CustomerUpdateCheckDialog> {
  static const _updater = AppUpdateService();

  bool _checking = true;
  String _currentVersion = '1.0.0';
  AppUpdateConfig? _config;
  String? _readyApkPath;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final current = await _updater.getCurrentVersion();
      final cfg = await ref.read(authRepositoryProvider).getAppUpdateConfig();
      String? readyPath;
      if (cfg.isNewerThan(current)) {
        readyPath = await _updater.getReadyApkPath(cfg);
      }
      if (!mounted) return;
      setState(() {
        _currentVersion = current;
        _config = cfg;
        _readyApkPath = readyPath;
        _checking = false;
      });

      // إذا توفر تحديث ولم يكن مكتملاً بعد ولا قيد التحميل، نبدأ التحميل في الخلفية تلقائياً
      if (cfg.isNewerThan(current) &&
          readyPath == null &&
          !AppUpdateService.downloadState.value.isDownloading) {
        _startDownload();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = describeError(e);
        _checking = false;
      });
    }
  }

  Future<void> _startDownload() async {
    final cfg = _config;
    if (cfg == null) return;
    final path = await _updater.downloadUpdateIfAvailable(cfg);
    if (!mounted) return;
    if (path != null) {
      setState(() => _readyApkPath = path);
    }
  }

  Future<void> _installReady(String path) async {
    final ok = await _updater.installApk(path);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _readyApkPath = null;
        _error = 'ملف التحديث غير صالح أو تعذر فتح المثبت، يرجى إعادة التحميل.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasNew = _config?.isNewerThan(_currentVersion) ?? false;

    return ValueListenableBuilder<AppUpdateDownloadState>(
      valueListenable: AppUpdateService.downloadState,
      builder: (context, dlState, _) {
        final targetVer = _config?.version.trim() ?? '';
        final isDownloadingThis = dlState.isDownloading &&
            (dlState.targetVersion == null ||
                dlState.targetVersion == targetVer);
        final readyPath = _readyApkPath ??
            (dlState.targetVersion == targetVer ? dlState.downloadedPath : null);
        final dlError = !isDownloadingThis &&
                dlState.targetVersion == targetVer
            ? dlState.error
            : null;

        return AlertDialog(
          title: const Row(
            children: [
              Icon(
                Icons.system_update_rounded,
                color: CustomerColors.brandOrange,
              ),
              SizedBox(width: 8),
              Expanded(child: Text('تحديثات التطبيق')),
            ],
          ),
          content: _checking
              ? const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      color: CustomerColors.brandOrange,
                    ),
                    SizedBox(height: 12),
                    Text('جاري البحث عن تحديثات...'),
                  ],
                )
              : _error != null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 40,
                      color: CustomerColors.dangerColor(context),
                    ),
                    const SizedBox(height: 10),
                    Text(_error!, textAlign: TextAlign.center),
                  ],
                )
              : !hasNew
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 44,
                      color: CustomerColors.successColor(context),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'أنت تستخدم أحدث إصدار ($_currentVersion)',
                      textAlign: TextAlign.center,
                      style: CustomerText.body(context).copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'لا توجد تحديثات جديدة حالياً.',
                      textAlign: TextAlign.center,
                      style: CustomerText.caption(context),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'يتوفر إصدار جديد: ${_config!.version}',
                      style: CustomerText.body(context).copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'الإصدار الحالي: $_currentVersion',
                      style: CustomerText.caption(context),
                    ),
                    if (_config!.notes.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        _config!.notes.trim(),
                        style: CustomerText.body(context),
                      ),
                    ],
                    if (isDownloadingThis) ...[
                      const SizedBox(height: 14),
                      LinearProgressIndicator(
                        value: dlState.progress,
                        color: CustomerColors.brandOrange,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        dlState.progress == null
                            ? 'جاري تحميل التحديث في الخلفية...'
                            : 'جاري التحميل: ${(dlState.progress! * 100).round()}%',
                        style: CustomerText.caption(context),
                      ),
                    ] else if (readyPath != null) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: CustomerColors.successColor(context),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'تم تحميل التحديث بالكامل وجاهز للتثبيت.',
                              style: CustomerText.caption(context).copyWith(
                                color: CustomerColors.successColor(context),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ] else if (dlError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        dlError,
                        style: CustomerText.caption(context).copyWith(
                          color: CustomerColors.dangerColor(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(isDownloadingThis ? 'إغلاق (يكمل بالخلفية)' : 'إغلاق'),
            ),
            if (!_checking && _error != null)
              FilledButton(
                onPressed: _check,
                child: const Text('إعادة المحاولة'),
              ),
            if (!_checking && hasNew && !isDownloadingThis && readyPath != null)
              FilledButton.icon(
                onPressed: () => _installReady(readyPath),
                icon: const Icon(Icons.install_mobile_rounded, size: 18),
                label: const Text('تثبيت التحديث الآن'),
              )
            else if (!_checking && hasNew && !isDownloadingThis)
              FilledButton.icon(
                onPressed: _startDownload,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(
                  dlError != null ? 'إعادة تحميل التحديث' : 'تحميل التحديث',
                ),
              ),
          ],
        );
      },
    );
  }
}

/// شاشة حظر إلزامية عندما يكون إصدار التطبيق أقل من الإصدار الأدنى المسموح.
class _ForceUpdateBlockedView extends StatefulWidget {
  const _ForceUpdateBlockedView({
    required this.config,
    required this.currentVersion,
  });

  final AppUpdateConfig config;
  final String currentVersion;

  @override
  State<_ForceUpdateBlockedView> createState() =>
      _ForceUpdateBlockedViewState();
}

class _ForceUpdateBlockedViewState extends State<_ForceUpdateBlockedView> {
  bool _downloading = false;
  double? _progress;
  String? _downloadedPath;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.config.downloadUrl.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _downloadAndInstall();
      });
    }
  }

  Future<void> _downloadAndInstall() async {
    if (_downloading) return;
    final service = AppUpdateService();

    // إذا تم تحميل الملف مسبقاً، نفتح المثبت مباشرة دون إعادة التحميل
    if (_downloadedPath != null) {
      setState(() => _error = null);
      final installed = await service.installApk(_downloadedPath!);
      if (mounted && !installed) {
        setState(() {
          _error =
              'تعذر فتح مثبت التطبيق. يرجى السماح بتثبيت التطبيقات ثم المحاولة مجدداً.';
        });
      }
      return;
    }

    setState(() {
      _downloading = true;
      _progress = null;
      _error = null;
    });
    try {
      final path = await service.downloadUpdateIfAvailable(
        widget.config,
        force: true,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (path == null) {
        if (mounted) {
          setState(() {
            _downloading = false;
            _error = widget.config.downloadUrl.trim().isEmpty
                ? 'رابط التحديث غير متوفر حالياً. تواصل مع الإدارة.'
                : 'تعذر تحميل التحديث تلقائياً. يمكنك إعادة المحاولة أو التحميل عبر المتصفح.';
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _downloading = false;
          _downloadedPath = path;
        });
      }
      final installed = await service.installApk(path);
      if (mounted && !installed) {
        setState(() {
          _error =
              'تم تحميل التحديث. اضغط على «تثبيت التحديث الآن» للمتابعة.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _error = 'حدث خطأ أثناء تحميل التحديث. حاول مجدداً أو حمّل عبر المتصفح.';
        });
      }
    }
  }

  Future<void> _openInBrowser() async {
    final rawUrl = widget.config.downloadUrl.trim();
    if (rawUrl.isEmpty) return;
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final targetVersion = widget.config.version.trim().isNotEmpty
        ? widget.config.version.trim()
        : widget.config.minVersion.trim();
    final hasDownloadUrl = widget.config.downloadUrl.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.ofBg(context),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.ofSurface(context),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.system_update_rounded,
                        size: 46,
                        color: AppColors.warning,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'يلزم تحديث التطبيق',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'تم إيقاف الإصدار القديم (${widget.currentVersion}). '
                      'يرجى التحديث إلى الإصدار ${targetVersion.isEmpty ? 'الأحدث' : targetVersion} '
                      '(الحد الأدنى المسموح: ${widget.config.minVersion.trim()}) للمتابعة.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.5,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                    if (widget.config.notes.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.ofBg(context),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          widget.config.notes.trim(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.ofTextSecondary(context),
                          ),
                        ),
                      ),
                    ],
                    if (_downloading) ...[
                      const SizedBox(height: 18),
                      LinearProgressIndicator(
                        value: _progress,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _progress == null
                            ? 'جاري تحميل التحديث...'
                            : 'جاري التحميل: ${(_progress! * 100).round()}%',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.ofTextSecondary(context),
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: (_downloading || !hasDownloadUrl)
                            ? null
                            : _downloadAndInstall,
                        icon: _downloading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                _downloadedPath != null
                                    ? Icons.install_mobile_rounded
                                    : Icons.download_rounded,
                              ),
                        label: Text(
                          _downloading
                              ? 'جاري تحميل التحديث...'
                              : !hasDownloadUrl
                                  ? 'رابط التحديث غير متوفر حالياً'
                                  : _downloadedPath != null
                                      ? 'تثبيت التحديث الآن'
                                      : 'تحميل وتثبيت التحديث',
                        ),
                      ),
                    ),
                    if (hasDownloadUrl) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _openInBrowser,
                          icon: const Icon(Icons.open_in_browser_rounded),
                          label: const Text('تحميل التحديث عبر المتصفح'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
