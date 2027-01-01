import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../shell/app_shell.dart';
import '../tracking/order_tracking_widgets.dart';
import 'design/customer_design_system.dart';
import 'state/customer_cart_provider.dart';
import 'widgets/customer_invoice_pdf_actions.dart';

/// صفحة طلباتي للعميل:
/// عرض جميع الطلبات في بطاقات منظمة مع تصفية حسب الحالة،
/// فتح تفاصيل كاملة للطلب، وتعديل/إلغاء الطلبات قيد الانتظار أو طباعة الفواتير المعتمدة.
class CustomerRequestsPage extends ConsumerStatefulWidget {
  const CustomerRequestsPage({super.key});

  @override
  ConsumerState<CustomerRequestsPage> createState() =>
      _CustomerRequestsPageState();
}

class _CustomerRequestsPageState extends ConsumerState<CustomerRequestsPage> {
  InvoiceRequestStatus? _statusFilter;
  bool _showInvoicesTab = false;

  Future<void> _refresh() async {
    ref.invalidate(invoiceRequestsProvider);
    final shopId = ref.read(customerLineContextProvider).valueOrNull?.shop?.id;
    if (shopId != null && shopId.isNotEmpty) {
      ref.invalidate(shopInvoicesProvider(shopId));
    }
    await ref.read(invoiceRequestsProvider.future);
  }

