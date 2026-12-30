import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/ui_helpers.dart';
import '../../../data/models/catalog_models.dart';
import '../../../data/services/pricing_engine.dart';
import '../../../state/currency_controller.dart';
import '../../../state/data_providers.dart';
import '../../../widgets/app_product_image.dart';
import '../design/customer_design_system.dart';
import '../state/customer_cart_provider.dart';

/// نافذة منبثقة شفافة لمعاينة المنتج مع إمكانية تكبير الصورة،
/// وزر عرض ثلاثي الأبعاد (عند توفره)، وبطاقة تفاصيل صغيرة ومختصرة في الأسفل.
class CustomerProductDetailPage extends ConsumerStatefulWidget {
  const CustomerProductDetailPage({
    super.key,
    required this.row,
    this.unlimited = false,
  });

  final VehicleStockRow row;
  final bool unlimited;

  static Future<void> open(
    BuildContext context,
    VehicleStockRow row, {
    bool unlimited = false,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'إغلاق معاينة المنتج',
      barrierColor: Colors.black.withValues(alpha: 0.78),
      transitionDuration: const Duration(milliseconds: 190),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return CustomerProductDetailPage(row: row, unlimited: unlimited);
      },
      transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  ConsumerState<CustomerProductDetailPage> createState() =>
      _CustomerProductDetailPageState();
}

class _CustomerProductDetailPageState
    extends ConsumerState<CustomerProductDetailPage> {
  final TransformationController _zoomController = TransformationController();
  final ValueNotifier<double> _scaleNotifier = ValueNotifier<double>(1.0);
  bool _useReal3d = false;
  bool _detailsExpanded = false;
  final Map<String, int> _seriesDraft = <String, int>{};

  bool get _hasModel3d => (widget.row.model3dUrl?.trim().isNotEmpty ?? false);
  bool get _isSeriesProduct =>
      widget.row.isSeries && widget.row.seriesModels.isNotEmpty;
  int get _seriesTotalQty =>
      _seriesDraft.values.fold<int>(0, (sum, q) => sum + (q > 0 ? q : 0));

  @override
  void initState() {
    super.initState();
    _zoomController.addListener(_handleZoomChanged);
    if (_isSeriesProduct) {
      final existing = ref.read(customerCartProvider).seriesOf(
            widget.row.productId,
          );
      for (final model in widget.row.seriesModels) {
        _seriesDraft[model] = existing[model] ?? 0;
      }
    }
  }

  @override
  void dispose() {
    _zoomController
      ..removeListener(_handleZoomChanged)
      ..dispose();
    _scaleNotifier.dispose();
    super.dispose();
  }

  void _handleZoomChanged() {
    final scale = _zoomController.value.getMaxScaleOnAxis();
    if ((scale - _scaleNotifier.value).abs() > 0.04) {
      _scaleNotifier.value = scale;
    }
  }

  void _setScale(double targetScale) {
    final clamped = targetScale.clamp(1.0, 4.5);
    _scaleNotifier.value = clamped;
    _zoomController.value = Matrix4.diagonal3Values(clamped, clamped, 1.0);
  }

  void _toggleDoubleTapZoom() {
    if (_scaleNotifier.value > 1.25) {
      _setScale(1.0);
    } else {
      _setScale(2.2);
    }
  }

  int get _seriesModelStep =>
      widget.row.seriesStepQty < 1 ? 1 : widget.row.seriesStepQty;

  void _setSeriesModelQty(String model, int value) {
    setState(() {
      if (value <= 0) {
        _seriesDraft[model] = 0;
      } else {
        final snapped =
            ((value + _seriesModelStep - 1) ~/ _seriesModelStep) *
            _seriesModelStep;
        _seriesDraft[model] = snapped;
      }
    });
  }

  Widget _buildQuantityOffersBox(
    BuildContext context,
    VehicleStockRow row,
    int currentQty,
  ) {
    final allQtyOffers =
        ref.watch(activeProductQuantityOffersProvider).valueOrNull ?? const [];
    final tiers = allQtyOffers
        .where((o) => o.isActive && o.productId == row.productId)
        .toList()
      ..sort((a, b) => a.minQuantity.compareTo(b.minQuantity));
    if (tiers.isEmpty) return const SizedBox.shrink();

    final displayCurrency = ref.watch(customerCurrencyProvider);
    final usdSypRate = ref.watch(usdSypRateProvider).valueOrNull;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: CustomerColors.successBg(context),
        borderRadius: CustomerRadius.borderSm,
        border: Border.all(
          color: CustomerColors.success.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_offer_rounded,
                size: 14,
                color: CustomerColors.successColor(context),
              ),
              const SizedBox(width: 5),
              Text(
                'عروض الكمية على هذا المنتج',
                style: CustomerText.caption(context).copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: CustomerColors.successColor(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: [
              for (final tier in tiers)
                Builder(
                  builder: (_) {
                    final achieved = currentQty >= tier.minQuantity;
                    final eff = tier.applyToPrice(row.effectivePrice);
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: achieved
                            ? CustomerColors.success
                            : CustomerColors.card(context),
                        borderRadius: CustomerRadius.borderPill,
                        border: Border.all(
                          color: achieved
                              ? CustomerColors.success
                              : CustomerColors.border(context),
                        ),
                      ),
                      child: Text(
                        '${tier.minQuantity}+ قطعة ← ${Fmt.moneyInCurrency(eff, currency: displayCurrency, usdSypRate: usdSypRate)}',
                        style: TextStyle(
                          fontFamily: CustomerText.fontFamily,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: achieved
                              ? Colors.white
                              : CustomerColors.textPrimary(context),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSeriesSelectorSection(BuildContext context, VehicleStockRow row) {
    final total = _seriesTotalQty;
    final minQty = row.minOrderQty < 1 ? 1 : row.minOrderQty;
    final meetsMin = total >= minQty;
    final remaining = minQty - total;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: CustomerColors.surfaceSubtle(context),
        borderRadius: CustomerRadius.borderMd,
        border: Border.all(
          color: meetsMin
              ? CustomerColors.success.withValues(alpha: 0.45)
              : CustomerColors.brandOrange.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.layers_outlined,
                size: 16,
                color: CustomerColors.brandOrange,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'الموديلات المدعومة (${row.seriesModels.length})',
                  style: CustomerText.body(context).copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: meetsMin
                      ? CustomerColors.success.withValues(alpha: 0.14)
                      : CustomerColors.brandOrange.withValues(alpha: 0.14),
                  borderRadius: CustomerRadius.borderPill,
                ),
                child: Text(
                  'الحد الأدنى: $minQty · خطوة: +$_seriesModelStep',
                  style: TextStyle(
                    fontFamily: CustomerText.fontFamily,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: meetsMin
                        ? CustomerColors.success
                        : CustomerColors.brandOrange,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 190),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: row.seriesModels.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (ctx, i) {
                final model = row.seriesModels[i];
                final modelQty = _seriesDraft[model] ?? 0;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: CustomerColors.card(context),
                    borderRadius: CustomerRadius.borderSm,
                    border: Border.all(
                      color: modelQty > 0
                          ? CustomerColors.brandOrange.withValues(alpha: 0.5)
                          : CustomerColors.border(context),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          model,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CustomerText.body(context).copyWith(
                            fontSize: 12.5,
                            fontWeight: modelQty > 0
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CustomerQtyStepper(
                        quantity: modelQty,
                        height: 30,
                        onIncrement: () => _setSeriesModelQty(
                          model,
                          modelQty + _seriesModelStep,
                        ),
                        onDecrement: () => _setSeriesModelQty(
                          model,
                          modelQty - _seriesModelStep,
                        ),
                        onQuantityTap: () async {
                          final entered = await showCustomerQuantityInputDialog(
                            context,
                            productName: '$model (مضاعفات $_seriesModelStep)',
                            currentQuantity: modelQty,
                          );
                          if (entered == null || !context.mounted) return;
                          if (entered > 0 && entered % _seriesModelStep != 0) {
                            final adjusted =
                                ((entered + _seriesModelStep - 1) ~/
                                    _seriesModelStep) *
                                _seriesModelStep;
                            AppFeedback.info(
                              context,
                              'الموديلات تأتي بمجموعات من $_seriesModelStep قطع (تم ضبط الكمية إلى $adjusted)',
                            );
                          }
                          _setSeriesModelQty(model, entered);
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                meetsMin
                    ? Icons.check_circle_rounded
                    : Icons.info_outline_rounded,
                size: 15,
                color: meetsMin
                    ? CustomerColors.success
                    : CustomerColors.brandOrange,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  meetsMin
                      ? 'الكمية الإجمالية: $total قطعة (مستوفية للحد الأدنى)'
                      : 'الكمية الإجمالية: $total / $minQty (يتبقى $remaining قطعة لإكمال الحد الأدنى)',
                  style: TextStyle(
                    fontFamily: CustomerText.fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: meetsMin
                        ? CustomerColors.success
                        : CustomerColors.brandOrange,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final cart = ref.watch(customerCartProvider);
    final qty = cart.qtyOf(row.productId);
    final isUnlimited = widget.unlimited || cart.isUnlimited(row.productId);
    final desc = row.description?.trim();
    final sku = row.sku?.trim();
    final barcode = row.barcode?.trim();
    final category = row.category?.trim();

    return Material(
      type: MaterialType.transparency,
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.12),
        child: SafeArea(
            child: Column(
              children: [
                // شريط التحكم العلوي العائم
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                  child: Row(
                    children: [
                      _TranslucentCircleButton(
                        icon: Icons.close_rounded,
                        tooltip: 'إغلاق',
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 8),
                      if (row.hasDiscount)
                        CustomerStatusBadge(
                          label: 'وفر ${row.discountPercent}%',
                          color: Colors.white,
                          backgroundColor: CustomerColors.brandOrange,
                        ),
                      const Spacer(),
                      if (_hasModel3d)
                        _ThreeDToggleButton(
                          is3dActive: _useReal3d,
                          onTap: () {
                            setState(() {
                              _useReal3d = !_useReal3d;
                              if (_useReal3d) {
                                _zoomController.value = Matrix4.identity();
                                _scaleNotifier.value = 1.0;
                              }
                            });
                          },
                        ),
                    ],
                  ),
                ),

                // منطقة المعاينة الشفافة الكبيرة مع التكبير أو العرض ثلاثي الأبعاد
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (_useReal3d && _hasModel3d)
                          GestureDetector(
                            onTap: () {},
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.1),
                                borderRadius: CustomerRadius.borderLg,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: ModelViewer(
                                src: row.model3dUrl!.trim(),
                                alt: row.productName,
                                ar: true,
                                autoRotate: true,
                                cameraControls: true,
                                backgroundColor: Colors.transparent,
                              ),
                            ),
                          )
                        else
                          GestureDetector(
                            onTap: () {},
                            onDoubleTap: _toggleDoubleTapZoom,
                            child: InteractiveViewer(
                              transformationController: _zoomController,
                              minScale: 1.0,
                              maxScale: 5.0,
                              boundaryMargin: const EdgeInsets.all(80),
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 16,
                                  ),
                                  child: RepaintBoundary(
                                    child: AppProductThumbnail(
                                      imageUrl: row.imageUrl,
                                      size: 310,
                                      borderRadius: 16,
                                      fit: BoxFit.contain,
                                      transparent: true,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // أزرار وتلميح التكبير العائمة (تحدث نفسها فقط دون إعادة بناء النافذة)
                        if (!_useReal3d || !_hasModel3d)
                          PositionedDirectional(
                            bottom: 10,
                            end: 16,
                            child: GestureDetector(
                              onTap: () {},
                              child: ValueListenableBuilder<double>(
                                valueListenable: _scaleNotifier,
                                builder: (context, currentScale, _) =>
                                    Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.56),
                                    borderRadius: CustomerRadius.borderPill,
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.2,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      InkWell(
                                        onTap: () =>
                                            _setScale(currentScale + 0.6),
                                        borderRadius: BorderRadius.circular(14),
                                        child: const Padding(
                                          padding: EdgeInsets.all(4),
                                          child: Icon(
                                            Icons.zoom_in_rounded,
                                            size: 17,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      if (currentScale > 1.08) ...[
                                        InkWell(
                                          onTap: () => _setScale(1.0),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            child: Text(
                                              '${currentScale.toStringAsFixed(1)}x',
                                              style: const TextStyle(
                                                fontFamily:
                                                    CustomerText.fontFamily,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () =>
                                              _setScale(currentScale - 0.6),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          child: const Padding(
                                            padding: EdgeInsets.all(4),
                                            child: Icon(
                                              Icons.zoom_out_rounded,
                                              size: 17,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ] else
                                        const Padding(
                                          padding: EdgeInsetsDirectional.only(
                                            start: 2,
                                            end: 4,
                                          ),
                                          child: Text(
                                            'انقر مرتين للتكبير',
                                            style: TextStyle(
                                              fontFamily:
                                                  CustomerText.fontFamily,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // بطاقة تفاصيل المنتج الصغيرة والمختصرة في الأسفل
                Align(
                  alignment: Alignment.bottomCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                      decoration: BoxDecoration(
                        color: CustomerColors.card(
                          context,
                        ).withValues(alpha: 0.93),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // سطر الشارات الصغيرة (تفاصيل المنتج + التصنيف + الكمية)
                          Row(
                            children: [
                              Text(
                                'تفاصيل المنتج',
                                style: CustomerText.caption(context).copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: CustomerColors.brandOrangeDark,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Wrap(
                                  spacing: 5,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.end,
                                  children: [
                                    if (category != null && category.isNotEmpty)
                                      _MicroTag(
                                        label: category,
                                        color: CustomerColors.navyMid,
                                        backgroundColor:
                                            CustomerColors.surfaceSubtle(
                                              context,
                                            ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),

                          // اسم المنتج بشكل مضغوط
                          Text(
                            row.productName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CustomerText.cardTitle(context).copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),

                          // الوصف والرمز بشكل صغير في الأسفل
                          if ((desc != null && desc.isNotEmpty) ||
                              (sku != null && sku.isNotEmpty) ||
                              (barcode != null && barcode.isNotEmpty)) ...[
                            const SizedBox(height: 4),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 180),
                              alignment: AlignmentDirectional.topStart,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (desc != null && desc.isNotEmpty)
                                    Text(
                                      desc,
                                      maxLines: _detailsExpanded ? 6 : 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: CustomerText.caption(context)
                                          .copyWith(
                                            fontSize: 11,
                                            height: 1.35,
                                            color: CustomerColors.textSecondary(
                                              context,
                                            ),
                                          ),
                                    ),
                                  if ((sku != null && sku.isNotEmpty) ||
                                      (barcode != null && barcode.isNotEmpty))
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Wrap(
                                        spacing: 10,
                                        runSpacing: 2,
                                        children: [
                                          if (sku != null && sku.isNotEmpty)
                                            Text(
                                              'SKU: $sku',
                                              textDirection: TextDirection.ltr,
                                              style: CustomerText.caption(
                                                context,
                                              ).copyWith(fontSize: 10),
                                            ),
                                          if (_detailsExpanded &&
                                              barcode != null &&
                                              barcode.isNotEmpty)
                                            Text(
                                              'باركود: $barcode',
                                              textDirection: TextDirection.ltr,
                                              style: CustomerText.caption(
                                                context,
                                              ).copyWith(fontSize: 10),
                                            ),
                                          if ((desc != null &&
                                                  desc.length > 65) ||
                                              (barcode != null &&
                                                  barcode.isNotEmpty))
                                            InkWell(
                                              onTap: () => setState(
                                                () => _detailsExpanded =
                                                    !_detailsExpanded,
                                              ),
                                              child: Text(
                                                _detailsExpanded
                                                    ? 'أقل'
                                                    : 'المزيد',
                                                style:
                                                    CustomerText.caption(
                                                      context,
                                                    ).copyWith(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: CustomerColors
                                                          .brandOrangeDark,
                                                    ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],

                          if (_isSeriesProduct)
                            _buildSeriesSelectorSection(context, row),

                          _buildQuantityOffersBox(
                            context,
                            row,
                            _isSeriesProduct ? _seriesTotalQty : qty,
                          ),

                          Divider(
                            height: 14,
                            thickness: 0.7,
                            color: CustomerColors.border(context),
                          ),

                          // السعر وزر الإضافة للسلة بشكل مدمج
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _isSeriesProduct
                                          ? (_seriesTotalQty > 0
                                              ? 'الإجمالي ($_seriesTotalQty قطعة)'
                                              : 'سعر القطعة')
                                          : (qty > 0
                                              ? 'الإجمالي ($qty)'
                                              : 'سعر القطعة'),
                                      style: CustomerText.caption(
                                        context,
                                      ).copyWith(fontSize: 10),
                                    ),
                                    Wrap(
                                      spacing: 6,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Builder(
                                          builder: (context) {
                                            final displayCurrency = ref.watch(
                                              customerCurrencyProvider,
                                            );
                                            final usdSypRate = ref
                                                .watch(usdSypRateProvider)
                                                .valueOrNull;
                                            final qtyOffers = ref
                                                    .watch(
                                                      activeProductQuantityOffersProvider,
                                                    )
                                                    .valueOrNull ??
                                                const [];
                                            final shopId = ref
                                                .watch(
                                                  customerLineContextProvider,
                                                )
                                                .valueOrNull
                                                ?.shop
                                                ?.id;
                                            final shopDiscs = (shopId != null &&
                                                    shopId.isNotEmpty)
                                                ? (ref
                                                        .watch(
                                                          activeShopProductDiscountsProvider(
                                                            shopId,
                                                          ),
                                                        )
                                                        .valueOrNull ??
                                                    const [])
                                                : const <ShopProductDiscount>[];
                                            final activeQty = _isSeriesProduct
                                                ? (_seriesTotalQty > 0
                                                    ? _seriesTotalQty
                                                    : 1)
                                                : (qty > 0 ? qty : 1);
                                            final priced =
                                                PricingEngine.priceLine(
                                              productId: row.productId,
                                              quantity: activeQty,
                                              defaultPrice: row.defaultPrice,
                                              discountPrice: row.discountPrice,
                                              quantityOffers: qtyOffers,
                                              shopProductDiscounts: shopDiscs,
                                            );
                                            final shownAmount = _isSeriesProduct
                                                ? (_seriesTotalQty > 0
                                                    ? _seriesTotalQty *
                                                        priced
                                                            .effectiveUnitPrice
                                                    : priced.effectiveUnitPrice)
                                                : (qty > 0
                                                    ? qty *
                                                        priced
                                                            .effectiveUnitPrice
                                                    : priced
                                                        .effectiveUnitPrice);
                                            return Text(
                                              Fmt.moneyInCurrency(
                                                shownAmount,
                                                currency: displayCurrency,
                                                usdSypRate: usdSypRate,
                                              ),
                                              style: CustomerText.price(
                                                context,
                                                size: 16.5,
                                              ),
                                            );
                                          },
                                        ),
                                        if (row.hasDiscount)
                                          Builder(
                                            builder: (context) {
                                              final displayCurrency = ref.watch(
                                                customerCurrencyProvider,
                                              );
                                              final usdSypRate = ref
                                                  .watch(usdSypRateProvider)
                                                  .valueOrNull;
                                              return Text(
                                                Fmt.moneyInCurrency(
                                                  row.defaultPrice,
                                                  currency: displayCurrency,
                                                  usdSypRate: usdSypRate,
                                                ),
                                                style: CustomerText.oldPrice(
                                                  context,
                                                ).copyWith(fontSize: 11),
                                              );
                                            },
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              if (_isSeriesProduct)
                                CustomerButton(
                                  label: qty > 0
                                      ? 'تحديث السلة'
                                      : 'أضف إلى السلة',
                                  icon: Icons.add_shopping_cart_rounded,
                                  height: 38,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  onPressed: () {
                                    final total = _seriesTotalQty;
                                    final minQty =
                                        row.minOrderQty < 1 ? 1 : row.minOrderQty;
                                    if (total == 0 && qty > 0) {
                                      ref
                                          .read(customerCartProvider.notifier)
                                          .remove(row.productId);
                                      Navigator.of(context).pop();
                                      return;
                                    }
                                    if (total < minQty) {
                                      AppFeedback.info(
                                        context,
                                        'الحد الأدنى للطلب من هذا المنتج هو $minQty قطعة (اخترت $total)',
                                      );
                                      return;
                                    }
                                    ref
                                        .read(customerCartProvider.notifier)
                                        .setSeriesQuantities(
                                          row,
                                          _seriesDraft,
                                          unlimited: true,
                                        );
                                    AppFeedback.success(
                                      context,
                                      'تمت إضافة $total قطعة إلى السلة',
                                    );
                                    Navigator.of(context).pop();
                                  },
                                )
                              else if (qty == 0)
                                CustomerButton(
                                  label: 'أضف إلى السلة',
                                  icon: Icons.add_shopping_cart_rounded,
                                  height: 38,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  onPressed: () {
                                    final ok = ref
                                        .read(customerCartProvider.notifier)
                                        .increment(row, unlimited: isUnlimited);
                                    if (!ok && context.mounted) {
                                      AppFeedback.info(
                                        context,
                                        'وصلت إلى الحد الأقصى المتاح للطلب حالياً',
                                      );
                                    }
                                  },
                                )
                              else
                                CustomerQtyStepper(
                                  quantity: qty,
                                  maxQuantity: isUnlimited ? null : row.quantity,
                                  height: 38,
                                  onQuantityTap: () async {
                                    final entered =
                                        await showCustomerQuantityInputDialog(
                                      context,
                                      productName: row.productName,
                                      currentQuantity: qty,
                                      maxQuantity:
                                          isUnlimited ? null : row.quantity,
                                    );
                                    if (entered == null || !context.mounted) {
                                      return;
                                    }
                                    final ok = ref
                                        .read(customerCartProvider.notifier)
                                        .setQuantity(
                                          row,
                                          entered,
                                          unlimited: isUnlimited,
                                        );
                                    if (!ok && context.mounted) {
                                      AppFeedback.info(
                                        context,
                                        'الكمية المطلوبة تتجاوز المتاح حالياً (${row.quantity})',
                                      );
                                    }
                                  },
                                  onIncrement: () {
                                    final ok = ref
                                        .read(customerCartProvider.notifier)
                                        .increment(row, unlimited: isUnlimited);
                                    if (!ok && context.mounted) {
                                      AppFeedback.info(
                                        context,
                                        'وصلت إلى الحد الأقصى المتاح للطلب حالياً',
                                      );
                                    }
                                  },
                                  onDecrement: () => ref
                                      .read(customerCartProvider.notifier)
                                      .decrement(row.productId),
                                ),
                            ],
                          ),
                        ],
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

class _TranslucentCircleButton extends StatelessWidget {
  const _TranslucentCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.42),
        shape: CircleBorder(
          side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}

class _ThreeDToggleButton extends StatelessWidget {
  const _ThreeDToggleButton({
    required this.is3dActive,
    required this.onTap,
  });

  final bool is3dActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: is3dActive
          ? Colors.white.withValues(alpha: 0.92)
          : CustomerColors.brandOrange,
      borderRadius: CustomerRadius.borderPill,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.28),
      child: InkWell(
        onTap: onTap,
        borderRadius: CustomerRadius.borderPill,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                is3dActive
                    ? Icons.photo_library_outlined
                    : Icons.view_in_ar_rounded,
                size: 16,
                color: is3dActive ? CustomerColors.navy : Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                is3dActive ? 'عرض الصورة' : 'عرض ثلاثي الأبعاد',
                style: TextStyle(
                  fontFamily: CustomerText.fontFamily,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: is3dActive ? CustomerColors.navy : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MicroTag extends StatelessWidget {
  const _MicroTag({
    required this.label,
    required this.color,
    required this.backgroundColor,
  });

  final String label;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: CustomerRadius.borderPill,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: CustomerText.fontFamily,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
