import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../data/models/user_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../invoices/invoice_merge_sheet.dart';
import '../invoices/invoice_preview_dialog.dart';
import '../invoices/invoice_widgets.dart';
import '../shell/app_shell.dart';
import '../tracking/order_tracking_widgets.dart';

enum _AdminOrderTab { pending, all, customerRequests }

/// واجهة مراجعة وإدارة الفواتير للأدمن:
/// • ملخص KPI فوري (العدد، الإجمالي، المتبقي غير المدفوع)
/// • بحث وتصفية حسب النوع (إكسسوارات / جوالات) وحالة الدفع والمندوب
/// • بطاقات مراجعة واضحة بإجراءات سريعة (اعتماد المراجعة بضغطة، معاينة، دمج، تفاصيل)
/// • تبويب طلبات العملاء المفصولة بين الجوالات والإكسسوارات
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

  final _searchCtrl = TextEditingController();
  String _query = '';
  InvoiceType? _typeFilter;
  PaymentStatus? _paymentFilter;
  String? _distributorFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.invalidate(pendingInvoicesProvider);
    ref.invalidate(allInvoicesProvider);
    ref.invalidate(invoiceRequestsProvider);
    ref.invalidate(dashboardStatsProvider);
  }

  Future<void> _quickReview(Invoice inv) async {
    final note = await promptText(
      context,
      title: 'اعتماد مراجعة الفاتورة ${inv.numberLabel}',
      hint: 'ملاحظة المراجعة (اختياري)',
      confirmLabel: 'اعتماد المراجعة',
    );
    if (note == null || !mounted) return;
    try {
      await ref.read(salesRepositoryProvider).reviewInvoice(
            inv.id,
            note: note.trim().isEmpty ? null : note.trim(),
          );
      _refreshAll();
      if (mounted) {
        AppFeedback.success(
          context,
          'تمت مراجعة واعتماد الفاتورة ${inv.numberLabel}',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount =
        ref.watch(pendingInvoicesProvider).valueOrNull?.length ?? 0;
    final pendingReqsCount = ref
            .watch(invoiceRequestsProvider)
            .valueOrNull
            ?.where((r) => r.status == InvoiceRequestStatus.pending)
            .length ??
        0;
    final async = _tab == _AdminOrderTab.pending
        ? ref.watch(pendingInvoicesProvider)
        : ref.watch(allInvoicesProvider);
    final currentRate = ref.watch(usdSypRateProvider).valueOrNull;
    final defaultCurrency =
        ref.watch(defaultCurrencyProvider).valueOrNull ?? AppCurrency.usd;

    return AppShell(
      title: 'مراجعة الفواتير',
      actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: _refreshAll,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      body: Column(
        children: [
          // شريط التبويبات الثلاثة مع عدّادات واضحة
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
                      label: 'للمراجعة',
                      count: pendingCount,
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
                      count: pendingReqsCount,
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

          // شريط البحث والفلاتر الذكية
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            child: Column(
              children: [
                AppSearchField(
                  controller: _searchCtrl,
                  hintText: 'بحث بالمحل أو رقم الفاتورة أو اسم المندوب...',
                  isCompact: true,
                  onChanged: (v) => setState(() => _query = v),
                  onClear: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      AppFilterChip(
                        label: 'كل الأنواع',
                        selected: _typeFilter == null,
                        onSelected: (_) => setState(() => _typeFilter = null),
                      ),
                      const SizedBox(width: 6),
                      AppFilterChip(
                        label: 'إكسسوارات',
                        icon: Icons.headphones_outlined,
                        selected: _typeFilter == InvoiceType.accessories,
                        onSelected: (_) => setState(
                          () => _typeFilter = InvoiceType.accessories,
                        ),
                      ),
                      const SizedBox(width: 6),
                      AppFilterChip(
                        label: 'جوالات',
                        icon: Icons.smartphone_rounded,
                        selected: _typeFilter == InvoiceType.phones,
                        onSelected: (_) =>
                            setState(() => _typeFilter = InvoiceType.phones),
                      ),
                      if (_tab != _AdminOrderTab.customerRequests) ...[
                        const SizedBox(width: 8),
                        AppFilterChip(
                          label: 'غير مدفوعة',
                          selected: _paymentFilter == PaymentStatus.unpaid,
                          onSelected: (s) => setState(
                            () => _paymentFilter =
                                s ? PaymentStatus.unpaid : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        AppFilterChip(
                          label: 'جزئية',
                          selected: _paymentFilter == PaymentStatus.partial,
                          onSelected: (s) => setState(
                            () => _paymentFilter =
                                s ? PaymentStatus.partial : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        AppFilterChip(
                          label: 'مدفوعة',
                          selected: _paymentFilter == PaymentStatus.paid,
                          onSelected: (s) => setState(
                            () =>
                                _paymentFilter = s ? PaymentStatus.paid : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Builder(
                          builder: (_) {
                            final dists =
                                ref.watch(distributorsProvider).valueOrNull ??
                                const <Profile>[];
                            final selectedName = _distributorFilter == null
                                ? null
                                : dists
                                    .where((d) => d.id == _distributorFilter)
                                    .firstOrNull
                                    ?.displayName;
                            return AppFilterChip(
                              label: selectedName == null
                                  ? 'كل المندوبين'
                                  : 'المندوب: $selectedName',
                              icon: Icons.person_outline_rounded,
                              selected: _distributorFilter != null,
                              onSelected: (_) async {
                                if (_distributorFilter != null) {
                                  setState(() => _distributorFilter = null);
                                  return;
                                }
                                final picked =
                                    await showModalBottomSheet<Profile>(
                                  context: context,
                                  isScrollControlled: true,
                                  builder: (_) => _SelectDistributorSheet(
                                    currentDistributorId: _distributorFilter,
                                  ),
                                );
                                if (picked != null && mounted) {
                                  setState(
                                    () => _distributorFilter = picked.id,
                                  );
                                }
                              },
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _tab == _AdminOrderTab.customerRequests
                ? _AdminCustomerRequestsList(
                    query: _query,
                    typeFilter: _typeFilter,
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      _refreshAll();
                      if (_tab == _AdminOrderTab.pending) {
                        await ref.read(pendingInvoicesProvider.future);
                      } else {
                        await ref.read(allInvoicesProvider.future);
                      }
                    },
                    child: async.when(
                      loading: () => const LoadingView(),
                      error: (e, _) => ErrorView(
                        message: describeError(e),
                        onRetry: _refreshAll,
                      ),
                      data: (rawInvoices) {
                        final q = _query.trim().toLowerCase();
                        final invoices = rawInvoices.where((inv) {
                          if (_typeFilter != null &&
                              inv.invoiceType != _typeFilter) {
                            return false;
                          }
                          if (_paymentFilter != null &&
                              inv.paymentStatus != _paymentFilter) {
                            return false;
                          }
                          if (_distributorFilter != null &&
                              inv.distributorId != _distributorFilter) {
                            return false;
                          }
                          if (q.isEmpty) return true;
                          return (inv.shopName ?? '')
                                  .toLowerCase()
                                  .contains(q) ||
                              inv.numberLabel.toLowerCase().contains(q) ||
                              (inv.distributorName ?? '')
                                  .toLowerCase()
                                  .contains(q) ||
                              (inv.notes ?? '').toLowerCase().contains(q);
                        }).toList();

                        final totalSum = invoices
                            .where((i) => !i.isCancelled)
                            .fold<double>(0, (s, i) => s + i.total);
                        final unpaidSum = invoices
                            .where((i) => !i.isCancelled)
                            .fold<double>(0, (s, i) => s + i.remainingAmount);

                        return Column(
                          children: [
                            // شريط ملخص KPI سريع وواضح للأدمن
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _ReviewKpiBox(
                                      label: 'العدد',
                                      value: '${invoices.length}',
                                      color: AppColors.info,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    flex: 2,
                                    child: _ReviewKpiBox(
                                      label: 'الإجمالي',
                                      value: Fmt.moneyInCurrency(
                                        totalSum,
                                        currency: defaultCurrency,
                                        usdSypRate: currentRate,
                                      ),
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    flex: 2,
                                    child: _ReviewKpiBox(
                                      label: 'المتبقي',
                                      value: Fmt.moneyInCurrency(
                                        unpaidSum,
                                        currency: defaultCurrency,
                                        usdSypRate: currentRate,
                                      ),
                                      color: unpaidSum > 0
                                          ? AppColors.danger
                                          : AppColors.success,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: invoices.isEmpty
                                  ? EmptyState(
                                      message: _tab == _AdminOrderTab.pending
                                          ? 'لا توجد فواتير مطابقة بانتظار المراجعة'
                                          : 'لا توجد فواتير مطابقة للتصفية',
                                      icon: Icons.receipt_long_outlined,
                                    )
                                  : ListView.separated(
                                      keyboardDismissBehavior:
                                          ScrollViewKeyboardDismissBehavior
                                              .onDrag,
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        4,
                                        16,
                                        90,
                                      ),
                                      itemCount: invoices.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 8),
                                      itemBuilder: (context, i) {
                                        final inv = invoices[i];
                                        if (_tab == _AdminOrderTab.pending) {
                                          return _AdminReviewInvoiceCard(
                                            invoice: inv,
                                            currentRate: currentRate,
                                            onQuickReview: () =>
                                                _quickReview(inv),
                                            onPreview: () =>
                                                showInvoicePreviewDialog(
                                              context,
                                              ref,
                                              inv,
                                            ),
                                            onMerge: () async {
                                              final ok =
                                                  await showMergeInvoiceSheet(
                                                context,
                                                ref,
                                                baseInvoice: inv,
                                              );
                                              if (ok) _refreshAll();
                                            },
                                            onOpenDetail: () async {
                                              await context
                                                  .push('/invoice/${inv.id}');
                                              _refreshAll();
                                            },
                                          );
                                        }
                                        return InvoiceTile(
                                          invoice: inv,
                                          showDistributor: true,
                                          onPreview: () =>
                                              showInvoicePreviewDialog(
                                            context,
                                            ref,
                                            inv,
                                          ),
                                          onTap: () async {
                                            await context
                                                .push('/invoice/${inv.id}');
                                            _refreshAll();
                                          },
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
    );
  }
}

class _ReviewKpiBox extends StatelessWidget {
  const _ReviewKpiBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: AppRadius.borderSm,
        border: Border.all(color: AppColors.ofBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ofMuted(context),
            ),
          ),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: AppTypography.tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة مراجعة واضحة للأدمن تعرض كامل المعلومات المالية والملاحظات مع أزرار فورية.
class _AdminReviewInvoiceCard extends StatelessWidget {
  const _AdminReviewInvoiceCard({
    required this.invoice,
    required this.currentRate,
    required this.onQuickReview,
    required this.onPreview,
    required this.onMerge,
    required this.onOpenDetail,
  });

  final Invoice invoice;
  final double? currentRate;
  final VoidCallback onQuickReview;
  final VoidCallback onPreview;
  final VoidCallback onMerge;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final effectiveRate = invoice.effectiveRate(currentRate);
    String fmt(num v) => Fmt.moneyInCurrency(
          v,
          currency: invoice.currency,
          usdSypRate: effectiveRate,
        );
    final statusCol = AppColors.invoiceStatus(invoice.status.db);

    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: onOpenDetail,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الترويسة: المحل + رقم الفاتورة + النوع + الحالة
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: statusCol.withValues(alpha: 0.12),
                  borderRadius: AppRadius.borderSm,
                ),
                child: Icon(
                  invoice.isPhonesInvoice
                      ? Icons.smartphone_rounded
                      : Icons.receipt_long_rounded,
                  color: statusCol,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invoice.shopName ?? 'محل غير معروف',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${invoice.numberLabel} · ${Fmt.since(invoice.createdAt)}${invoice.distributorName != null ? ' · ${invoice.distributorName}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusChip(
                    label: invoice.status.label,
                    color: statusCol,
                    compact: true,
                  ),
                  const SizedBox(height: 4),
                  StatusChip(
                    label: invoice.invoiceType.label,
                    color:
                        invoice.isPhonesInvoice ? AppColors.sky : AppColors.teal,
                    compact: true,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),

          // صندوق المجاميع الواضح (الإجمالي / المدفوع / المتبقي)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.ofSurfaceSubtle(context),
              borderRadius: AppRadius.borderSm,
              border: Border.all(color: AppColors.ofBorder(context)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _MiniAmountCol(
                    label: 'الإجمالي',
                    value: fmt(invoice.total),
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                Container(
                  width: 1,
                  height: 26,
                  color: AppColors.ofBorder(context),
                ),
                Expanded(
                  child: _MiniAmountCol(
                    label: 'المدفوع',
                    value: fmt(invoice.paidAmount),
                    color: AppColors.ofSuccess(context),
                  ),
                ),
                Container(
                  width: 1,
                  height: 26,
                  color: AppColors.ofBorder(context),
                ),
                Expanded(
                  child: _MiniAmountCol(
                    label: 'المتبقي',
                    value: fmt(invoice.remainingAmount),
                    color: invoice.remainingAmount > 0
                        ? AppColors.ofDanger(context)
                        : AppColors.ofMuted(context),
                  ),
                ),
              ],
            ),
          ),

          if ((invoice.adminNote ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.ofPrimarySoft(context),
                borderRadius: AppRadius.borderXs,
                border: Border.all(color: AppColors.ofPrimaryBorder(context)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'ملاحظة للإدارة: ${invoice.adminNote!.trim()}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofPrimaryText(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if ((invoice.notes ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'ملاحظة: ${invoice.notes!.trim()}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.ofTextSecondary(context),
              ),
            ),
          ],

          const SizedBox(height: 10),
          // أزرار المراجعة السريعة المباشرة
          Row(
            children: [
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    onQuickReview();
                  },
                  icon: const Icon(Icons.verified_outlined, size: 17),
                  label: const Text('اعتماد المراجعة'),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.outlined(
                tooltip: 'معاينة الفاتورة',
                onPressed: onPreview,
                icon: const Icon(Icons.preview_outlined, size: 19),
              ),
              const SizedBox(width: 4),
              IconButton.outlined(
                tooltip: 'دمج مع فاتورة أخرى لنفس المحل',
                onPressed: onMerge,
                icon: const Icon(Icons.call_merge_rounded, size: 19),
              ),
              const SizedBox(width: 4),
              IconButton.outlined(
                tooltip: 'فتح التفاصيل',
                onPressed: onOpenDetail,
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniAmountCol extends StatelessWidget {
  const _MiniAmountCol({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: AppColors.ofMuted(context),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: AppTypography.tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminCustomerRequestsList extends ConsumerWidget {
  const _AdminCustomerRequestsList({
    required this.query,
    this.typeFilter,
  });

  final String query;
  final InvoiceType? typeFilter;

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
        data: (rawRequests) {
          final q = query.trim().toLowerCase();
          final requests = rawRequests.where((r) {
            if (typeFilter != null && r.invoiceType != typeFilter) {
              return false;
            }
            if (q.isEmpty) return true;
            return (r.shopName ?? '').toLowerCase().contains(q) ||
                (r.customerName ?? '').toLowerCase().contains(q) ||
                (r.notes ?? '').toLowerCase().contains(q);
          }).toList();

          if (requests.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: const [
                EmptyState(
                  message: 'لا توجد طلبات فواتير مطابقة من العملاء',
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
          widget.req.isPhonesRequest
              ? 'تم اعتماد طلب الجوالات وإنشاء فاتورة جوالات منفصلة بنجاح'
              : 'تم اعتماد الطلب وإنشاء الفاتورة من المخزن العام',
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
      message:
          'هل تريد رفض طلب الفاتورة من ${widget.req.shopName ?? 'العميل'}؟',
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
                label: req.invoiceType.label,
                color: req.isPhonesRequest ? AppColors.sky : AppColors.teal,
                icon: req.isPhonesRequest
                    ? Icons.smartphone_rounded
                    : Icons.headphones_outlined,
                compact: true,
              ),
              const SizedBox(width: 5),
              StatusChip(label: req.status.label, color: color, compact: true),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              StatusChip(
                label: isDirectToAdmin ? 'مباشر للإدارة' : 'للمندوب',
                color: isDirectToAdmin ? AppColors.primary : AppColors.info,
                compact: true,
              ),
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
                if (!req.isPhonesRequest) ...[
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
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _approveFromCentral,
                icon: Icon(
                  req.isPhonesRequest
                      ? Icons.smartphone_rounded
                      : Icons.check_circle_outline,
                  size: 17,
                ),
                label: Text(
                  req.isPhonesRequest
                      ? 'اعتماد فاتورة الجوالات'
                      : 'اعتماد من المخزن العام',
                ),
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
    this.count = 0,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? AppColors.ofTextPrimary(context)
                      : AppColors.ofTextSecondary(context),
                ),
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 4),
              AppBadge(
                count: count,
                color: selected ? AppColors.primary : AppColors.coral,
              ),
            ],
          ],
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
