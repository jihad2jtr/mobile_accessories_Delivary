import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../state/tracking_controller.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

class DistributorHomePage extends ConsumerWidget {
  const DistributorHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final ctxAsync = ref.watch(myContextProvider);
    final tracking = ref.watch(trackingControllerProvider);

    // تفعيل التتبع تلقائياً في الخلفية فور توفر رحلة مفتوحة دون الحاجة لأي زر يدوي
    ref.listen(myContextProvider, (prev, next) {
      final currentCtx = next.valueOrNull;
      if (currentCtx != null && currentCtx.hasOpenRoute && !tracking.active) {
        ref
            .read(trackingControllerProvider.notifier)
            .start(currentCtx.route!.id);
      } else if (currentCtx != null &&
          !currentCtx.hasOpenRoute &&
          tracking.active) {
        ref.read(trackingControllerProvider.notifier).stop();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final currentCtx = ref.read(myContextProvider).valueOrNull;
      if (currentCtx != null && currentCtx.hasOpenRoute && !tracking.active) {
        ref
            .read(trackingControllerProvider.notifier)
            .start(currentCtx.route!.id);
      }
    });

    return AppShell(
      titleWidget: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'assets/images/logo.png',
              width: 32,
              height: 32,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                profile?.displayName ?? 'الجملاني للأكسسوارات',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ofTextPrimary(context),
                ),
              ),
              ctxAsync.maybeWhen(
                data: (ctx) => ctx.hasVehicle
                    ? Text(
                        '${ctx.vehicle!.name} · ${ctx.vehicle!.plateNumber}',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.ofTextSecondary(context),
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : Text(
                        'الجملاني للأكسسوارات',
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
        ],
      ),
      actions: [
        ctxAsync.maybeWhen(
          data: (ctx) {
            if (!ctx.hasVehicle) return const SizedBox.shrink();
            return _CompactRouteSlideAction(
              isEnding: ctx.hasOpenRoute,
              onAction: () {
                if (ctx.hasOpenRoute) {
                  _endRoute(context, ref, ctx.route!);
                } else {
                  _startRoute(context, ref);
                }
              },
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () async {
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
          data: (ctx) => ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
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
                if (ctx.hasOpenRoute) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.ofSuccess(
                        context,
                      ).withValues(alpha: 0.12),
                      borderRadius: AppRadius.borderSm,
                      border: Border.all(
                        color: AppColors.ofSuccess(
                          context,
                        ).withValues(alpha: 0.30),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: AppColors.ofSuccess(context),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'رحلة مفتوحة: ${ctx.route!.displayName}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ofTextPrimary(context),
                              fontSize: 13,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.ofSurfaceSubtle(context),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppColors.ofSuccess(
                                context,
                              ).withValues(alpha: 0.30),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            'التتبع نشط',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ofSuccess(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
              const SectionTitle('إجراءات سريعة', icon: Icons.bolt_outlined),
              _QuickActions(ctx: ctx),
              const SizedBox(height: 18),
              _TodaySummary(profile: profile),
            ],
          ),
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
        'تم بدء الرحلة بنجاح! يمكنك الآن إصدار الفواتير.',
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
      AppFeedback.success(context, 'تم إنهاء الرحلة بنجاح.');
    }
  } catch (e) {
    if (context.mounted) AppFeedback.fromError(context, e);
  }
}

/// زر سحب مدمج وصغير للشريط العلوي (سحب يمين تفعيل / سحب يسار إيقاف)
class _CompactRouteSlideAction extends StatefulWidget {
  const _CompactRouteSlideAction({
    required this.isEnding,
    required this.onAction,
  });

  final bool isEnding;
  final VoidCallback onAction;

  @override
  State<_CompactRouteSlideAction> createState() =>
      _CompactRouteSlideActionState();
}

class _CompactRouteSlideActionState extends State<_CompactRouteSlideAction>
    with SingleTickerProviderStateMixin {
  double _dragOffset = 0.0;
  late AnimationController _animController;
  late Animation<double> _animation;

  static const double _width = 134.0;
  static const double _height = 32.0;
  static const double _thumbSize = 26.0;
  static const double _padding = 3.0;

  double get _maxDrag => _width - _thumbSize - (_padding * 2);

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  void didUpdateWidget(covariant _CompactRouteSlideAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isEnding != widget.isEnding) {
      _dragOffset = 0.0;
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _reset() {
    _animation =
        Tween<double>(begin: _dragOffset, end: 0.0).animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOut),
        )..addListener(() {
          setState(() => _dragOffset = _animation.value);
        });
    _animController.forward(from: 0.0);
  }

  void _trigger() {
    HapticFeedback.heavyImpact();
    setState(() => _dragOffset = 0.0);
    widget.onAction();
  }

  @override
  Widget build(BuildContext context) {
    final isEnding = widget.isEnding;
    final baseColor = isEnding
        ? AppColors.ofDanger(context)
        : AppColors.ofSuccess(context);
    final maxDrag = _maxDrag;

    final thumbLeft = isEnding
        ? _padding + (maxDrag - _dragOffset)
        : _padding + _dragOffset;

    final progress = maxDrag > 0
        ? (_dragOffset / maxDrag).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 10),
      child: Tooltip(
        message: isEnding
            ? 'اسحب لليسار لإنهاء الرحلة'
            : 'اسحب لليمين لبدء الرحلة',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (details) {
            if (_animController.isAnimating) _animController.stop();
            setState(() {
              final delta = isEnding ? -details.delta.dx : details.delta.dx;
              _dragOffset = (_dragOffset + delta).clamp(0.0, maxDrag);
            });
          },
          onHorizontalDragEnd: (details) {
            if (_dragOffset >= maxDrag * 0.65) {
              _trigger();
            } else {
              _reset();
            }
          },
          child: Container(
            width: _width,
            height: _height,
            decoration: BoxDecoration(
              color: baseColor.withValues(alpha: 0.1 + (progress * 0.1)),
              borderRadius: BorderRadius.circular(_height / 2),
              border: Border.all(
                color: baseColor.withValues(alpha: 0.35 + (progress * 0.25)),
                width: 1.2,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // تظليل التعبئة النشط أثناء السحب
                if (isEnding)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: _thumbSize + (_padding * 2) + _dragOffset,
                    child: Container(
                      decoration: BoxDecoration(
                        color: baseColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(_height / 2),
                      ),
                    ),
                  )
                else
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: _thumbSize + (_padding * 2) + _dragOffset,
                    child: Container(
                      decoration: BoxDecoration(
                        color: baseColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(_height / 2),
                      ),
                    ),
                  ),

                // النص التوجيهي في الوسط
                Center(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 100),
                    opacity: (1.0 - (progress * 1.6)).clamp(0.0, 1.0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isEnding) ...[
                          Icon(
                            Icons.keyboard_double_arrow_left,
                            size: 14,
                            color: baseColor,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            'إنهاء الرحلة',
                            style: TextStyle(
                              color: baseColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ] else ...[
                          Text(
                            'بدء الرحلة',
                            style: TextStyle(
                              color: baseColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.keyboard_double_arrow_right,
                            size: 14,
                            color: baseColor,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // مقبض السحب (Thumb)
                Positioned(
                  left: thumbLeft,
                  top: _padding,
                  child: Container(
                    width: _thumbSize,
                    height: _thumbSize,
                    decoration: BoxDecoration(
                      color: baseColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: baseColor.withValues(alpha: 0.35),
                          blurRadius: 4,
                          offset: const Offset(0, 1.5),
                        ),
                      ],
                    ),
                    child: Icon(
                      isEnding ? Icons.stop_rounded : Icons.play_arrow_rounded,
                      color: AppColors.white,
                      size: 17,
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

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.ctx});

  final MyContext ctx;

  @override
  Widget build(BuildContext context) {
    final canInvoice = ctx.hasOpenRoute;
    final actions = [
      _Action(
        Icons.receipt_long_outlined,
        'فاتورة جديدة',
        AppColors.primary,
        canInvoice ? () => context.push('/invoice/new') : null,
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
        Icons.notifications_outlined,
        'الإشعارات',
        AppColors.coral,
        () => context.go('/notifications'),
      ),
      _Action(
        Icons.print_outlined,
        'الطابعة',
        AppColors.teal,
        () => context.push('/printer'),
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
            enabled: a.onTap != null,
            onTap: a.onTap,
          ),
      ],
    );
  }
}

class _Action {
  const _Action(this.icon, this.label, this.color, this.onTap);
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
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
