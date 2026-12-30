import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/ui_helpers.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';

/// لون وأيقونة كل مرحلة من مراحل تتبع الفاتورة.
(Color, IconData) trackingStageStyle(OrderTrackingStage stage) =>
    switch (stage) {
      OrderTrackingStage.received => (AppColors.info, Icons.inbox_rounded),
      OrderTrackingStage.confirmed => (
        AppColors.primary,
        Icons.verified_rounded,
      ),
      OrderTrackingStage.preparing => (
        AppColors.warning,
        Icons.inventory_2_rounded,
      ),
      OrderTrackingStage.outForDelivery => (
        AppColors.teal,
        Icons.local_shipping_rounded,
      ),
      OrderTrackingStage.delivered => (
        AppColors.success,
        Icons.check_circle_rounded,
      ),
      OrderTrackingStage.cancelled => (AppColors.danger, Icons.cancel_rounded),
    };

/// شريط تتبع مصغّر من 5 مراحل يُعرض على بطاقات الطلبات والفواتير.
class OrderTrackingMiniBar extends StatelessWidget {
  const OrderTrackingMiniBar({
    super.key,
    required this.stage,
    this.showLabels = true,
  });

  final OrderTrackingStage stage;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    if (stage.isCancelled) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: AppRadius.borderSm,
          border: Border.all(color: AppColors.dangerBorder),
        ),
        child: Row(
          children: [
            Icon(
              Icons.cancel_rounded,
              size: 16,
              color: AppColors.ofDanger(context),
            ),
            const SizedBox(width: 6),
            Text(
              stage.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.ofDanger(context),
              ),
            ),
          ],
        ),
      );
    }

    final currentIdx = stage.stepIndex;
    const steps = OrderTrackingStage.activeSteps;
    final (activeColor, activeIcon) = trackingStageStyle(stage);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showLabels)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              children: [
                Icon(activeIcon, size: 15, color: activeColor),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    stage.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: activeColor,
                    ),
                  ),
                ),
                Text(
                  '${currentIdx + 1} / ${steps.length}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofMuted(context),
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
        Row(
          children: [
            for (var i = 0; i < steps.length; i++) ...[
              _MiniStepDot(
                completed: i < currentIdx,
                current: i == currentIdx,
                color: activeColor,
              ),
              if (i < steps.length - 1)
                Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i < currentIdx
                          ? activeColor
                          : AppColors.ofBorder(context),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }
}

class _MiniStepDot extends StatelessWidget {
  const _MiniStepDot({
    required this.completed,
    required this.current,
    required this.color,
  });

  final bool completed;
  final bool current;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 18,
      child: Center(
        child: AnimatedScale(
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          scale: current ? 1.0 : 0.78,
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: completed || current
                  ? color
                  : AppColors.ofSurfaceSubtle(context),
              shape: BoxShape.circle,
              border: Border.all(
                color: completed || current
                    ? color
                    : AppColors.ofBorder(context),
                width: current ? 2.2 : 1.2,
              ),
            ),
            alignment: Alignment.center,
            child: completed
                ? const Icon(Icons.check_rounded, size: 11, color: Colors.white)
                : (current
                    ? Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null),
          ),
        ),
      ),
    );
  }
}

/// نافذة تحديث مرحلة تتبع الفاتورة/الطلب (للإدارة والمندوب) مع إشعار فوري للعميل.
Future<OrderTrackingStage?> showUpdateTrackingStageSheet(
  BuildContext context,
  WidgetRef ref, {
  required OrderTrackingStage currentStage,
  String? requestId,
  String? invoiceId,
  String? titleLabel,
}) {
  return showModalBottomSheet<OrderTrackingStage>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.ofSurface(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _UpdateTrackingStageSheet(
      currentStage: currentStage,
      requestId: requestId,
      invoiceId: invoiceId,
      titleLabel: titleLabel,
    ),
  );
}

class _UpdateTrackingStageSheet extends ConsumerStatefulWidget {
  const _UpdateTrackingStageSheet({
    required this.currentStage,
    this.requestId,
    this.invoiceId,
    this.titleLabel,
  });

  final OrderTrackingStage currentStage;
  final String? requestId;
  final String? invoiceId;
  final String? titleLabel;

  @override
  ConsumerState<_UpdateTrackingStageSheet> createState() =>
      _UpdateTrackingStageSheetState();
}

class _UpdateTrackingStageSheetState
    extends ConsumerState<_UpdateTrackingStageSheet> {
  late OrderTrackingStage _selected =
      widget.currentStage.nextStep ?? widget.currentStage;
  final _noteCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(salesRepositoryProvider).updateOrderTrackingStage(
            stage: _selected,
            requestId: widget.requestId,
            invoiceId: widget.invoiceId,
            note: _noteCtrl.text.trim(),
          );
      ref.invalidate(invoiceRequestsProvider);
      ref.invalidate(allInvoicesProvider);
      ref.invalidate(pendingInvoicesProvider);
      if (widget.invoiceId != null) {
        ref.invalidate(invoiceDetailProvider(widget.invoiceId!));
      }
      ref.invalidate(
        trackingEventsProvider(
          TrackingQuery(
            requestId: widget.requestId,
            invoiceId: widget.invoiceId,
          ),
        ),
      );
      if (mounted) {
        HapticFeedback.lightImpact();
        Navigator.of(context).pop(_selected);
        AppFeedback.success(
          context,
          'تم تحديث الحالة إلى «${_selected.label}» وإشعار العميل فوراً',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.ofBorder(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'تحديث حالة تتبع ${widget.titleLabel ?? 'الفاتورة'}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'سيصل للعميل إشعار فوري فور حفظ التحديث.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.ofTextSecondary(context),
              ),
            ),
            const SizedBox(height: 14),
            for (final st in OrderTrackingStage.values) ...[
              Builder(
                builder: (_) {
                  final (color, icon) = trackingStageStyle(st);
                  final isSelected = _selected == st;
                  final isCurrent = widget.currentStage == st;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: InkWell(
                      borderRadius: AppRadius.borderMd,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selected = st);
                      },
                      child: AnimatedContainer(
                        duration: AppMotion.fast,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? color.withValues(alpha: 0.12)
                              : AppColors.ofBg(context),
                          borderRadius: AppRadius.borderMd,
                          border: Border.all(
                            color: isSelected
                                ? color
                                : AppColors.ofBorder(context),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(icon, color: color, size: 18),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        st.label,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color:
                                              AppColors.ofTextPrimary(context),
                                        ),
                                      ),
                                      if (isCurrent) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '(الحالية)',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: color,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  Text(
                                    st.description,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.ofTextSecondary(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              isSelected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              color: isSelected
                                  ? color
                                  : AppColors.ofMuted(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ملاحظة للعميل (اختياري)',
                hintText: 'مثال: تم تجهيز البضاعة وستصل خلال ساعتين مع المندوب',
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.notifications_active_outlined),
              label: const Text('حفظ وإرسال إشعار للعميل'),
            ),
          ],
        ),
      ),
    );
  }
}