  void _openTracking({String? requestId, String? invoiceId}) {
    final uri = Uri(
      path: '/track-order',
      queryParameters: {
        if (requestId != null && requestId.isNotEmpty) 'requestId': requestId,
        if (invoiceId != null && invoiceId.isNotEmpty) 'invoiceId': invoiceId,
      },
    ).toString();
    context.push(uri);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(invoiceRequestsProvider);
    final recentSubmitted = ref.watch(recentSubmittedRequestProvider);
    final ctxVal = ref.watch(customerLineContextProvider).valueOrNull;
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return AppShell(
      titleWidget: CustomerStoreTitle(
        pageTitle: 'طلباتي',
        shopName: ctxVal?.shop?.name ?? ctxVal?.profile?.displayName,
      ),
      actions: [
        if (ctxVal != null) ...[
          CustomerHeaderBalanceBadge(ctx: ctxVal),
          const SizedBox(width: 8),
        ],
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: CustomerNotificationButton(
            unread: unread,
            onTap: () => context.push('/notifications'),
          ),
        ),
      ],
      body: ColoredBox(
        color: CustomerColors.canvas(context),
        child: Column(
          children: [
            // التبديل بين الطلبات والفواتير المعتمدة لتتبع الكل
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: CustomerColors.card(context),
                  borderRadius: CustomerRadius.borderMd,
                  border: Border.all(color: CustomerColors.border(context)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _OrderFilterChip(
                        label: 'طلباتي',
                        selected: !_showInvoicesTab,
                        onTap: () => setState(() => _showInvoicesTab = false),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _OrderFilterChip(
                        label: 'فواتيري وتتبعها',
                        selected: _showInvoicesTab,
                        onTap: () => setState(() => _showInvoicesTab = true),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _showInvoicesTab
                  ? _CustomerShopInvoicesTab(
                      shopId: ctxVal?.shop?.id,
                      onTrack: (inv) => _openTracking(invoiceId: inv.id),
                    )
                  : RefreshIndicator(
                      color: CustomerColors.brandOrange,
                      onRefresh: _refresh,
                      child: async.when(
            loading: () =>
                CustomerStateView.loading(message: 'جاري تحميل طلباتك...'),
            error: (e, _) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.65,
                  child: CustomerStateView.error(
                    message: describeError(e),
                    onRetry: _refresh,
                  ),
                ),
              ],
            ),
            data: (requests) {
              if (requests.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    if (recentSubmitted != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                        child: _SubmittedInvoicePrintBanner(
                          req: recentSubmitted,
                          onDismiss: () => ref
                              .read(recentSubmittedRequestProvider.notifier)
                              .clear(),
                        ),
                      ),
                    SizedBox(
                      height: MediaQuery.sizeOf(context).height * 0.62,
                      child: CustomerStateView.empty(
                        icon: Icons.receipt_long_outlined,
                        title: 'لا توجد طلبات حتى الآن',
                        subtitle:
                            'عند إرسال طلب من سلة التسوق ستظهر جميع طلباتك هنا لمتابعة حالتها وتفاصيلها.',
                        actionLabel: 'العودة للتسوق',
                        actionIcon: Icons.storefront_outlined,
                        onAction: () => context.go('/customer-home'),
                      ),
                    ),
                  ],
                );
              }

              final filtered = _statusFilter == null
                  ? requests
                  : requests.where((r) => r.status == _statusFilter).toList();

              return CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (recentSubmitted != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                        child: _SubmittedInvoicePrintBanner(
                          req: recentSubmitted,
                          onDismiss: () => ref
                              .read(recentSubmittedRequestProvider.notifier)
                              .clear(),
                        ),
                      ),
                    ),
                  // شريط تصفية الحالات
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 4),
                      child: SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          children: [
                            _OrderFilterChip(
                              label: 'الكل (${requests.length})',
                              selected: _statusFilter == null,
                              onTap: () => setState(() => _statusFilter = null),
                            ),
                            const SizedBox(width: 8),
                            for (final st in InvoiceRequestStatus.values) ...[
                              _OrderFilterChip(
                                label:
                                    '${st.label} (${requests.where((r) => r.status == st).length})',
                                selected: _statusFilter == st,
                                onTap: () => setState(() => _statusFilter = st),
                              ),
                              const SizedBox(width: 8),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                  if (filtered.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: CustomerStateView.empty(
                          icon: Icons.filter_list_off_rounded,
                          title: 'لا توجد طلبات بهذه الحالة',
                          subtitle: 'جرّب اختيار حالة أخرى أو عرض جميع الطلبات.',
                          actionLabel: 'عرض الكل',
                          onAction: () => setState(() => _statusFilter = null),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                      sliver: SliverList.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final req = filtered[i];
                          return _OrderCard(
                            req: req,
                            onOpenDetails: () => _openOrderDetails(req),
                            onTrack: () => _openTracking(
                              requestId: req.id,
                              invoiceId: req.invoiceId,
                            ),
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openOrderDetails(InvoiceRequest req) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CustomerColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(CustomerRadius.xl),
        ),
      ),
      builder: (sheetCtx) => _OrderDetailsSheet(
        req: req,
        onEdit: () async {
          Navigator.of(sheetCtx).pop();
          await _editRequest(req);
        },
        onCancel: () async {
          Navigator.of(sheetCtx).pop();
          await _cancelRequest(req);
        },
      ),
    );
  }

  Future<void> _cancelRequest(InvoiceRequest req) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'إلغاء الطلب',
      message: 'هل أنت متأكد من إلغاء هذا الطلب؟',
      confirmLabel: 'إلغاء الطلب',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(salesRepositoryProvider).cancelInvoiceRequest(req.id);
      ref.invalidate(invoiceRequestsProvider);
      if (mounted) {
        AppFeedback.success(context, 'تم إلغاء الطلب بنجاح');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _editRequest(InvoiceRequest req) async {
    final edited = await showDialog<bool>(
      context: context,
      builder: (_) => _EditRequestDialog(req: req),
    );
    if (edited == true && mounted) {
      ref.invalidate(invoiceRequestsProvider);
      AppFeedback.success(context, 'تم تعديل الطلب بنجاح');
    }
  }
}

class _OrderFilterChip extends StatelessWidget {
  const _OrderFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? CustomerColors.brandOrange
          : CustomerColors.card(context),
      borderRadius: CustomerRadius.borderPill,
      child: InkWell(
        onTap: onTap,
        borderRadius: CustomerRadius.borderPill,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: CustomerRadius.borderPill,
            border: Border.all(
              color: selected
                  ? CustomerColors.brandOrange
                  : CustomerColors.border(context),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: CustomerText.fontFamily,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected
                  ? Colors.white
                  : CustomerColors.textSecondary(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.req,
    required this.onOpenDetails,
    required this.onTrack,
  });

  final InvoiceRequest req;
  final VoidCallback onOpenDetails;
  final VoidCallback onTrack;

  String get _shortOrderNumber {
    final clean = req.id.replaceAll('-', '');
    final part = clean.length >= 6 ? clean.substring(0, 6) : clean;
    return '#${part.toUpperCase()}';
  }

  int get _totalUnits =>
      req.items.fold<int>(0, (sum, item) => sum + item.quantity);

  @override
  Widget build(BuildContext context) {
    final (statusColor, statusBg, statusIcon) = _statusStyle(context, req.status);
    final previewItems = req.items.take(2).toList();
    final remainingCount = req.items.length - previewItems.length;

    return CustomerCard(
      padding: const EdgeInsets.all(14),
      onTap: onOpenDetails,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الصف العلوي: رقم الطلب + الحالة
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'طلب $_shortOrderNumber',
                          style: CustomerText.cardTitle(context).copyWith(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        CustomerStatusBadge(
                          label: req.invoiceType.label,
                          color: req.isPhonesRequest
                              ? CustomerColors.infoColor(context)
                              : CustomerColors.brandOrangeDark,
                          backgroundColor: req.isPhonesRequest
                              ? CustomerColors.infoBg(context)
                              : CustomerColors.primarySoft(context),
                          icon: req.isPhonesRequest
                              ? Icons.smartphone_rounded
                              : Icons.headphones_outlined,
                          compact: true,
                        ),
                        Text(
                          Fmt.since(req.createdAt),
                          style: CustomerText.caption(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Fmt.dateTime(req.createdAt),
                      style: CustomerText.caption(context).copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              CustomerStatusBadge(
                label: req.status.label,
                color: statusColor,
                backgroundColor: statusBg,
                icon: statusIcon,
              ),
            ],
          ),
          const Divider(height: 18),

          // معاينة المنتجات في الطلب
          for (final item in previewItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${item.productName} × ${item.quantity}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CustomerText.body(context).copyWith(
                        fontSize: 12.5,
                        color: CustomerColors.textPrimary(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    Fmt.moneyWithCurrency(item.lineTotal),
                    style: CustomerText.caption(context).copyWith(
                      fontWeight: FontWeight.w600,
                      color: CustomerColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          if (remainingCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Text(
                '+ $remainingCount منتجات أخرى',
                style: CustomerText.caption(context).copyWith(
                  color: CustomerColors.primaryText(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

          const Divider(height: 18),

          // شريط تتبع حالة الفاتورة الاحترافي
          OrderTrackingMiniBar(stage: req.trackingStage),
          const SizedBox(height: 10),

          // الصف السفلي: عدد المنتجات + الإجمالي + زر التتبع + PDF + التفاصيل
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${req.items.length} أصناف · $_totalUnits قطعة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CustomerText.caption(context),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Fmt.moneyWithCurrency(req.netEstimatedTotal),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CustomerText.price(context, size: 15.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.end,
                  children: [
                    InkWell(
                      onTap: onTrack,
                      borderRadius: CustomerRadius.borderSm,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: CustomerColors.primarySoft(context),
                          borderRadius: CustomerRadius.borderSm,
                          border: Border.all(
                            color: CustomerColors.brandOrange
                                .withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.timeline_rounded,
                              size: 14,
                              color: CustomerColors.brandOrange,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'تتبع',
                              style: CustomerText.caption(context).copyWith(
                                fontWeight: FontWeight.w800,
                                color: CustomerColors.brandOrangeDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (req.status != InvoiceRequestStatus.rejected)
                      CustomerPdfQuickPrintButton(req: req),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: CustomerColors.surfaceSubtle(context),
                        borderRadius: CustomerRadius.borderSm,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'التفاصيل',
                            style: CustomerText.caption(context).copyWith(
                              fontWeight: FontWeight.w700,
                              color: CustomerColors.textPrimary(context),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_left_rounded,
                            size: 16,
                            color: CustomerColors.textPrimary(context),
                          ),
                        ],
                      ),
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

(Color, Color, IconData) _statusStyle(
  BuildContext context,
  InvoiceRequestStatus status,
) {
  return switch (status) {
    InvoiceRequestStatus.pending => (
        CustomerColors.warningColor(context),
        CustomerColors.warningBg(context),
        Icons.schedule_rounded,
      ),
    InvoiceRequestStatus.accepted => (
        CustomerColors.infoColor(context),
        CustomerColors.infoBg(context),
        Icons.thumb_up_alt_outlined,
      ),
    InvoiceRequestStatus.converted => (
        CustomerColors.successColor(context),
        CustomerColors.successBg(context),
        Icons.check_circle_outline_rounded,
      ),
    InvoiceRequestStatus.rejected => (
        CustomerColors.dangerColor(context),
        CustomerColors.dangerBg(context),
        Icons.cancel_outlined,
      ),
  };
}

class _OrderDetailsSheet extends StatelessWidget {
  const _OrderDetailsSheet({
    required this.req,
    required this.onEdit,
    required this.onCancel,
  });

  final InvoiceRequest req;
  final VoidCallback onEdit;
  final VoidCallback onCancel;

  String get _shortOrderNumber {
    final clean = req.id.replaceAll('-', '');
    final part = clean.length >= 6 ? clean.substring(0, 6) : clean;
    return '#${part.toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final (statusColor, statusBg, statusIcon) = _statusStyle(context, req.status);
    final totalUnits =
        req.items.fold<int>(0, (sum, item) => sum + item.quantity);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تفاصيل الطلب $_shortOrderNumber',
                          style: CustomerText.h1(context).copyWith(fontSize: 17),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          Fmt.dateTime(req.createdAt),
                          style: CustomerText.caption(context),
                        ),
                      ],
                    ),
                  ),
                  CustomerStatusBadge(
                    label: req.status.label,
                    color: statusColor,
                    backgroundColor: statusBg,
                    icon: statusIcon,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: CustomerColors.canvas(context),
                        borderRadius: CustomerRadius.borderMd,
                        border: Border.all(
                          color: CustomerColors.border(context),
                        ),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < req.items.length; i++) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          req.items[i].productName,
                                          style:
                                              CustomerText.cardTitle(context),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${req.items[i].quantity} × ${Fmt.moneyWithCurrency(req.items[i].unitPrice)}',
                                          style: CustomerText.caption(context),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    Fmt.moneyWithCurrency(
                                      req.items[i].lineTotal,
                                    ),
                                    style: CustomerText.cardTitle(context),
                                  ),
                                ],
                              ),
                            ),
                            if (i != req.items.length - 1)
                              Divider(
                                height: 1,
                                color: CustomerColors.border(context),
                              ),
                          ],
                        ],
                      ),
                    ),
                    if (req.notes != null && req.notes!.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: CustomerColors.surfaceSubtle(context),
                          borderRadius: CustomerRadius.borderMd,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ملاحظات الطلب',
                              style: CustomerText.caption(context).copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              req.notes!,
                              style: CustomerText.body(context),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CustomerColors.primarySoft(context),
                        borderRadius: CustomerRadius.borderMd,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'الإجمالي ($totalUnits قطعة)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CustomerText.cardTitle(context),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            Fmt.moneyWithCurrency(req.estimatedTotal),
                            style: CustomerText.price(context, size: 17),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (req.status == InvoiceRequestStatus.pending) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: CustomerButton(
                        label: 'إلغاء الطلب',
                        icon: Icons.cancel_outlined,
                        variant: CustomerButtonVariant.danger,
                        onPressed: onCancel,
                      ),
                    ),
                    if (!req.isPhonesRequest) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomerButton(
                          label: 'تعديل الطلب',
                          icon: Icons.edit_outlined,
                          onPressed: onEdit,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              if (req.status != InvoiceRequestStatus.rejected) ...[
                const SizedBox(height: 12),
                CustomerPdfActionsBar(req: req),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SubmittedInvoicePrintBanner extends StatelessWidget {
  const _SubmittedInvoicePrintBanner({
    required this.req,
    required this.onDismiss,
  });

  final InvoiceRequest req;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final code = CustomerInvoicePdfHelper.shortCodeForId(req.id);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CustomerColors.card(context),
        borderRadius: CustomerRadius.borderLg,
        border: Border.all(
          color: CustomerColors.brandOrange.withValues(alpha: 0.45),
        ),
        boxShadow: CustomerShadows.card(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: CustomerColors.successBg(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle_outline_rounded,
                  color: CustomerColors.successColor(context),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تم استلام طلب الفاتورة #$code',
                      style: CustomerText.cardTitle(context),
                    ),
                    Text(
                      'بإجمالي ${Fmt.moneyWithCurrency(req.estimatedTotal)} · جاهزة للطباعة أو المشاركة بصيغة PDF',
                      style: CustomerText.caption(context),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'إخفاء',
                onPressed: onDismiss,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: CustomerColors.textMuted(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CustomerPdfActionsBar(req: req, compact: true),
        ],
      ),
    );
  }
}

class _EditRequestDialog extends ConsumerStatefulWidget {
  const _EditRequestDialog({required this.req});

  final InvoiceRequest req;

  @override
  ConsumerState<_EditRequestDialog> createState() => _EditRequestDialogState();
}

class _EditRequestDialogState extends ConsumerState<_EditRequestDialog> {
  late final Map<String, int> _quantities;
  late final TextEditingController _notes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _quantities = {
      for (final item in widget.req.items)
        if (item.productId != null) item.productId!: item.quantity,
    };
    _notes = TextEditingController(text: widget.req.notes ?? '');
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final items = _quantities.entries
        .where((e) => e.value > 0)
        .map((e) => {'product_id': e.key, 'quantity': e.value})
        .toList();

    if (items.isEmpty) {
      AppFeedback.info(context, 'يجب أن يحتوي الطلب على صنف واحد على الأقل');
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(salesRepositoryProvider).updateInvoiceRequest(
            requestId: widget.req.id,
            items: items,
            notes: _notes.text,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'تعديل الطلب',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in widget.req.items)
              if (item.productId != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.productName,
                          style: CustomerText.cardTitle(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CustomerQtyStepper(
                        quantity: _quantities[item.productId!] ?? 0,
                        height: 32,
                        onIncrement: () {
                          if (_busy) return;
                          setState(() {
                            final id = item.productId!;
                            final q = _quantities[id] ?? 0;
                            _quantities[id] = q + 1;
                          });
                        },
                        onDecrement: () {
                          if (_busy) return;
                          setState(() {
                            final id = item.productId!;
                            final q = _quantities[id] ?? 0;
                            if (q > 0) _quantities[id] = q - 1;
                          });
                        },
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 10),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        CustomerButton(
          label: 'حفظ التعديلات',
          height: 38,
          isLoading: _busy,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }
}

/// تبويب فواتير المحل للعميل مع شريط التتبع الاحترافي وإمكانية متابعة كل فاتورة.
class _CustomerShopInvoicesTab extends ConsumerWidget {
  const _CustomerShopInvoicesTab({
    required this.shopId,
    required this.onTrack,
  });

  final String? shopId;
  final ValueChanged<Invoice> onTrack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (shopId == null || shopId!.isEmpty) {
      return CustomerStateView.empty(
        icon: Icons.storefront_outlined,
        title: 'لا يوجد محل مرتبط',
        subtitle: 'تواصل مع الإدارة لربط حسابك بمحل لمتابعة فواتيرك.',
      );
    }

    final async = ref.watch(shopInvoicesProvider(shopId!));

    return RefreshIndicator(
      color: CustomerColors.brandOrange,
      onRefresh: () async {
        ref.invalidate(shopInvoicesProvider(shopId!));
        await ref.read(shopInvoicesProvider(shopId!).future);
      },
      child: async.when(
        loading: () =>
            CustomerStateView.loading(message: 'جاري تحميل فواتيرك...'),
        error: (e, _) => CustomerStateView.error(
          message: describeError(e),
          onRetry: () => ref.invalidate(shopInvoicesProvider(shopId!)),
        ),
        data: (invoices) {
          if (invoices.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.55,
                  child: CustomerStateView.empty(
                    icon: Icons.receipt_long_outlined,
                    title: 'لا توجد فواتير مسجلة بعد',
                    subtitle:
                        'ستظهر هنا جميع الفواتير المعتمدة لمحلك مع إمكانية تتبع حالتها خطوة بخطوة.',
                  ),
                ),
              ],
            );
          }

          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
            itemCount: invoices.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final inv = invoices[i];
              return CustomerCard(
                padding: const EdgeInsets.all(14),
                onTap: () => onTrack(inv),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'فاتورة ${inv.numberLabel}',
                                style: CustomerText.cardTitle(context).copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                Fmt.dateTime(inv.createdAt),
                                style: CustomerText.caption(context),
                              ),
                            ],
                          ),
                        ),
                        CustomerStatusBadge(
                          label: inv.paymentStatus.label,
                          color: inv.paymentStatus == PaymentStatus.paid
                              ? CustomerColors.successColor(context)
                              : (inv.paymentStatus == PaymentStatus.partial
                                  ? CustomerColors.warningColor(context)
                                  : CustomerColors.dangerColor(context)),
                          backgroundColor:
                              inv.paymentStatus == PaymentStatus.paid
                                  ? CustomerColors.successBg(context)
                                  : (inv.paymentStatus == PaymentStatus.partial
                                      ? CustomerColors.warningBg(context)
                                      : CustomerColors.dangerBg(context)),
                          compact: true,
                        ),
                      ],
                    ),
                    const Divider(height: 18),
                    OrderTrackingMiniBar(stage: inv.trackingStage),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (inv.discount > 0)
                                Text(
                                  'حسم: -${Fmt.moneyWithCurrency(inv.discount)}',
                                  style: CustomerText.caption(context).copyWith(
                                    color: CustomerColors.successColor(context),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              Text(
                                Fmt.moneyWithCurrency(inv.total),
                                style: CustomerText.price(context, size: 16),
                              ),
                            ],
                          ),
                        ),
                        CustomerButton(
                          label: 'تتبع الفاتورة',
                          icon: Icons.timeline_rounded,
                          height: 36,
                          fontSize: 12,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          onPressed: () => onTrack(inv),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
