import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import 'order_tracking_widgets.dart';

/// صفحة تتبع الفاتورة والطلب الاحترافية (مع تحديث لحظي عبر Supabase Realtime).
class OrderTrackingPage extends ConsumerStatefulWidget {
  const OrderTrackingPage({
    super.key,
    this.requestId,
    this.invoiceId,
    this.initialStage,
    this.referenceLabel,
  });

  final String? requestId;
  final String? invoiceId;
  final OrderTrackingStage? initialStage;
  final String? referenceLabel;

  @override
  ConsumerState<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends ConsumerState<OrderTrackingPage> {
  RealtimeChannel? _channel;
  OrderTrackingStage? _liveStage;

  TrackingQuery get _query => TrackingQuery(
        requestId: widget.requestId,
        invoiceId: widget.invoiceId,
      );

  @override
  void initState() {
    super.initState();
    _liveStage = widget.initialStage;
    _subscribeRealtime();
  }

  void _subscribeRealtime() {
    try {
      final client = ref.read(supabaseClientProvider);
      _channel = client
          .channel(
            'tracking_${widget.requestId ?? widget.invoiceId ?? DateTime.now().millisecondsSinceEpoch}',
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'invoice_tracking_events',
            callback: (payload) {
              if (!mounted) return;
              final rec = payload.newRecord;
              final matchesReq = widget.requestId != null &&
                  rec['request_id'] == widget.requestId;
              final matchesInv = widget.invoiceId != null &&
                  rec['invoice_id'] == widget.invoiceId;
              if (matchesReq || matchesInv) {
                ref.invalidate(trackingEventsProvider(_query));
                ref.invalidate(invoiceRequestsProvider);
                if (widget.invoiceId != null) {
                  ref.invalidate(invoiceDetailProvider(widget.invoiceId!));
                }
                if (rec['stage'] != null) {
                  setState(() {
                    _liveStage = OrderTrackingStage.fromDb(
                      rec['stage'] as String?,
                    );
                  });
                }
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_channel != null) {
      ref.read(supabaseClientProvider).removeChannel(_channel!);
    }
    super.dispose();
  }

  Future<void> _openChatWithOrder() async {
    try {
      final conv =
          await ref.read(chatRepositoryProvider).getOrCreateConversation();
      if (!mounted) return;
      final uri = Uri(
        path: '/chat/${conv.id}',
        queryParameters: {
          if (widget.invoiceId != null && widget.invoiceId!.isNotEmpty)
            'attachInvoiceId': widget.invoiceId!,
          if (widget.requestId != null && widget.requestId!.isNotEmpty)
            'attachRequestId': widget.requestId!,
        },
      ).toString();
      context.push(uri);
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final isCustomer = profile?.isCustomer ?? false;
    final canUpdate =
        (profile?.isAdmin ?? false) || (profile?.isDistributor ?? false);

    final eventsAsync = ref.watch(trackingEventsProvider(_query));
    final invoiceAsync = widget.invoiceId != null
        ? ref.watch(invoiceDetailProvider(widget.invoiceId!))
        : const AsyncValue<Invoice?>.data(null);
    final inv = invoiceAsync.valueOrNull;

    final events = eventsAsync.valueOrNull ?? const <InvoiceTrackingEvent>[];
    final effectiveStage = _liveStage ??
        (events.isNotEmpty
            ? events.last.stage
            : (inv?.trackingStage ??
                widget.initialStage ??
                OrderTrackingStage.received));

    final (stageColor, stageIcon) = trackingStageStyle(effectiveStage);
    final titleRef = widget.referenceLabel ??
        (inv != null
            ? 'فاتورة ${inv.numberLabel}'
            : (widget.requestId != null
                ? 'طلب #${widget.requestId!.replaceAll('-', '').substring(0, 6).toUpperCase()}'
                : 'تتبع الفاتورة'));

    // أحدث حدث لكل مرحلة لعرض وقتها وملاحظتها في التايملاين
    final latestByStage = <OrderTrackingStage, InvoiceTrackingEvent>{};
    for (final e in events) {
      latestByStage[e.stage] = e;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('تتبع $titleRef'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () {
              ref.invalidate(trackingEventsProvider(_query));
              if (widget.invoiceId != null) {
                ref.invalidate(invoiceDetailProvider(widget.invoiceId!));
              }
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        children: [
          if (isCustomer)
            AppButton(
              label: 'تواصل في الشات حول هذه الفاتورة',
              icon: Icons.chat_bubble_outline_rounded,
              onPressed: _openChatWithOrder,
            ),
          if (canUpdate)
            AppButton(
              label: 'تحديث حالة التتبع',
              icon: Icons.edit_location_alt_outlined,
              onPressed: () async {
                final updated = await showUpdateTrackingStageSheet(
                  context,
                  ref,
                  currentStage: effectiveStage,
                  requestId: widget.requestId,
                  invoiceId: widget.invoiceId,
                  titleLabel: titleRef,
                );
                if (updated != null && mounted) {
                  setState(() => _liveStage = updated);
                }
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(trackingEventsProvider(_query));
          await ref.read(trackingEventsProvider(_query).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
          children: [
            // بطاقة الحالة الحالية البارزة
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: [
                    stageColor.withValues(alpha: 0.14),
                    AppColors.ofSurface(context),
                  ],
                ),
                borderRadius: AppRadius.borderLg,
                border: Border.all(
                  color: stageColor.withValues(alpha: 0.35),
                  width: 1.2,
                ),
                boxShadow: AppShadows.subtle,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: stageColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: stageColor.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(stageIcon, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titleRef,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ofTextSecondary(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              effectiveStage.label,
                              style: TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                                color: stageColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              effectiveStage.description,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.ofTextSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  OrderTrackingMiniBar(
                    stage: effectiveStage,
                    showLabels: false,
                  ),
                  if (inv != null) ...[
                    const Divider(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'إجمالي الفاتورة (${inv.items.length} أصناف)',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.ofTextSecondary(context),
                          ),
                        ),
                        Text(
                          Fmt.moneyWithCurrency(inv.total),
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ofTextPrimary(context),
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 20),
            const SectionTitle(
              'مراحل تتبع الفاتورة',
              icon: Icons.timeline_rounded,
            ),

            // الخط الزمني الاحترافي للمراحل الخمس
            AppCard(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
              child: Column(
                children: [
                  for (var i = 0;
                      i < OrderTrackingStage.activeSteps.length;
                      i++)
                    _TimelineStepTile(
                      stage: OrderTrackingStage.activeSteps[i],
                      isFirst: i == 0,
                      isLast: i == OrderTrackingStage.activeSteps.length - 1,
                      isCompleted: !effectiveStage.isCancelled &&
                          effectiveStage.stepIndex > i,
                      isCurrent: !effectiveStage.isCancelled &&
                          effectiveStage.stepIndex == i,
                      event: latestByStage[OrderTrackingStage.activeSteps[i]],
                    ),
                  if (effectiveStage.isCancelled)
                    _TimelineStepTile(
                      stage: OrderTrackingStage.cancelled,
                      isFirst: false,
                      isLast: true,
                      isCompleted: false,
                      isCurrent: true,
                      event: latestByStage[OrderTrackingStage.cancelled],
                    ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const SectionTitle(
              'سجل التحديثات الكامل',
              icon: Icons.history_rounded,
            ),
            eventsAsync.when(
              loading: () => const SizedBox(
                height: 90,
                child: LoadingView(message: 'جاري تحميل سجل التحديثات...'),
              ),
              error: (e, _) => ErrorView(
                message: describeError(e),
                onRetry: () => ref.invalidate(trackingEventsProvider(_query)),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return const EmptyState(
                    message: 'لم تُسجَّل تحديثات إضافية بعد',
                    icon: Icons.schedule_rounded,
                  );
                }
                final reversed = list.reversed.toList();
                return UnifiedList(
                  children: [
                    for (final ev in reversed)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Builder(
                              builder: (_) {
                                final (col, ico) =
                                    trackingStageStyle(ev.stage);
                                return Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: col.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(ico, color: col, size: 16),
                                );
                              },
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          ev.stage.label,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.ofTextPrimary(
                                              context,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        Fmt.dateTime(ev.createdAt),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: AppColors.ofMuted(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (ev.note != null &&
                                      ev.note!.trim().isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      ev.note!,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color:
                                            AppColors.ofTextSecondary(context),
                                      ),
                                    ),
                                  ],
                                  if (ev.updatedByName != null &&
                                      ev.updatedByName!.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      'بواسطة: ${ev.updatedByName}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: AppColors.ofMuted(context),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineStepTile extends StatelessWidget {
  const _TimelineStepTile({
    required this.stage,
    required this.isFirst,
    required this.isLast,
    required this.isCompleted,
    required this.isCurrent,
    this.event,
  });

  final OrderTrackingStage stage;
  final bool isFirst;
  final bool isLast;
  final bool isCompleted;
  final bool isCurrent;
  final InvoiceTrackingEvent? event;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = trackingStageStyle(stage);
    final active = isCompleted || isCurrent;
    final dotColor = active ? color : AppColors.ofBorder(context);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                if (!isFirst)
                  Container(
                    width: 2.5,
                    height: 10,
                    color: active ? color : AppColors.ofBorder(context),
                  )
                else
                  const SizedBox(height: 10),
                Container(
                  width: isCurrent ? 30 : 26,
                  height: isCurrent ? 30 : 26,
                  decoration: BoxDecoration(
                    color: active
                        ? dotColor
                        : AppColors.ofSurfaceSubtle(context),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: dotColor,
                      width: isCurrent ? 2.5 : 1.2,
                    ),
                    boxShadow: isCurrent
                        ? [
                            BoxShadow(
                              color: color.withValues(alpha: 0.32),
                              blurRadius: 10,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    isCompleted ? Icons.check_rounded : icon,
                    size: isCurrent ? 16 : 14,
                    color: active ? Colors.white : AppColors.ofMuted(context),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2.5,
                      color: isCompleted ? color : AppColors.ofBorder(context),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          stage.label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                active ? FontWeight.w800 : FontWeight.w600,
                            color: active
                                ? AppColors.ofTextPrimary(context)
                                : AppColors.ofMuted(context),
                          ),
                        ),
                      ),
                      if (event?.createdAt != null)
                        Text(
                          Fmt.dateTime(event!.createdAt),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ofTextSecondary(context),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    (event?.note?.trim().isNotEmpty ?? false)
                        ? event!.note!.trim()
                        : stage.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: active
                          ? AppColors.ofTextSecondary(context)
                          : AppColors.ofMuted(context),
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
