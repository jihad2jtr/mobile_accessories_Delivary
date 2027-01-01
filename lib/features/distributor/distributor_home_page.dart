import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/fleet_models.dart';
import '../../data/models/sales_models.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/offline_invoice_provider.dart';
import '../../state/tracking_controller.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

class DistributorHomePage extends ConsumerStatefulWidget {
  const DistributorHomePage({super.key});

  @override
  ConsumerState<DistributorHomePage> createState() =>
      _DistributorHomePageState();
}

class _DistributorHomePageState extends ConsumerState<DistributorHomePage> {
  String? _autoStartAttemptedRouteId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncAutoTracking(ref.read(myContextProvider).valueOrNull);
    });
  }

  void _syncAutoTracking(MyContext? currentCtx) {
    if (currentCtx == null) return;
    final tracking = ref.read(trackingControllerProvider);
    if (currentCtx.hasOpenRoute) {
      final routeId = currentCtx.route!.id;
      if (!tracking.active && _autoStartAttemptedRouteId != routeId) {
        _autoStartAttemptedRouteId = routeId;
        ref.read(trackingControllerProvider.notifier).start(routeId);
      }
    } else {
      _autoStartAttemptedRouteId = null;
      if (tracking.active) {
        ref.read(trackingControllerProvider.notifier).stop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final ctxAsync = ref.watch(myContextProvider);
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final offlineDrafts = ref.watch(offlineDraftsProvider);

    // تفعيل التتبع تلقائياً في الخلفية مرة واحدة عند فتح الرحلة دون تكرار عند رفض GPS
    ref.listen(myContextProvider, (prev, next) {
      _syncAutoTracking(next.valueOrNull);
    });

    final currentVehicleId = ctxAsync.valueOrNull?.vehicle?.id;
    if (currentVehicleId != null) {
      ref.listen(vehicleStockProvider(currentVehicleId), (_, _) {});
    }
    ref.listen(shopsProvider, (_, _) {});

    return AppShell(
      titleWidget: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  profile?.displayName ?? 'الجملاني للأكسسوارات',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                ctxAsync.maybeWhen(
                  data: (ctx) => ctx.hasVehicle
                      ? Text(
                          '${ctx.vehicle!.name} · ${ctx.vehicle!.plateNumber}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.ofTextSecondary(context),
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : Text(
                          'الجملاني للأكسسوارات',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.ofTextSecondary(context),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        ExecutiveNotificationButton(
          unread: unread,
          onTap: () => context.push('/notifications'),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(offlineDraftsProvider.notifier).syncAll();
          ref.invalidate(myContextProvider);
          final id = ref.read(currentProfileProvider)?.id;
          if (id != null) ref.invalidate(myInvoicesProvider(id));
          await ref.read(myContextProvider.future);
        },
        child: ctxAsync.when(
          loading: () => const LoadingView(message: 'جاري تحميل بياناتك'),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(myContextProvider),
          ),
          data: (ctx) {
            return ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              if (offlineDrafts.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.isDark(context)
                        ? AppColors.primarySoftDark
                        : AppColors.primarySoft,
                    borderRadius: AppRadius.borderMd,
                    border: Border.all(
                      color: AppColors.isDark(context)
                          ? AppColors.primaryBorderDark
                          : AppColors.primaryBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            color: AppColors.primaryDark,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'لديك ${offlineDrafts.length} فاتورة معلقة بانتظار الرفع',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () async {
                                final res = await ref
                                    .read(offlineDraftsProvider.notifier)
                                    .syncAll();
                                if (!context.mounted) return;
                                if (res.synced > 0 && res.failed == 0) {
                                  AppFeedback.success(
                                    context,
                                    'تم رفع ${res.synced} فاتورة بنجاح',
                                  );
                                } else if (res.failed > 0) {
                                  AppFeedback.error(
                                    context,
                                    'تعذّر رفع ${res.failed} فاتورة — تحقق من الإنترنت',
                                  );
                                }
                              },
                              icon: const Icon(
                                Icons.cloud_upload_outlined,
                                size: 17,
                              ),
                              label: const Text('رفع الآن'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => context.go('/invoices'),
                            child: const Text('عرض في فواتيري'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (!ctx.hasVehicle) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.ofWarning(context).withValues(alpha: 0.15),
                    borderRadius: AppRadius.borderSm,
                    border: Border.all(
                      color: AppColors.ofWarning(
                        context,
                      ).withValues(alpha: 0.35),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.ofWarning(context),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'لم تُسند إليك سيارة بعد — تواصل مع الإدارة',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.ofTextPrimary(context),
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ] else ...[
                _RouteControlCard(
                  ctx: ctx,
                  onStart: () => _startRoute(context, ref),
                  onEnd: () => _endRoute(context, ref, ctx.route!),
                ),
              ],
              const SectionTitle('إجراءات سريعة', icon: Icons.bolt_outlined),
              _QuickActions(ctx: ctx),
              const SizedBox(height: 18),
              _TodaySummary(profile: profile),
            ],
          );
          },
        ),
      ),
    );
  }
}

Future<void> _startRoute(BuildContext context, WidgetRef ref) async {
  final odometerStr = await promptText(
    context,
    title: 'بدء رحلة التوزيع',
    hint: 'عدّاد البداية بالـ كم (اختياري)',
    confirmLabel: 'بدء الرحلة الآن',
    keyboardType: TextInputType.number,
  );
  if (odometerStr == null) return;

  final startOdometer = int.tryParse(odometerStr.trim());
  try {
    final routeId = await ref
        .read(fleetRepositoryProvider)
        .startMyRoute(startOdometer: startOdometer);
    ref.invalidate(myContextProvider);
    ref.read(trackingControllerProvider.notifier).start(routeId);
    if (context.mounted) {
      AppFeedback.success(
        context,
        'تم بدء الرحلة. يمكنك إصدار الفواتير الآن',
      );
    }
  } catch (e) {
    if (context.mounted) AppFeedback.fromError(context, e);
  }
}

Future<void> _endRoute(
  BuildContext context,
  WidgetRef ref,
  DistributionRoute route,
) async {
  final confirm = await AppFeedback.confirm(
    context,
    title: 'إنهاء الرحلة',
    message:
        'هل أنت متأكد من إنهاء رحلة التوزيع الحالية؟ تأكد من اعتماد أو إلغاء كل الفواتير المسودة أولاً.',
    confirmLabel: 'إنهاء الرحلة',
    destructive: true,
  );
  if (!confirm || !context.mounted) return;

  final odometerStr = await promptText(
    context,
    title: 'عدّاد النهاية',
    hint: 'عدّاد نهاية الرحلة بالـ كم (اختياري)',
    confirmLabel: 'تأكيد الإنهاء',
    keyboardType: TextInputType.number,
  );
  if (odometerStr == null) return;

  final endOdometer = int.tryParse(odometerStr.trim());
  try {
    await ref
        .read(fleetRepositoryProvider)
        .endMyRoute(endOdometer: endOdometer);
    ref.read(trackingControllerProvider.notifier).stop();
    ref.invalidate(myContextProvider);
    if (context.mounted) {
      AppFeedback.success(context, 'تم إنهاء الرحلة');
    }
  } catch (e) {
    if (context.mounted) AppFeedback.fromError(context, e);
  }
}

/// بطاقة الرحلة في الصفحة مع زر كبير لبدء الرحلة أو إنهائها.
class _RouteControlCard extends StatelessWidget {
  const _RouteControlCard({
    required this.ctx,
    required this.onStart,
    required this.onEnd,
  });

  final MyContext ctx;
  final VoidCallback onStart;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final isOpen = ctx.hasOpenRoute;
    final accent = isOpen
        ? AppColors.ofSuccess(context)
        : AppColors.ofInfo(context);
    final radius = BorderRadius.circular(AppRadius.lg);

    return Container(
      key: const Key('distributor-route-control-card'),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: radius,
        border: Border.all(
          color: accent.withValues(alpha: 0.35),
          width: 1.0,
        ),
        boxShadow: AppColors.isDark(context) ? null : AppShadows.subtle,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final buttonWidth = constraints.maxWidth < 290 ? 124.0 : 136.0;

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                isOpen ? 'رحلة مفتوحة' : 'رحلة التوزيع',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                isOpen
                                    ? ctx.route!.displayName
                                    : 'جاهز للانطلاق',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ofTextPrimary(context),
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    isOpen
                                        ? Icons.gps_fixed_rounded
                                        : Icons.info_outline_rounded,
                                    size: 13,
                                    color: accent,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      isOpen
                                          ? 'التتبع نشط ويمكنك إصدار الفواتير'
                                          : 'ابدأ الرحلة لتفعيل التتبع وإصدار الفواتير',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        height: 1.35,
                                        color: AppColors.ofTextSecondary(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _RouteActionButton(
                          isEnding: isOpen,
                          onAction: isOpen ? onEnd : onStart,
                          width: buttonWidth,
                        ),
                      ],
                    );
                  },
                ),
              ),
        ),
    );
  }
}

