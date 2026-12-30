import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../data/models/user_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../invoices/invoice_preview_dialog.dart';
import '../invoices/invoice_widgets.dart';
import '../shell/app_shell.dart';
import '../tracking/order_tracking_widgets.dart';

enum _AdminOrderTab { pending, all, customerRequests }

/// فواتير الإدارة: بانتظار المراجعة / الكل / طلبات العملاء.
class AdminOrdersPage extends ConsumerStatefulWidget {
  const AdminOrdersPage({super.key, this.initialTab});

  final String? initialTab;

  @override
  ConsumerState<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends ConsumerState<AdminOrdersPage> {
  late _AdminOrderTab _tab = widget.initialTab == 'requests'
      ? _AdminOrderTab.customerRequests
      : _AdminOrderTab.pending;

  @override
  Widget build(BuildContext context) {
    final async = _tab == _AdminOrderTab.pending
        ? ref.watch(pendingInvoicesProvider)
        : ref.watch(allInvoicesProvider);

    return AppShell(
      title: 'الفواتير',
      actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: () {
            ref.invalidate(pendingInvoicesProvider);
            ref.invalidate(allInvoicesProvider);
            ref.invalidate(invoiceRequestsProvider);
          },
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.ofSurface(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.ofBorder(context)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _OrderSegmentedTab(
                      label: 'بانتظار المراجعة',
                      selected: _tab == _AdminOrderTab.pending,
                      onTap: () =>
                          setState(() => _tab = _AdminOrderTab.pending),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _OrderSegmentedTab(
                      label: 'كل الفواتير',
                      selected: _tab == _AdminOrderTab.all,
                      onTap: () => setState(() => _tab = _AdminOrderTab.all),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _OrderSegmentedTab(
                      label: 'طلبات العملاء',
                      selected: _tab == _AdminOrderTab.customerRequests,
                      onTap: () => setState(
                        () => _tab = _AdminOrderTab.customerRequests,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _tab == _AdminOrderTab.customerRequests
                ? const _AdminCustomerRequestsList()
                : RefreshIndicator(
                    onRefresh: () async {
                      if (_tab == _AdminOrderTab.pending) {
                        ref.invalidate(pendingInvoicesProvider);
                        await ref.read(pendingInvoicesProvider.future);
                      } else {
                        ref.invalidate(allInvoicesProvider);
                        await ref.read(allInvoicesProvider.future);
                      }
                    },
                    child: async.when(
                      loading: () => const LoadingView(),
                      error: (e, _) => ErrorView(
                        message: describeError(e),
                        onRetry: () {
                          ref.invalidate(pendingInvoicesProvider);
                          ref.invalidate(allInvoicesProvider);
                        },
                      ),
                      data: (invoices) => invoices.isEmpty
                          ? EmptyState(
                              message: _tab == _AdminOrderTab.pending
                                  ? 'لا توجد فواتير بانتظار المراجعة'
                                  : 'لا توجد فواتير',
                              icon: Icons.receipt_long_outlined,
                            )
                          : ListView.separated(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                4,
                                16,
                                80,
                              ),
                              itemCount: invoices.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 4),
                              itemBuilder: (context, i) {
                                final inv = invoices[i];
                                return InvoiceTile(
                                  invoice: inv,
                                  showDistributor: true,
                                  onPreview: () => showInvoicePreviewDialog(
                                    context,
                                    ref,
                                    inv,
                                  ),
                                  onTap: () async {
                                    await context.push('/invoice/${inv.id}');
                                    ref.invalidate(pendingInvoicesProvider);
                                    ref.invalidate(allInvoicesProvider);
                                  },
                                );
                              },
                            ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _AdminCustomerRequestsList extends ConsumerWidget {
  const _AdminCustomerRequestsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(invoiceRequestsProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(invoiceRequestsProvider);
        await ref.read(invoiceRequestsProvider.future);
      },
      child: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(invoiceRequestsProvider),
        ),
        data: (requests) {
          if (requests.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: const [
                EmptyState(
                  message: 'لا توجد طلبات فواتير من العملاء',
                  icon: Icons.inbox_outlined,
                ),
              ],
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
            itemCount: requests.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _AdminRequestCard(req: requests[i]),
          );
        },
      ),
    );
  }
}

class _AdminRequestCard extends ConsumerStatefulWidget {
  const _AdminRequestCard({required this.req});

  final InvoiceRequest req;

  @override
  ConsumerState<_AdminRequestCard> createState() => _AdminRequestCardState();
}

class _AdminRequestCardState extends ConsumerState<_AdminRequestCard> {
  bool _busy = false;

  Future<void> _approveFromCentral() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(salesRepositoryProvider)
          .adminConvertInvoiceRequest(widget.req.id);
      ref.invalidate(invoiceRequestsProvider);
      ref.invalidate(pendingInvoicesProvider);
      ref.invalidate(allInvoicesProvider);
      if (mounted) {
        AppFeedback.success(
          context,
          'تم اعتماد الطلب وإنشاء الفاتورة من المخزن العام',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _assignToDistributor() async {
    if (_busy) return;
    final selected = await showModalBottomSheet<Profile>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _SelectDistributorSheet(
        currentDistributorId: widget.req.distributorId,
      ),
    );
    if (selected == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(salesRepositoryProvider).adminAssignInvoiceRequest(
            requestId: widget.req.id,
            distributorId: selected.id,
            shopName: widget.req.shopName,
          );
      ref.invalidate(invoiceRequestsProvider);
      if (mounted) {
        AppFeedback.success(
          context,
          'تم إسناد الطلب إلى المندوب ${selected.fullName}',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'رفض الطلب',
      message: 'هل تريد رفض طلب الفاتورة من ${widget.req.shopName ?? 'العميل'}؟',
      confirmLabel: 'رفض',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(salesRepositoryProvider).respondInvoiceRequest(
            requestId: widget.req.id,
            status: InvoiceRequestStatus.rejected,
          );
      ref.invalidate(invoiceRequestsProvider);
      if (mounted) AppFeedback.info(context, 'تم رفض الطلب');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.req;
    final color = switch (req.status) {
      InvoiceRequestStatus.pending => AppColors.ofWarning(context),
      InvoiceRequestStatus.accepted => AppColors.ofInfo(context),
      InvoiceRequestStatus.converted => AppColors.ofSuccess(context),
      InvoiceRequestStatus.rejected => AppColors.ofDanger(context),
    };
    final isDirectToAdmin = req.distributorId == null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  req.shopName ?? 'عميل',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
              ),
              StatusChip(
                label: isDirectToAdmin ? 'مباشر للإدارة' : 'للمندوب',
                color: isDirectToAdmin ? AppColors.primary : AppColors.info,
                compact: true,
              ),
              const SizedBox(width: 6),
              StatusChip(label: req.status.label, color: color, compact: true),
            ],
          ),
          const SizedBox(height: 8),
          for (final item in req.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${item.productName} × ${item.quantity}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                  ),
                  Text(
                    Fmt.money(item.lineTotal),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                ],
              ),
            ),
          if (req.notes != null && req.notes!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'ملاحظة: ${req.notes}',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.ofTextSecondary(context),
              ),
            ),
          ],
          const Divider(height: 16),
          OrderTrackingMiniBar(stage: req.trackingStage),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                Fmt.dateTime(req.createdAt),
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.ofMuted(context),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (req.discountAmount > 0)
                    Text(
                      'حسم: -${Fmt.money(req.discountAmount)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofSuccess(context),
                      ),
                    ),
                  Text(
                    'الإجمالي: ${Fmt.money(req.netEstimatedTotal)}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => showUpdateTrackingStageSheet(
                            context,
                            ref,
                            currentStage: req.trackingStage,
                            requestId: req.id,
                            invoiceId: req.invoiceId,
                            titleLabel: req.shopName ?? 'الطلب',
                          ),
                  icon: const Icon(Icons.timeline_rounded, size: 16),
                  label: const Text('تحديث التتبع'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    final uri = Uri(
                      path: '/track-order',
                      queryParameters: {
                        'requestId': req.id,
                        if (req.invoiceId != null) 'invoiceId': req.invoiceId!,
                      },
                    ).toString();
                    context.push(uri);
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: const Text('عرض السجل'),
                ),
              ),
            ],
          ),
          if (req.status == InvoiceRequestStatus.pending) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _reject,
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: const Text('رفض'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton.tonalIcon(
                    onPressed: _busy ? null : _assignToDistributor,
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                    label: Text(
                      isDirectToAdmin ? 'إسناد لمندوب' : 'تغيير المندوب',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _approveFromCentral,
                icon: const Icon(Icons.check_circle_outline, size: 17),
                label: const Text('اعتماد من المخزن العام'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderSegmentedTab extends StatelessWidget {
  const _OrderSegmentedTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.ofSelectedTile(context)
              : AppColors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.transparent,
            width: 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? AppColors.ofTextPrimary(context)
                : AppColors.ofTextSecondary(context),
          ),
        ),
      ),
    );
  }
}

