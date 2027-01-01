import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../data/services/invoice_pdf_service.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../tracking/order_tracking_widgets.dart';
import 'invoice_merge_sheet.dart';
import 'invoice_preview_dialog.dart';
import 'print_flow.dart';

/// تفاصيل الفاتورة + كل الإجراءات الممكنة حسب الحالة والدور.
class InvoiceDetailPage extends ConsumerWidget {
  const InvoiceDetailPage({super.key, required this.invoiceId});

  final String invoiceId;

  void _refresh(WidgetRef ref, [Invoice? invoice]) {
    ref.invalidate(invoiceDetailProvider(invoiceId));
    ref.invalidate(pendingInvoicesProvider);
    ref.invalidate(allInvoicesProvider);
    ref.invalidate(myInvoicesProvider);
    ref.invalidate(dashboardStatsProvider);
    ref.invalidate(stockMovementsProvider);
    ref.invalidate(myContextProvider);
    if (invoice != null) {
      if (invoice.shopId.isNotEmpty) {
        ref.invalidate(shopAccountProvider(invoice.shopId));
        ref.invalidate(shopInvoicesProvider(invoice.shopId));
      }
      if (invoice.vehicleId != null) {
        ref.invalidate(vehicleStockProvider(invoice.vehicleId!));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(currentProfileProvider)?.isAdmin ?? false;
    final async = ref.watch(invoiceDetailProvider(invoiceId));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            async.valueOrNull == null
                ? 'فاتورة'
                : 'فاتورة ${async.valueOrNull!.numberLabel}',
          ),
          actions: [
            if (isAdmin && async.valueOrNull != null)
              PopupMenuButton<String>(
                tooltip: 'سحب الفاتورة A4',
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onSelected: (value) async {
                  final inv = async.valueOrNull!;
                  await _exportA4(
                    context,
                    ref,
                    inv,
                    share: value == 'share_a4',
                  );
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'print_a4',
                    child: Row(
                      children: [
                        Icon(Icons.print_outlined, size: 18),
                        SizedBox(width: 8),
                        Text('طباعة الفاتورة A4'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'share_a4',
                    child: Row(
                      children: [
                        Icon(Icons.picture_as_pdf_outlined, size: 18),
                        SizedBox(width: 8),
                        Text('حفظ / مشاركة PDF (A4)'),
                      ],
                    ),
                  ),
                ],
              ),
            if (async.valueOrNull != null)
              IconButton(
                tooltip: 'معاينة شكل الطباعة',
                onPressed: () =>
                    showInvoicePreviewDialog(context, ref, async.valueOrNull!),
                icon: const Icon(Icons.preview_outlined),
              ),
            IconButton(
              tooltip: 'تحديث',
              onPressed: () => _refresh(ref),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: async.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(invoiceDetailProvider(invoiceId)),
          ),
          data: (invoice) {
            if (invoice == null) {
              return const EmptyState(
                message: 'الفاتورة غير موجودة',
                icon: Icons.receipt_long_outlined,
              );
            }
            return _Body(
              invoice: invoice,
              isAdmin: isAdmin,
              onChanged: () => _refresh(ref, invoice),
            );
          },
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.invoice,
    required this.isAdmin,
    required this.onChanged,
  });

  final Invoice invoice;
  final bool isAdmin;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = invoice.items;
    final subtotal = invoice.subtotal;
    final remaining = (invoice.total - invoice.paidAmount).clamp(
      0,
      invoice.total,
    );
    final currentRate = ref.watch(usdSypRateProvider).valueOrNull;
    final effectiveRate = invoice.effectiveRate(currentRate);
    final useSyp =
        invoice.currency.isSyp && effectiveRate != null && effectiveRate > 0;
    final activeCurrency = useSyp ? AppCurrency.syp : AppCurrency.usd;
    String fmtMoney(num value) => Fmt.moneyInCurrency(
      value,
      currency: activeCurrency,
      usdSypRate: effectiveRate,
    );
    final canSwitchCurrency = invoice.canEditFor(isAdmin: isAdmin);

    return Column(
      children: [
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _StatusHeader(
                invoice: invoice,
                formattedTotal: fmtMoney(invoice.total),
              ),
              if (isAdmin && invoice.status.needsReview) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.ofPrimarySoft(context),
                    borderRadius: AppRadius.borderMd,
                    border: Border.all(
                      color: AppColors.ofPrimaryBorder(context),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.rate_review_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'بانتظار مراجعة الإدارة',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ofPrimaryText(context),
                              ),
                            ),
                            Text(
                              'راجع الأصناف والمبالغ أدناه ثم اضغط «مراجعة واعتماد».',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.ofTextSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              AppCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OrderTrackingMiniBar(stage: invoice.trackingStage),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => showUpdateTrackingStageSheet(
                              context,
                              ref,
                              currentStage: invoice.trackingStage,
                              invoiceId: invoice.id,
                              titleLabel: 'فاتورة ${invoice.numberLabel}',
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
                                queryParameters: {'invoiceId': invoice.id},
                              ).toString();
                              context.push(uri);
                            },
                            icon: const Icon(Icons.track_changes_rounded, size: 16),
                            label: const Text('شاشة التتبع'),
                          ),
                        ),
                      ],
                    ),
                    if (isAdmin && invoice.shopId.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      TextButton.icon(
                        onPressed: () async {
                          try {
                            final users =
                                await ref.read(usersProvider.future);
                            final customer = users
                                .where(
                                  (u) =>
                                      u.isCustomer &&
                                      u.shopId == invoice.shopId,
                                )
                                .firstOrNull;
                            if (!context.mounted) return;
                            if (customer == null) {
                              AppFeedback.info(
                                context,
                                'لا يوجد حساب عميل مرتبط بهذا المحل لفتح الشات',
                              );
                              return;
                            }
                            final conv = await ref
                                .read(chatRepositoryProvider)
                                .getOrCreateConversation(customer.id);
                            if (context.mounted) {
                              context.push(
                                '/chat/${conv.id}?attachInvoiceId=${invoice.id}',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) AppFeedback.fromError(context, e);
                          }
                        },
                        icon: const Icon(
                          Icons.send_to_mobile_rounded,
                          size: 16,
                        ),
                        label: const Text('تحديد وإرسال الفاتورة في شات العميل'),
                      ),
                    ],
                  ],
                ),
              ),
              if (invoice.isCancelled) ...[
                const SizedBox(height: 12),
                _CancelledReturnBanner(invoice: invoice),
              ],
              const SizedBox(height: 16),
              const SectionTitle('البيانات', icon: Icons.info_outline),
              UnifiedList(
                children: [
                  InfoRow(
                    label: 'المحل',
                    value: invoice.shopName ?? '—',
                    icon: Icons.storefront_outlined,
                    trailing: invoice.shopId.isEmpty
                        ? null
                        : IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                context.push('/shop/${invoice.shopId}'),
                            icon: const Icon(Icons.chevron_left, size: 18),
                          ),
                  ),
                  if (invoice.distributorName != null)
                    InfoRow(
                      label: 'المندوب',
                      value: invoice.distributorName!,
                      icon: Icons.person_outline,
                    ),
                  InfoRow(
                    label: 'الرحلة',
                    value: invoice.routeName ?? '—',
                    icon: Icons.route_outlined,
                  ),
                  InfoRow(
                    label: 'التاريخ',
                    value: Fmt.dateTime(invoice.createdAt),
                    icon: Icons.schedule_outlined,
                  ),
                  InfoRow(
                    label: 'العملة',
                    value: invoice.currency.isSyp
                        ? 'ليرة سورية (ل.س)'
                        : 'دولار أمريكي (\$)',
                    icon: Icons.currency_exchange_outlined,
                    trailing: canSwitchCurrency
                        ? SegmentedButton<AppCurrency>(
                            showSelectedIcon: false,
                            style: SegmentedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              textStyle: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            segments: const [
                              ButtonSegment(
                                value: AppCurrency.usd,
                                label: Text('دولار'),
                              ),
                              ButtonSegment(
                                value: AppCurrency.syp,
                                label: Text('سوري'),
                              ),
                            ],
                            selected: {invoice.currency},
                            onSelectionChanged: (sel) async {
                              final next = sel.first;
                              if (next == invoice.currency) return;
                              try {
                                await ref
                                    .read(salesRepositoryProvider)
                                    .setInvoiceCurrency(
                                      invoiceId: invoice.id,
                                      currency: next,
                                      exchangeRate: currentRate,
                                    );
                                if (context.mounted) {
                                  AppFeedback.success(
                                    context,
                                    'تم تعيين عملة الفاتورة إلى ${next.label}',
                                  );
                                }
                                onChanged();
                              } catch (e) {
                                if (context.mounted) {
                                  AppFeedback.fromError(context, e);
                                }
                              }
                            },
                          )
                        : null,
                  ),
                  if (invoice.printCount > 0)
                    InfoRow(
                      label: 'عدد الطبعات',
                      value: '${invoice.printCount}',
                      icon: Icons.print_outlined,
                    ),
                ],
              ),
              const SizedBox(height: 18),
              SectionTitle(
                'الأصناف (${items.length})',
                icon: Icons.inventory_2_outlined,
              ),
              if (items.isEmpty)
                const EmptyState(
                  message: 'لا توجد أصناف',
                  icon: Icons.inventory_2_outlined,
                )
              else
                UnifiedList(
                  children: [
                    for (final item in items)
                      _ItemRow(
                        item: item,
                        currency: activeCurrency,
                        usdSypRate: effectiveRate,
                      ),
                  ],
                ),
              const SizedBox(height: 18),
              const SectionTitle('المجاميع', icon: Icons.calculate_outlined),
              UnifiedList(
                children: [
                  InfoRow(
                    label: 'المجموع الفرعي',
                    value: fmtMoney(subtotal),
                  ),
                  InfoRow(
                    label: 'الخصم',
                    value: fmtMoney(invoice.discount),
                    valueColor: AppColors.warning,
                  ),
                  InfoRow(
                    label: 'الإجمالي',
                    value: fmtMoney(invoice.total),
                    valueColor: AppColors.primaryDark,
                  ),
                  if (!useSyp && (effectiveRate ?? 0) > 0)
                    InfoRow(
                      label: 'الإجمالي بالليرة السورية',
                      value: Fmt.moneySyp(
                        invoice.total,
                        effectiveRate,
                      ),
                      valueColor: AppColors.ofSuccess(context),
                    ),
                  if (useSyp)
                    InfoRow(
                      label: 'المعادل بالدولار',
                      value: Fmt.moneyWithCurrency(invoice.total),
                      valueColor: AppColors.ofTextSecondary(context),
                    ),
                  InfoRow(
                    label: 'المدفوع',
                    value: fmtMoney(invoice.paidAmount),
                    valueColor: AppColors.success,
                  ),
                  InfoRow(
                    label: invoice.isCancelled ? 'المتبقي (ملغى)' : 'المتبقي',
                    value: invoice.isCancelled
                        ? fmtMoney(0)
                        : fmtMoney(remaining),
                    valueColor: invoice.isCancelled
                        ? AppColors.muted
                        : (remaining > 0
                              ? AppColors.danger
                              : AppColors.success),
                  ),
                ],
              ),
              if ((invoice.notes ?? '').isNotEmpty ||
                  ((isAdmin ||
                          (ref.watch(currentProfileProvider)?.isDistributor ??
                              false)) &&
                      (invoice.adminNote ?? '').isNotEmpty) ||
                  (invoice.reviewNote ?? '').isNotEmpty ||
                  (invoice.lastPrintError ?? '').isNotEmpty) ...[
                const SizedBox(height: 18),
                const SectionTitle('ملاحظات', icon: Icons.notes_outlined),
                UnifiedList(
                  children: [
                    if ((invoice.notes ?? '').isNotEmpty)
                      InfoRow(label: 'ملاحظة', value: invoice.notes!),
                    if ((isAdmin ||
                            (ref.watch(currentProfileProvider)?.isDistributor ??
                                false)) &&
                        (invoice.adminNote ?? '').isNotEmpty)
                      InfoRow(
                        label: 'ملاحظة للإدارة (خاصة)',
                        value: invoice.adminNote!,
                        valueColor: AppColors.primary,
                      ),
                    if ((invoice.reviewNote ?? '').isNotEmpty)
                      InfoRow(
                        label: 'ملاحظة المراجعة',
                        value: invoice.reviewNote!,
                        valueColor: AppColors.info,
                      ),
                    if ((invoice.lastPrintError ?? '').isNotEmpty)
                      InfoRow(
                        label: 'آخر خطأ طباعة',
                        value: invoice.lastPrintError!,
                        valueColor: AppColors.danger,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        _ActionBar(invoice: invoice, isAdmin: isAdmin, onChanged: onChanged),
      ],
    );
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({
    required this.invoice,
    required this.formattedTotal,
  });

  final Invoice invoice;
  final String formattedTotal;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: AppColors.ofBorder(context), width: 1),
        boxShadow: AppShadows.subtle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  'assets/images/logo.png',
                  width: 24,
                  height: 24,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                invoice.numberLabel,
                style: TextStyle(
                  color: AppColors.ofTextPrimary(context),
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '·  ${Fmt.dateTime(invoice.approvedAt ?? invoice.createdAt)}',
                style: TextStyle(
                  color: AppColors.ofTextSecondary(context),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              StatusChip(
                label: invoice.status.label,
                color: AppColors.invoiceStatus(invoice.status.db),
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formattedTotal,
            style: TextStyle(
              color: AppColors.ofTextPrimary(context),
              fontSize: 20,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              StatusChip(
                label: invoice.paymentStatus.label,
                color: AppColors.paymentStatus(invoice.paymentStatus.db),
                icon: Icons.payments_outlined,
                compact: true,
              ),
              StatusChip(
                label: invoice.isPhonesInvoice
                    ? 'فاتورة جوالات'
                    : 'فاتورة إكسسوارات',
                color: invoice.isPhonesInvoice ? AppColors.sky : AppColors.teal,
                icon: invoice.isPhonesInvoice
                    ? Icons.smartphone_rounded
                    : Icons.headphones_outlined,
                compact: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.currency,
    this.usdSypRate,
  });

  final InvoiceItem item;
  final AppCurrency currency;
  final double? usdSypRate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                    ),
                    if (item.sku != null && item.sku!.trim().isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ofSurfaceSubtle(context),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.ofBorder(context),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          item.sku!.trim(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ofTextSecondary(context),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${Fmt.qty(item.quantity)} × ${Fmt.moneyNumberInCurrency(item.unitPrice, currency: currency, usdSypRate: usdSypRate)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.ofMuted(context),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Text(
            Fmt.moneyInCurrency(
              item.lineTotal,
              currency: currency,
              usdSypRate: usdSypRate,
            ),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.ofTextPrimary(context),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBar extends ConsumerWidget {
  const _ActionBar({
    required this.invoice,
    required this.isAdmin,
    required this.onChanged,
  });

  final Invoice invoice;
  final bool isAdmin;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final canEdit =
        !invoice.isPhonesInvoice && invoice.canEditFor(isAdmin: isAdmin);
    final canApprove = invoice.canApprove;
    final canPrint = invoice.canPrint;
    final canSend =
        invoice.status == InvoiceStatus.approved ||
        invoice.status == InvoiceStatus.printed;
    final canReview = isAdmin && invoice.status.needsReview;
    final canCancelApproved = isAdmin ||
        (profile?.hasPermission(
              DistributorPermission.canCancelApprovedInvoices,
            ) ??
            false);
    final canCancel =
        !invoice.status.isCancelled && (canCancelApproved || invoice.isDraft);
    final canMerge = !invoice.status.isCancelled &&
        invoice.status != InvoiceStatus.partiallyReturned &&
        (isAdmin ||
            (profile?.hasPermission(DistributorPermission.canMergeInvoices) ??
                false));
    final showReturnButton =
        canCancelApproved && !invoice.status.isCancelled && !invoice.isDraft;

    final primary = _primaryAction(
      context,
      ref,
      canApprove: canApprove,
      canPrint: canPrint,
      canReview: canReview,
    );

    final showPreview = canPrint || isAdmin;

    if (primary == null &&
        !canEdit &&
        !canSend &&
        !canCancel &&
        !canMerge &&
        !showPreview) {
      return const SizedBox.shrink();
    }

    return Container(
      key: const Key('invoice-detail-action-bar'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        border: Border(top: BorderSide(color: AppColors.ofBorder(context))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (canEdit) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await context.push('/invoice/${invoice.id}/edit');
                    onChanged();
                  },
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('تعديل'),
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (isAdmin) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _exportA4(
                    context,
                    ref,
                    invoice,
                    share: false,
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                  label: const Text('سحب A4'),
                ),
              ),
              const SizedBox(width: 6),
            ] else if (showPreview) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      showInvoicePreviewDialog(context, ref, invoice),
                  icon: const Icon(Icons.preview_outlined, size: 17),
                  label: const Text('معاينة قبل الطباعة'),
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (primary != null) Expanded(flex: 2, child: primary),
            if (primary == null && showReturnButton) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _cancel(context, ref),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ofDanger(context),
                    side: BorderSide(
                      color: AppColors.ofDanger(
                        context,
                      ).withValues(alpha: 0.45),
                    ),
                  ),
                  icon: const Icon(Icons.assignment_return_outlined, size: 17),
                  label: const Text('إلغاء (مرتجع)'),
                ),
              ),
            ],
            if (canSend ||
                canCancel ||
                canMerge ||
                (canPrint && canReview) ||
                isAdmin) ...[
              const SizedBox(width: 4),
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert,
                  color: AppColors.ofTextPrimary(context),
                ),
                onSelected: (value) async {
                  if (value == 'preview') {
                    await showInvoicePreviewDialog(context, ref, invoice);
                  } else if (value == 'merge') {
                    final merged = await showMergeInvoiceSheet(
                      context,
                      ref,
                      baseInvoice: invoice,
                    );
                    if (merged) onChanged();
                  } else if (value == 'print_a4') {
                    await _exportA4(context, ref, invoice, share: false);
                  } else if (value == 'share_a4') {
                    await _exportA4(context, ref, invoice, share: true);
                  } else if (value == 'print') {
                    await _print(context, ref);
                  } else if (value == 'send') {
                    await _sendToAdmin(context, ref);
                  } else if (value == 'cancel') {
                    await _cancel(context, ref);
                  }
                },
                itemBuilder: (context) => [
                  if (isAdmin) ...[
                    PopupMenuItem(
                      value: 'print_a4',
                      child: Row(
                        children: [
                          Icon(
                            Icons.print_outlined,
                            size: 18,
                            color: AppColors.ofTextPrimary(context),
                          ),
                          const SizedBox(width: 8),
                          const Text('طباعة الفاتورة A4'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'share_a4',
                      child: Row(
                        children: [
                          Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 18,
                            color: AppColors.ofTextPrimary(context),
                          ),
                          const SizedBox(width: 8),
                          const Text('حفظ / مشاركة PDF (A4)'),
                        ],
                      ),
                    ),
                  ],
                  if (!showPreview || isAdmin)
                    PopupMenuItem(
                      value: 'preview',
                      child: Row(
                        children: [
                          Icon(
                            Icons.visibility_outlined,
                            size: 18,
                            color: AppColors.ofTextPrimary(context),
                          ),
                          const SizedBox(width: 8),
                          const Text('معاينة الفاتورة الحرارية'),
                        ],
                      ),
                    ),
                  if (canPrint && canReview)
                    PopupMenuItem(
                      value: 'print',
                      child: Row(
                        children: [
                          Icon(
                            Icons.print_outlined,
                            size: 18,
                            color: AppColors.ofTextPrimary(context),
                          ),
                          SizedBox(width: 8),
                          Text('طباعة الفاتورة'),
                        ],
                      ),
                    ),
                  if (canMerge)
                    const PopupMenuItem(
                      value: 'merge',
                      child: Row(
                        children: [
                          Icon(
                            Icons.call_merge_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 8),
                          Text('دمج مع فاتورة أخرى لنفس المحل'),
                        ],
                      ),
                    ),
                  if (canSend)
                    const PopupMenuItem(
                      value: 'send',
                      child: Text('إرسال للإدارة'),
                    ),
                  if (canCancel)
                    PopupMenuItem(
                      value: 'cancel',
                      child: Row(
                        children: [
                          Icon(
                            Icons.assignment_return_outlined,
                            size: 18,
                            color: AppColors.ofDanger(context),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            invoice.isDraft
                                ? 'إلغاء المسودة'
                                : 'إلغاء الفاتورة (مرتجع)',
                            style: TextStyle(
                              color: AppColors.ofDanger(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget? _primaryAction(
    BuildContext context,
    WidgetRef ref, {
    required bool canApprove,
    required bool canPrint,
    required bool canReview,
  }) {
    if (canReview) {
      return FilledButton.icon(
        onPressed: () => _review(context, ref),
        icon: const Icon(Icons.task_alt, size: 19),
        label: const Text('مراجعة واعتماد'),
      );
    }
    if (canApprove) {
      return FilledButton.icon(
        onPressed: () => _approve(context, ref),
        icon: const Icon(Icons.check_circle_outline, size: 19),
        label: const Text('اعتماد'),
      );
    }
    if (canPrint) {
      final isReprint = invoice.printCount > 0;
      return FilledButton.icon(
        onPressed: () => _print(context, ref),
        icon: const Icon(Icons.print_outlined, size: 19),
        label: Text(isReprint ? 'إعادة طباعة' : 'طباعة الفاتورة'),
      );
    }
    return null;
  }

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'اعتماد الفاتورة',
      message: 'سيتم خصم الكميات من مخزون السيارة واعتماد الفاتورة.',
      confirmLabel: 'اعتماد',
    );
    if (!ok) return;
    try {
      final result = await ref
          .read(salesRepositoryProvider)
          .approveInvoice(invoice.id);
      final number = result['invoice_number'];
      if (context.mounted) {
        AppFeedback.success(
          context,
          'تم اعتماد الفاتورة${number == null ? '' : ' #$number'}',
        );
      }
      onChanged();
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _print(BuildContext context, WidgetRef ref) async {
    await printInvoiceWithFeedback(context, ref, invoice);
    onChanged();
  }

  Future<void> _sendToAdmin(BuildContext context, WidgetRef ref) async {
    try {
      await ref
          .read(salesRepositoryProvider)
          .markInvoiceSentToAdmin(invoice.id);
      if (context.mounted) AppFeedback.success(context, 'تم إرسال الفاتورة');
      onChanged();
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final result = await _showCancelReturnDialog(context, invoice);
    if (result == null) return;
    try {
      final res = await ref
          .read(salesRepositoryProvider)
          .cancelInvoice(invoice.id, reason: result.isEmpty ? null : result);
      if (context.mounted) {
        if (invoice.isDraft) {
          AppFeedback.success(context, 'تم إلغاء المسودة');
        } else {
          final qty = (res['returned_qty'] as num?)?.toInt() ?? 0;
          final debt = (res['cancelled_debt'] as num?)?.toDouble() ?? 0;
          final parts = <String>[
            'تم إلغاء الفاتورة (مرتجع)',
            if (qty > 0) 'أُرجعت $qty قطعة لمخزون السيارة',
            if (debt > 0) 'أُلغي دين ${Fmt.moneyWithCurrency(debt)}',
          ];
          AppFeedback.success(context, parts.join(' · '));
        }
      }
      onChanged();
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _review(BuildContext context, WidgetRef ref) async {
    final note = await promptText(
      context,
      title: 'مراجعة الفاتورة',
      hint: 'ملاحظة المراجعة (اختياري)',
      confirmLabel: 'تأكيد المراجعة',
    );
    if (note == null) return;
    try {
      await ref
          .read(salesRepositoryProvider)
          .reviewInvoice(invoice.id, note: note.isEmpty ? null : note);
      if (context.mounted) AppFeedback.success(context, 'تمت مراجعة الفاتورة');
      onChanged();
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _CancelledReturnBanner extends StatelessWidget {
  const _CancelledReturnBanner({required this.invoice});

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    final reason = (invoice.cancelReason ?? '').trim();
    final wasApproved = invoice.approvedAt != null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.dangerBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.assignment_return_outlined,
                color: AppColors.danger,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                wasApproved ? 'فاتورة ملغاة (مرتجع)' : 'مسودة ملغاة',
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
          if (wasApproved) ...[
            const SizedBox(height: 6),
            const Text(
              'تم إرجاع الكميات إلى مخزون السيارة وإلغاء الدين المترتب على المحل.',
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (invoice.cancelledAt != null) ...[
            const SizedBox(height: 4),
            Text(
              'تاريخ الإلغاء: ${Fmt.dateTime(invoice.cancelledAt)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
            ),
          ],
          if ((invoice.cancelledByName ?? '').isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'بواسطة: ${invoice.cancelledByName}',
              style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
            ),
          ],
          if (reason.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'السبب: $reason',
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<String?> _showCancelReturnDialog(
  BuildContext context,
  Invoice invoice,
) async {
  final controller = TextEditingController();
  final isDraft = invoice.isDraft;
  final totalQty = invoice.items.fold<int>(0, (s, e) => s + e.quantity);
  final remaining = (invoice.total - invoice.paidAmount).clamp(
    0.0,
    invoice.total,
  );

  final res = await showDialog<String>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text(isDraft ? 'إلغاء المسودة' : 'إلغاء الفاتورة (مرتجع)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isDraft) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.dangerBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'سيتم تنفيذ الإجراءات التالية:',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: AppColors.danger,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '• إرجاع ${invoice.items.length} صنف ($totalQty قطعة) إلى مخزون ${invoice.vehicleName ?? 'السيارة'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        '• إلغاء الفاتورة بقيمة ${Fmt.moneyWithCurrency(invoice.total)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (remaining > 0)
                        Text(
                          '• إلغاء الدين المترتب: ${Fmt.moneyWithCurrency(remaining)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      if (invoice.paidAmount > 0)
                        Text(
                          '• إلغاء احتساب المدفوع: ${Fmt.moneyWithCurrency(invoice.paidAmount)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: controller,
                autofocus: isDraft,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: isDraft
                      ? 'سبب الإلغاء (اختياري)'
                      : 'سبب الإلغاء / المرتجع (اختياري)',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('تراجع'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              backgroundBuilder: AppTheme.flatButtonBackground,
            ),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(isDraft ? 'إلغاء المسودة' : 'تأكيد الإلغاء والمرتجع'),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  return res;
}

/// تصدير أو طباعة الفاتورة بصيغة A4 PDF مع جلب الأصناف وسعر الصرف تلقائياً.
Future<void> _exportA4(
  BuildContext context,
  WidgetRef ref,
  Invoice invoice, {
  required bool share,
}) async {
  try {
    Invoice full = invoice;
    if (full.items.isEmpty && full.id.isNotEmpty) {
      final fetched = await ref
          .read(salesRepositoryProvider)
          .getInvoice(full.id);
      if (fetched != null) full = fetched;
    }

    double? rate = ref.read(usdSypRateProvider).valueOrNull;
    if (rate == null) {
      try {
        rate = await ref.read(usdSypRateProvider.future);
      } catch (_) {
        rate = null;
      }
    }

    if (share) {
      await InvoicePdfService.shareInvoicePdf(full, usdSypRate: rate);
    } else {
      await InvoicePdfService.printInvoice(full, usdSypRate: rate);
    }
  } catch (e) {
    if (context.mounted) AppFeedback.fromError(context, e);
  }
}