/// زر إجراء الرحلة الكبير والمستدير.
class _RouteActionButton extends StatelessWidget {
  const _RouteActionButton({
    required this.isEnding,
    required this.onAction,
    required this.width,
  });

  final bool isEnding;
  final VoidCallback onAction;
  final double width;

  @override
  Widget build(BuildContext context) {
    final color = isEnding
        ? AppColors.ofDanger(context)
        : AppColors.ofSuccess(context);
    final label = isEnding ? 'إنهاء الرحلة' : 'بدء الرحلة';
    final radius = BorderRadius.circular(18);

    return Semantics(
      button: true,
      label: label,
      child: Container(
        key: const Key('distributor-route-action-button'),
        width: width,
        height: 56,
        decoration: BoxDecoration(
          color: color,
          borderRadius: radius,
          boxShadow: AppColors.isDark(context) ? null : AppShadows.subtle,
        ),
        child: Material(
          color: AppColors.transparent,
          borderRadius: radius,
          child: InkWell(
            onTap: () {
              HapticFeedback.mediumImpact();
              onAction();
            },
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isEnding ? Icons.stop_rounded : Icons.play_arrow_rounded,
                      color: AppColors.white,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickActions extends ConsumerWidget {
  const _QuickActions({required this.ctx});

  final MyContext ctx;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final canInvoice = ctx.hasOpenRoute;
    final pendingRequests = ref
            .watch(invoiceRequestsProvider)
            .valueOrNull
            ?.where((r) => r.status == InvoiceRequestStatus.pending)
            .length ??
        0;
    final unreadChats =
        ref.watch(unreadChatCountProvider(false)).valueOrNull ?? 0;

    final actions = <_Action>[
      _Action(
        Icons.receipt_long_outlined,
        'فاتورة جديدة',
        AppColors.primary,
        canInvoice ? () => context.push('/invoice/new') : null,
      ),
      _Action(
        Icons.inbox_outlined,
        'طلبات العملاء',
        AppColors.accent,
        () => context.push('/invoice-requests'),
        badge: pendingRequests > 0 ? pendingRequests : null,
      ),
      _Action(
        Icons.list_alt_outlined,
        'فواتيري',
        AppColors.sky,
        () => context.go('/invoices'),
      ),
      _Action(
        Icons.inventory_2_outlined,
        'مخزوني',
        AppColors.teal,
        () => context.go('/stock'),
      ),
      _Action(
        Icons.account_balance_wallet_outlined,
        'المصروفات',
        AppColors.coral,
        () => context.push('/expenses'),
      ),
      _Action(
        Icons.storefront_outlined,
        'المحلات',
        AppColors.primary,
        () => context.push('/shops'),
      ),
      _Action(
        Icons.map_outlined,
        'الخريطة',
        AppColors.sky,
        () => context.push('/live-map'),
      ),
      _Action(
        Icons.forum_outlined,
        'المحادثات',
        AppColors.info,
        () => context.push('/chats'),
        badge: unreadChats > 0 ? unreadChats : null,
      ),
      if (profile?.hasPermission(DistributorPermission.canViewProducts) == true)
        _Action(
          Icons.category_outlined,
          'المنتجات',
          AppColors.primaryDark,
          () => context.push('/products'),
        ),
      if (profile?.hasPermission(DistributorPermission.canViewPhones) == true)
        _Action(
          Icons.smartphone_rounded,
          'الجوالات',
          AppColors.sky,
          () => context.push('/phones'),
        ),
      if (profile?.hasPermission(DistributorPermission.canViewCentralStock) ==
          true)
        _Action(
          Icons.warehouse_outlined,
          'المخزن العام',
          AppColors.teal,
          () => context.push('/central-stock'),
        ),
      if (profile?.hasPermission(DistributorPermission.canViewStockMovements) ==
          true)
        _Action(
          Icons.swap_vert_rounded,
          'حركات المخزون',
          AppColors.warning,
          () => context.push('/stock-movements'),
        ),
      if (profile?.hasPermission(DistributorPermission.canViewOffers) == true)
        _Action(
          Icons.local_offer_outlined,
          'العروض',
          AppColors.coral,
          () => context.push('/offers'),
        ),
    ];

    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 0.92,
      children: [
        for (final a in actions)
          SectionGridCard(
            icon: a.icon,
            label: a.label,
            color: a.color,
            badge: a.badge,
            enabled: a.onTap != null,
            onTap: a.onTap,
          ),
      ],
    );
  }
}

class _Action {
  const _Action(this.icon, this.label, this.color, this.onTap, {this.badge});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final int? badge;
}

class _TodaySummary extends ConsumerWidget {
  const _TodaySummary({required this.profile});

  final Profile? profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = profile?.id;
    if (id == null) return const SizedBox.shrink();
    final invoicesAsync = ref.watch(myInvoicesProvider(id));

    return invoicesAsync.when(
      loading: () => const SizedBox(height: 90, child: LoadingView()),
      error: (e, _) => const SizedBox.shrink(),
      data: (invoices) {
        final today = DateTime.now();
        final todayInvoices = invoices.where((Invoice inv) {
          final d = inv.createdAt;
          return d != null &&
              d.year == today.year &&
              d.month == today.month &&
              d.day == today.day;
        }).toList();

        final approvedTotal = todayInvoices
            .where((i) => i.status.isApprovedLike)
            .fold<double>(0, (s, i) => s + i.total);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle('ملخّص اليوم', icon: Icons.today_outlined),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'فواتير اليوم',
                    value: '${todayInvoices.length}',
                    icon: Icons.receipt_long_outlined,
                    color: AppColors.ofInfo(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    label: 'مبيعات اليوم',
                    value: Fmt.money(approvedTotal),
                    icon: Icons.payments_outlined,
                    color: AppColors.ofSuccess(context),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