class _SelectDistributorSheet extends ConsumerWidget {
  const _SelectDistributorSheet({this.currentDistributorId});

  final String? currentDistributorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(distributorsProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'اختر المندوب لإسناد الطلب',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.55,
              ),
              child: async.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: LoadingView(),
                ),
                error: (e, _) => ErrorView(
                  message: describeError(e),
                  onRetry: () => ref.invalidate(distributorsProvider),
                ),
                data: (distributors) {
                  final active = distributors.where((d) => d.isActive).toList();
                  if (active.isEmpty) {
                    return const EmptyState(
                      message: 'لا يوجد مناديب نشطون حالياً',
                      icon: Icons.person_off_outlined,
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: active.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final d = active[i];
                      final isCurrent = d.id == currentDistributorId;
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isCurrent
                                ? AppColors.primary
                                : AppColors.ofBorder(context),
                          ),
                        ),
                        leading: CircleAvatar(
                          backgroundColor:
                              AppColors.primary.withValues(alpha: 0.12),
                          child: const Icon(
                            Icons.person_outline,
                            color: AppColors.primary,
                          ),
                        ),
                        title: Text(
                          d.fullName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: d.phone != null && d.phone!.isNotEmpty
                            ? Text(d.phone!)
                            : null,
                        trailing: isCurrent
                            ? const StatusChip(
                                label: 'المعيّن حالياً',
                                color: AppColors.primary,
                                compact: true,
                              )
                            : const Icon(Icons.chevron_left_rounded),
                        onTap: () => Navigator.of(context).pop(d),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
