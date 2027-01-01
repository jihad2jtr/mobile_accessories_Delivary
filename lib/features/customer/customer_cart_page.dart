import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../data/models/sales_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/currency_controller.dart';
import '../../state/data_providers.dart';
import '../shell/app_shell.dart';
import 'design/customer_design_system.dart';
import 'state/customer_cart_provider.dart';
import 'widgets/customer_product_detail_sheet.dart';

/// صفحة سلة التسوق للعميل بتصميم متجر إلكتروني احترافي:
/// استعراض المنتجات، تعديل الكميات، الحذف، الملاحظات، ملخص السعر، وإتمام الطلب.
class CustomerCartPage extends ConsumerStatefulWidget {
  const CustomerCartPage({super.key});

  @override
  ConsumerState<CustomerCartPage> createState() => _CustomerCartPageState();
}

class _CustomerCartPageState extends ConsumerState<CustomerCartPage> {
  final TextEditingController _notesCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(customerLineContextProvider);
    await ref.read(customerLineContextProvider.future);
  }

  Future<void> _clearCart() async {
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'تفريغ السلة',
      message: 'هل تريد إزالة جميع المنتجات من سلة التسوق؟',
      confirmLabel: 'تفريغ السلة',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    ref.read(customerCartProvider.notifier).clear();
  }

  Future<void> _submitOrder(
    CustomerLineContext ctx,
    CustomerCartSummary summary,
  ) async {
    if (summary.isEmpty || _submitting) return;
    if (ref.read(currentProfileProvider)?.blockOrders == true) {
      AppFeedback.error(
        context,
        'تم حظرك من إرسال الطلبات، يرجى التواصل مع الإدارة',
      );
      return;
    }
    final orderControls = ref.read(orderControlsProvider).valueOrNull ??
        (allowPhoneOrders: true, allowAccessoryOrders: true);
    if (!orderControls.allowAccessoryOrders) {
      AppFeedback.error(
        context,
        'طلب الإكسسوارات متوقف مؤقتاً من الإدارة',
      );
      return;
    }
    final targetLabel = ctx.isLineActive ? 'الموزع' : 'الإدارة';

    final displayCurrency = ref.read(customerCurrencyProvider);
    final usdSypRate = ref.read(usdSypRateProvider).valueOrNull;
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'تأكيد إتمام الطلب',
      message:
          'سيتم إرسال طلبك (${summary.totalUnits} قطعة) بإجمالي ${Fmt.moneyInCurrency(summary.total, currency: displayCurrency, usdSypRate: usdSypRate)} إلى $targetLabel.',
      confirmLabel: 'تأكيد وإرسال',
    );
    if (!confirmed || !mounted) return;

    setState(() => _submitting = true);
    try {
      final items = summary.lines
          .map((e) => {'product_id': e.row.productId, 'quantity': e.quantity})
          .toList();
      final rawNotes = _notesCtrl.text.trim();
      final seriesNotes = summary.buildSeriesNotesSummary();
      final combinedNotes = [
        if (rawNotes.isNotEmpty) rawNotes,
        if (seriesNotes.isNotEmpty) seriesNotes,
      ].join('\n\n');
      final requestId = await ref.read(salesRepositoryProvider).requestInvoice(
            items: items,
            notes: combinedNotes.isEmpty ? null : combinedNotes,
          );
      if (!mounted) return;
      final submittedReq = InvoiceRequest(
        id: requestId,
        shopId: ctx.shop?.id ?? '',
        customerId: ctx.profile?.id ?? '',
        status: InvoiceRequestStatus.pending,
        lineId: ctx.line?.id,
        vehicleId: ctx.vehicle?.id,
        distributorId: ctx.distributor?.id,
        notes: combinedNotes.isEmpty ? null : combinedNotes,
        discountAmount: summary.orderLevelDiscount,
        discountSummary: summary.pricing.buildDiscountSummaryText(),
        createdAt: DateTime.now(),
        shopName: ctx.shop?.name ?? ctx.profile?.displayName,
        lineName: ctx.line?.name,
        customerName: ctx.profile?.displayName,
        items: [
          for (var i = 0; i < summary.lines.length; i++)
            InvoiceRequestItem(
              id: 'sub-$i-${summary.lines[i].row.productId}',
              requestId: requestId,
              productId: summary.lines[i].row.productId,
              productName: summary.lines[i].row.productName,
              quantity: summary.lines[i].quantity,
              unitPrice: summary.lines[i].unitPrice,
            ),
        ],
      );
      ref.read(recentSubmittedRequestProvider.notifier).set(submittedReq);
      ref.read(customerCartProvider.notifier).clear();
      _notesCtrl.clear();
      ref.invalidate(invoiceRequestsProvider);
      AppFeedback.success(
        context,
        'تم إرسال طلبك إلى $targetLabel بنجاح — يمكنك طباعة الفاتورة PDF',
      );
      context.go('/customer-requests');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctxAsync = ref.watch(customerLineContextProvider);
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final cart = ref.watch(customerCartProvider);
    final allProducts = cart.unlimitedIds.isNotEmpty
        ? ref.watch(activeProductsProvider).valueOrNull
        : null;
    final qtyOffers =
        ref.watch(activeProductQuantityOffersProvider).valueOrNull ?? const [];
    final invOffers =
        ref.watch(activeInvoiceThresholdOffersProvider).valueOrNull ?? const [];

    final ctxVal = ctxAsync.valueOrNull;
    final shopId = ctxVal?.shop?.id;
    final shopProdDiscounts = (shopId != null && shopId.isNotEmpty)
        ? (ref.watch(activeShopProductDiscountsProvider(shopId)).valueOrNull ??
            const <ShopProductDiscount>[])
        : const <ShopProductDiscount>[];

    final summary = ctxVal == null
        ? const CustomerCartSummary(
            lines: [],
            totalUnits: 0,
            subtotal: 0,
            total: 0,
          )
        : CustomerCartSummary.fromStock(
            cart,
            ctxVal.stock,
            allProducts: allProducts,
            quantityOffers: qtyOffers,
            invoiceOffers: invOffers,
            shop: ctxVal.shop,
            shopProductDiscounts: shopProdDiscounts,
          );

    return AppShell(
      titleWidget: CustomerStoreTitle(
        pageTitle: 'سلة التسوق',
        shopName: summary.isEmpty
            ? ctxVal?.shop?.name
            : '${summary.distinctCount} منتجات · ${summary.totalUnits} قطعة',
      ),
      actions: [
        if (!summary.isEmpty)
          IconButton(
            tooltip: 'تفريغ السلة',
            onPressed: _submitting ? null : _clearCart,
            icon: Icon(
              Icons.delete_sweep_outlined,
              color: CustomerColors.dangerColor(context),
            ),
          ),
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
        child: RefreshIndicator(
          color: CustomerColors.brandOrange,
          onRefresh: _refresh,
          child: ctxAsync.when(
            loading: () =>
                CustomerStateView.loading(message: 'جاري تحميل السلة...'),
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
            data: (ctx) {
              if (!ctx.hasShop) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: MediaQuery.sizeOf(context).height * 0.65,
                      child: CustomerStateView.empty(
                        icon: Icons.storefront_outlined,
                        title: 'الحساب غير مرتبط بمحل بعد',
                        subtitle:
                            'يرجى التواصل مع الإدارة لربط حسابك بالمحل قبل إتمام الطلبات.',
                      ),
                    ),
                  ],
                );
              }

              if (summary.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: MediaQuery.sizeOf(context).height * 0.68,
                      child: CustomerStateView.empty(
                        icon: Icons.shopping_cart_outlined,
                        title: 'سلة التسوق فارغة',
                        subtitle:
                            'لم تضف أي منتجات بعد. تصفح المتجر وأضف المنتجات التي تحتاجها.',
                        actionLabel: 'العودة للمتجر',
                        actionIcon: Icons.storefront_outlined,
                        onAction: () => context.go('/customer-home'),
                      ),
                    ),
                  ],
                );
              }

              final targetLabel = ctx.isLineActive
                  ? (ctx.distributor?.displayName ?? 'الموزع')
                  : 'الإدارة (المخزن الرئيسي)';

              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        // ترويسة عدد المنتجات
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'المنتجات المختارة',
                                      style: CustomerText.h2(context),
                                    ),
                                    CustomerStatusBadge(
                                      label: '${summary.distinctCount} أصناف',
                                      color: CustomerColors.navyMid,
                                      backgroundColor:
                                          CustomerColors.surfaceSubtle(context),
                                      compact: true,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton.icon(
                                onPressed: () => context.go('/customer-home'),
                                icon: const Icon(
                                  Icons.add_rounded,
                                  size: 16,
                                ),
                                label: const Text('إضافة المزيد'),
                              ),
                            ],
                          ),
                        ),

                        // بطاقات عناصر السلة
                        for (var i = 0; i < summary.lines.length; i++) ...[
                          _CartItemCard(
                            line: summary.lines[i],
                            onOpenDetails: () =>
                                CustomerProductDetailPage.open(
                              context,
                              summary.lines[i].row,
                              unlimited: summary.lines[i].isUnlimited,
                            ),
                            onIncrement: () {
                              final ok = ref
                                  .read(customerCartProvider.notifier)
                                  .increment(
                                    summary.lines[i].row,
                                    unlimited: summary.lines[i].isUnlimited,
                                  );
                              if (!ok && context.mounted) {
                                AppFeedback.info(
                                  context,
                                  'وصلت إلى الحد الأقصى المتاح للطلب حالياً',
                                );
                              }
                            },
                            onDecrement: () => ref
                                .read(customerCartProvider.notifier)
                                .decrement(summary.lines[i].row.productId),
                            onQuantityTap: () async {
                              final line = summary.lines[i];
                              final entered =
                                  await showCustomerQuantityInputDialog(
                                context,
                                productName: line.row.productName,
                                currentQuantity: line.quantity,
                                maxQuantity:
                                    line.isUnlimited ? null : line.row.quantity,
                              );
                              if (entered == null || !context.mounted) return;
                              final ok = ref
                                  .read(customerCartProvider.notifier)
                                  .setQuantity(
                                    line.row,
                                    entered,
                                    unlimited: line.isUnlimited,
                                  );
                              if (!ok && context.mounted) {
                                AppFeedback.info(
                                  context,
                                  'الكمية المطلوبة تتجاوز المتاح حالياً (${line.row.quantity})',
                                );
                              }
                            },
                            onDelete: () => ref
                                .read(customerCartProvider.notifier)
                                .remove(summary.lines[i].row.productId),
                          ),
                          if (i != summary.lines.length - 1)
                            const SizedBox(height: 10),
                        ],

                        const SizedBox(height: 14),

                        // ملاحظات الطلب
                        CustomerCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.edit_note_rounded,
                                    size: 19,
                                    color: CustomerColors.textSecondary(context),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'ملاحظات الطلب (اختياري)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: CustomerText.cardTitle(context),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _notesCtrl,
                                maxLines: 2,
                                minLines: 1,
                                textInputAction: TextInputAction.done,
                                style: TextStyle(
                                  fontFamily: CustomerText.fontFamily,
                                  fontSize: 13,
                                  color: CustomerColors.textPrimary(context),
                                ),
                                decoration: InputDecoration(
                                  hintText:
                                      'أضف أي تعليمات أو ملاحظات لـ$targetLabel...',
                                  filled: true,
                                  fillColor:
                                      CustomerColors.surfaceSubtle(context),
                                  border: OutlineInputBorder(
                                    borderRadius: CustomerRadius.borderSm,
                                    borderSide: BorderSide(
                                      color: CustomerColors.border(context),
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: CustomerRadius.borderSm,
                                    borderSide: BorderSide(
                                      color: CustomerColors.border(context),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: CustomerRadius.borderSm,
                                    borderSide: const BorderSide(
                                      color: CustomerColors.brandOrange,
                                      width: 1.3,
                                    ),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ملخص الطلب وزر الإتمام المثبت في الأسفل
                  Builder(
                    builder: (_) {
                      final controls =
                          ref.watch(orderControlsProvider).valueOrNull ??
                          (allowPhoneOrders: true, allowAccessoryOrders: true);
                      if (!controls.allowAccessoryOrders) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                          decoration: BoxDecoration(
                            color: CustomerColors.warningBg(context),
                            border: Border(
                              top: BorderSide(
                                color: CustomerColors.warningColor(context),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.pause_circle_outline_rounded,
                                color: CustomerColors.warningColor(context),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'طلب الإكسسوارات متوقف مؤقتاً من الإدارة — يرجى المحاولة لاحقاً.',
                                  style: TextStyle(
                                    fontFamily: CustomerText.fontFamily,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: CustomerColors.textPrimary(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      return _CartCheckoutPanel(
                        summary: summary,
                        targetLabel: targetLabel,
                        submitting: _submitting,
                        onSubmit: () => _submitOrder(ctx, summary),
                      );
                    },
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

class _CartItemCard extends ConsumerWidget {
  const _CartItemCard({
    required this.line,
    required this.onOpenDetails,
    required this.onIncrement,
    required this.onDecrement,
    required this.onQuantityTap,
    required this.onDelete,
  });

  final CustomerCartLine line;
  final VoidCallback onOpenDetails;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onQuantityTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = line.row;
    final sku = row.sku?.trim();
    final displayCurrency = ref.watch(customerCurrencyProvider);
    final usdSypRate = ref.watch(usdSypRateProvider).valueOrNull;

    return CustomerCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 82,
            height: 82,
            child: CustomerProductImageBox(
              imageUrl: row.imageUrl,
              size: 70,
              borderRadius: CustomerRadius.sm,
              padding: const EdgeInsets.all(6),
              onTap: onOpenDetails,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: onOpenDetails,
                        child: Text(
                          row.productName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CustomerText.cardTitle(context)
                              .copyWith(fontSize: 13.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: onDelete,
                      borderRadius: CustomerRadius.borderSm,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Tooltip(
                          message: 'حذف من السلة',
                          child: Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: CustomerColors.dangerColor(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'سعر الوحدة: ${Fmt.moneyInCurrency(line.unitPrice, currency: displayCurrency, usdSypRate: usdSypRate)}',
                      style: CustomerText.caption(context),
                    ),
                    if (sku != null && sku.isNotEmpty)
                      Text(
                        sku,
                        textDirection: TextDirection.ltr,
                        style: CustomerText.caption(context),
                      ),
                  ],
                ),
                if (line.appliedOfferLabel != null) ...[
                  const SizedBox(height: 5),
                  CustomerStatusBadge(
                    label: line.appliedOfferLabel!,
                    color: CustomerColors.successColor(context),
                    backgroundColor: CustomerColors.successBg(context),
                    icon: Icons.local_offer_rounded,
                    compact: true,
                  ),
                ],
                if (line.nextTierHint != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.local_offer_outlined,
                          size: 13,
                          color: CustomerColors.primaryText(context),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          line.nextTierHint!,
                          style: CustomerText.caption(context).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: CustomerColors.primaryText(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (line.hasSeriesBreakdown) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: CustomerColors.brandOrange.withValues(alpha: 0.08),
                      borderRadius: CustomerRadius.borderSm,
                      border: Border.all(
                        color:
                            CustomerColors.brandOrange.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.layers_outlined,
                            size: 13,
                            color: CustomerColors.brandOrange,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            line.formatSeriesBreakdown(),
                            style: CustomerText.caption(context).copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: CustomerColors.textPrimary(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (line.hasSeriesBreakdown)
                      OutlinedButton.icon(
                        onPressed: onOpenDetails,
                        icon: const Icon(Icons.tune_rounded, size: 15),
                        label: Text(
                          'تعديل (${line.quantity} قطعة)',
                          style: const TextStyle(
                            fontFamily: CustomerText.fontFamily,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: CustomerColors.brandOrange,
                          side: const BorderSide(
                            color: CustomerColors.brandOrange,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: const Size(0, 34),
                          shape: RoundedRectangleBorder(
                            borderRadius: CustomerRadius.borderSm,
                          ),
                        ),
                      )
                    else
                      CustomerQtyStepper(
                        quantity: line.quantity,
                        maxQuantity: line.isUnlimited ? null : row.quantity,
                        onIncrement: onIncrement,
                        onDecrement: onDecrement,
                        onQuantityTap: onQuantityTap,
                        height: 34,
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                Fmt.moneyInCurrency(
                                  line.lineTotal,
                                  currency: displayCurrency,
                                  usdSypRate: usdSypRate,
                                ),
                                maxLines: 1,
                                style: CustomerText.price(context, size: 15),
                              ),
                              if (line.hasDiscount)
                                Text(
                                  Fmt.moneyInCurrency(
                                    line.lineOriginalTotal,
                                    currency: displayCurrency,
                                    usdSypRate: usdSypRate,
                                  ),
                                  maxLines: 1,
                                  style: CustomerText.oldPrice(context),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CartCheckoutPanel extends ConsumerWidget {
  const _CartCheckoutPanel({
    required this.summary,
    required this.targetLabel,
    required this.submitting,
    required this.onSubmit,
  });

  final CustomerCartSummary summary;
  final String targetLabel;
  final bool submitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final displayCurrency = ref.watch(customerCurrencyProvider);
    final usdSypRate = ref.watch(usdSypRateProvider).valueOrNull;
    final pricing = summary.pricing;
    final nextInvOffer = pricing.nextInvoiceOffer;
    final neededForNext = pricing.amountToNextInvoiceOffer;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: CustomerColors.card(context),
        border: Border(
          top: BorderSide(color: CustomerColors.border(context), width: 1),
        ),
        boxShadow: CustomerShadows.card(context),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (nextInvOffer != null &&
              neededForNext != null &&
              neededForNext > 0) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: CustomerColors.primarySoft(context),
                borderRadius: CustomerRadius.borderSm,
                border: Border.all(
                  color: CustomerColors.brandOrange.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'أضف ${Fmt.moneyInCurrency(neededForNext, currency: displayCurrency, usdSypRate: usdSypRate)} للحصول على «${nextInvOffer.title}» (${nextInvOffer.discountBadge})',
                    style: CustomerText.caption(context).copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: CustomerColors.primaryText(context),
                    ),
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pricing.nextInvoiceOfferProgress,
                      minHeight: 5,
                      backgroundColor:
                          CustomerColors.brandOrange.withValues(alpha: 0.16),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        CustomerColors.brandOrange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          _SummaryLine(
            label: 'جهة التنفيذ',
            value: targetLabel,
          ),
          const SizedBox(height: 5),
          _SummaryLine(
            label: 'عدد القطع',
            value: '${summary.totalUnits} قطعة',
          ),
          if (pricing.itemDiscountsTotal > 0) ...[
            const SizedBox(height: 5),
            _SummaryLine(
              label: 'توفير عروض الأصناف والكمية',
              value:
                  '-${Fmt.moneyInCurrency(pricing.itemDiscountsTotal, currency: displayCurrency, usdSypRate: usdSypRate)}',
              valueColor: CustomerColors.successColor(context),
            ),
          ],
          if (pricing.invoiceOfferDiscount > 0 &&
              pricing.appliedInvoiceOffer != null) ...[
            const SizedBox(height: 5),
            _SummaryLine(
              label: 'عرض الفاتورة (${pricing.appliedInvoiceOffer!.title})',
              value:
                  '-${Fmt.moneyInCurrency(pricing.invoiceOfferDiscount, currency: displayCurrency, usdSypRate: usdSypRate)}',
              valueColor: CustomerColors.successColor(context),
            ),
          ],
          if (pricing.shopGeneralDiscount > 0) ...[
            const SizedBox(height: 5),
            _SummaryLine(
              label: pricing.shopDiscountLabel ?? 'حسم مخصص للمحل',
              value:
                  '-${Fmt.moneyInCurrency(pricing.shopGeneralDiscount, currency: displayCurrency, usdSypRate: usdSypRate)}',
              valueColor: CustomerColors.successColor(context),
            ),
          ],
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'إجمالي السلة',
                style: CustomerText.h2(context),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    Fmt.moneyInCurrency(
                      summary.total,
                      currency: displayCurrency,
                      usdSypRate: usdSypRate,
                    ),
                    maxLines: 1,
                    style: CustomerText.price(context, size: 18),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CustomerButton(
            label: submitting ? 'جاري إرسال الطلب...' : 'إتمام الطلب',
            icon: submitting ? null : Icons.check_circle_outline_rounded,
            isLoading: submitting,
            isFullWidth: true,
            height: 46,
            fontSize: 14.5,
            onPressed: submitting ? null : onSubmit,
          ),
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CustomerText.body(context),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CustomerText.cardTitle(context).copyWith(
              color: valueColor ?? CustomerColors.textPrimary(context),
            ),
          ),
        ),
      ],
    );
  }
}
