import 'dart:developer' as dev;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../data/models/sales_models.dart';
import '../../data/services/offline_invoice_service.dart';
import '../../data/services/pricing_engine.dart';
import '../../state/auth_controller.dart';
import '../../state/data_providers.dart';
import '../../state/core_providers.dart';
import '../../state/offline_invoice_provider.dart';
import '../../state/tracking_controller.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/app_barcode_scanner.dart';
import '../../widgets/app_product_image.dart';
import 'invoice_preview_dialog.dart';
import 'print_flow.dart';

class _Line {
  _Line({
    required this.productId,
    required this.name,
    required this.price,
    required this.available,
    double? basePrice,
    this.sku,
    this.barcode,
    this.imageUrl,
    this.quantity = 1,
  }) : basePrice = basePrice ?? price;

  final String productId;
  final String name;
  final String? sku;
  final String? barcode;
  final String? imageUrl;
  final double basePrice;
  double price;
  int quantity;
  int available;

  double get total => double.parse((price * quantity).toStringAsFixed(2));
}

String _formatDistance(double meters) {
  if (meters < 1000) {
    return '${meters.round()} م';
  } else {
    return '${(meters / 1000).toStringAsFixed(1)} كم';
  }
}

class InvoiceEditorPage extends ConsumerStatefulWidget {
  const InvoiceEditorPage({super.key, this.invoiceId, this.initialShop});

  final String? invoiceId;
  final Shop? initialShop;

  bool get isEditing => invoiceId != null;

  @override
  ConsumerState<InvoiceEditorPage> createState() => _InvoiceEditorPageState();
}

class _InvoiceEditorPageState extends ConsumerState<InvoiceEditorPage> {
  Shop? _shop;
  double? _distanceToShop;
  bool _isAutoSelected = false;
  bool _isShopDropdownOpen = false;
  Position? _userPosition;
  final List<_Line> _lines = [];
  final _discount = TextEditingController(text: '0');
  final _paid = TextEditingController(text: '0');
  final _notes = TextEditingController();
  final _adminNote = TextEditingController();
  Invoice? _editingInvoice;
  PaymentStatus _payment = PaymentStatus.paid;
  AppCurrency _currency = AppCurrency.usd;
  bool _busy = false;
  bool _prefilled = false;
  int _priceSyncVersion = 0;

  bool get _isEditingApproved =>
      _editingInvoice != null && !_editingInvoice!.isDraft;

  @override
  void initState() {
    super.initState();
    if (widget.initialShop != null) {
      _shop = widget.initialShop;
    }
    if (!widget.isEditing) {
      final adminDefault = ref.read(defaultCurrencyProvider).valueOrNull;
      if (adminDefault != null) {
        _currency = adminDefault;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _autoSelectNearestShop();
          ref.read(defaultCurrencyProvider.future).then((def) {
            if (mounted && !_prefilled && _editingInvoice == null) {
              setState(() => _currency = def);
            }
          }).catchError((_) {});
        }
      });
    }
  }

  Future<void> _autoSelectNearestShop() async {
    if (!mounted) return;
    try {
      final locService = ref.read(locationServiceProvider);

      // 1) قراءة فورية سريعة لآخر موقع معروف (تستغرق أجزاء من الثانية)
      final fastPos = await locService.lastKnownPosition();
      if (!mounted) return;
      final List<Shop> shops =
          (ref.read(shopsProvider).valueOrNull) ??
          (await ref.read(shopsProvider.future));

      if (fastPos != null && mounted) {
        _applyNearestShop(fastPos, shops, isFastCache: true);
      }

      // 2) جلب الموقع الحي الحالي وتحديث أقرب محل بدقة في الخلفية
      final freshPos = await locService.currentPosition(
        timeLimit: const Duration(seconds: 5),
      );
      if (freshPos != null && mounted) {
        _applyNearestShop(freshPos, shops, isFastCache: false);
      }
    } catch (e) {
      dev.log('Auto-select nearest shop skipped: $e');
    }
  }

  void _applyNearestShop(
    Position pos,
    List<Shop> shops, {
    required bool isFastCache,
  }) {
    if (!mounted) return;
    _userPosition = pos;

    final located = shops.where((s) => s.hasLocation).toList();
    if (located.isEmpty) return;

    Shop? nearest;
    double minDistance = double.infinity;
    for (final s in located) {
      final d = Geolocator.distanceBetween(
        pos.latitude,
        pos.longitude,
        s.latitude!,
        s.longitude!,
      );
      if (d < minDistance) {
        minDistance = d;
        nearest = s;
      }
    }

    if (nearest != null) {
      if (_shop == null || _isAutoSelected) {
        final isDifferent = _shop?.id != nearest.id;
        setState(() {
          _shop = nearest;
          _distanceToShop = minDistance;
          _isAutoSelected = true;
        });
        if (isDifferent && !isFastCache) {
          AppFeedback.success(
            context,
            'تم اختيار أقرب محل تلقائياً: ${nearest.name} (${_formatDistance(minDistance)})',
          );
        }
      } else if (_shop != null && _shop!.hasLocation) {
        setState(() {
          _distanceToShop = Geolocator.distanceBetween(
            pos.latitude,
            pos.longitude,
            _shop!.latitude!,
            _shop!.longitude!,
          );
        });
      }
    }
  }

  @override
  void dispose() {
    _discount.dispose();
    _paid.dispose();
    _notes.dispose();
    _adminNote.dispose();
    super.dispose();
  }

  double get _subtotal => _lines.fold<double>(0, (s, l) => s + l.total);
  double get _discountValue => double.tryParse(_discount.text.trim()) ?? 0;
  double get _total => (_subtotal - _discountValue).clamp(0, double.infinity);

  double get _paidValue {
    switch (_payment) {
      case PaymentStatus.paid:
        return _total;
      case PaymentStatus.unpaid:
        return 0;
      case PaymentStatus.partial:
        return (double.tryParse(_paid.text.trim()) ?? 0).clamp(0, _total);
    }
  }

  void _prefill(Invoice inv) {
    _prefilled = true;
    _editingInvoice = inv;
    if (inv.shopId.isNotEmpty) {
      final shops = ref.read(shopsProvider).valueOrNull;
      final matched = shops?.where((s) => s.id == inv.shopId).firstOrNull;
      _shop = matched ??
          Shop(
            id: inv.shopId,
            name: (inv.shopName?.trim().isNotEmpty ?? false)
                ? inv.shopName!
                : 'المحل',
            previousDebt: 0,
          );
      _isAutoSelected = false;
    }
    _lines.clear();
    for (final item in inv.items) {
      if (item.productId == null) continue;
      _lines.add(
        _Line(
          productId: item.productId!,
          name: item.productName,
          sku: item.sku,
          price: item.unitPrice,
          available: item.quantity,
          quantity: item.quantity,
        ),
      );
    }
    _discount.text = Fmt.formatClean(inv.discount);
    _paid.text = Fmt.formatClean(inv.paidAmount);
    _notes.text = inv.notes ?? '';
    _adminNote.text = inv.adminNote ?? '';
    _payment = inv.paymentStatus;
    _currency = inv.currency;
  }

  /// عند تعديل فاتورة معتمدة أو مقبولة، نُضيف كمياتها السابقة إلى المخزون الظاهر
  /// لأن الكميات مخصومة مسبقاً عند الاعتماد الأول.
  List<VehicleStockRow> _effectiveStock(List<VehicleStockRow> stock) {
    final inv = _editingInvoice;
    if (inv == null || inv.isDraft) return stock;

    final extraByPid = <String, int>{};
    for (final item in inv.items) {
      if (item.productId != null && item.quantity > 0) {
        extraByPid[item.productId!] =
            (extraByPid[item.productId!] ?? 0) + item.quantity;
      }
    }
    if (extraByPid.isEmpty) return stock;

    final seen = <String>{};
    final result = <VehicleStockRow>[];
    for (final row in stock) {
      seen.add(row.productId);
      final extra = extraByPid[row.productId] ?? 0;
      if (extra <= 0) {
        result.add(row);
      } else {
        result.add(
          VehicleStockRow(
            id: row.id,
            vehicleId: row.vehicleId,
            productId: row.productId,
            quantity: row.quantity + extra,
            productName: row.productName,
            minStock: row.minStock,
            defaultPrice: row.defaultPrice,
            discountPrice: row.discountPrice,
            sku: row.sku,
            barcode: row.barcode,
            imageUrl: row.imageUrl,
            model3dUrl: row.model3dUrl,
            category: row.category,
            description: row.description,
            updatedAt: row.updatedAt,
          ),
        );
      }
    }
    for (final item in inv.items) {
      final pid = item.productId;
      if (pid != null && !seen.contains(pid) && item.quantity > 0) {
        seen.add(pid);
        result.add(
          VehicleStockRow(
            id: 'inv-$pid',
            vehicleId: inv.vehicleId ?? '',
            productId: pid,
            quantity: extraByPid[pid] ?? item.quantity,
            productName: item.productName,
            minStock: 0,
            defaultPrice: item.unitPrice,
            sku: item.sku,
          ),
        );
      }
    }
    return result;
  }

  void _addStockItem(VehicleStockRow row) {
    HapticFeedback.lightImpact();
    final existing = _lines.where((l) => l.productId == row.productId).toList();
    setState(() {
      if (existing.isNotEmpty) {
        if (existing.first.quantity < row.quantity) {
          existing.first.quantity += 1;
        }
      } else {
        _lines.add(
          _Line(
            productId: row.productId,
            name: row.productName,
            sku: row.sku,
            barcode: row.barcode,
            imageUrl: row.imageUrl,
            price: row.defaultPrice,
            available: row.quantity,
          ),
        );
      }
    });
  }

  Future<void> _scanAndPickQuantity(List<VehicleStockRow> stock) async {
    final available = stock.where((r) => r.quantity > 0).toList();
    if (available.isEmpty) {
      AppFeedback.warning(context, 'لا يوجد مخزون متاح في السيارة لإضافته');
      return;
    }

    final scanned = await showBarcodeScanner(
      context,
      title: 'مسح باركود الصنف',
      hint: 'وجّه الكاميرا نحو باركود الصنف لتحديد الكمية وإضافته',
    );

    if (scanned == null || scanned.trim().isEmpty || !mounted) return;

    final code = scanned.trim().toLowerCase();

    // 1. فحص ومطابقة الباركود أولاً بدقة
    VehicleStockRow? matched = available
        .where(
          (r) => r.barcode != null && r.barcode!.trim().toLowerCase() == code,
        )
        .firstOrNull;

    // 2. فحص رمز المنتج (SKU) أو اسم المنتج كاملاً
    matched ??= available
        .where(
          (r) =>
              (r.sku != null && r.sku!.trim().toLowerCase() == code) ||
              r.productName.trim().toLowerCase() == code,
        )
        .firstOrNull;

    // 3. مطابقة جزئية
    matched ??= available
        .where(
          (r) =>
              (r.barcode != null && r.barcode!.toLowerCase().contains(code)) ||
              (r.sku != null && r.sku!.toLowerCase().contains(code)) ||
              r.productName.toLowerCase().contains(code),
        )
        .firstOrNull;

    if (matched == null) {
      if (mounted) {
        AppFeedback.warning(context, 'لم يتم العثور على صنف بالرمز: $scanned');
      }
      return;
    }

    // الانتقال المباشر لواجهة تحديد الكمية
    if (mounted) {
      await _showQuantitySheet(matched, stock);
    }
  }

  Future<void> _showQuantitySheet(
    VehicleStockRow row,
    List<VehicleStockRow> allStock,
  ) async {
    final existingIndex = _lines.indexWhere(
      (l) => l.productId == row.productId,
    );
    final existingQty = existingIndex >= 0 ? _lines[existingIndex].quantity : 0;
    final initialQty = existingQty > 0 ? existingQty : 1;
    final initialPrice = existingIndex >= 0
        ? _lines[existingIndex].price
        : row.defaultPrice;

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _QuantitySelectorSheet(
        row: row,
        existingQty: existingQty,
        initialQty: initialQty,
        initialPrice: initialPrice,
      ),
    );

    if (result == null || !mounted) return;

    final confirmedQty = result['quantity'] as int;
    final confirmedPrice = result['price'] as double;
    final scanNext = result['scanNext'] as bool? ?? false;

    setState(() {
      if (confirmedQty <= 0) {
        if (existingIndex >= 0) {
          _lines.removeAt(existingIndex);
        }
      } else {
        if (existingIndex >= 0) {
          _lines[existingIndex].quantity = confirmedQty;
          _lines[existingIndex].price = confirmedPrice;
        } else {
          _lines.add(
            _Line(
              productId: row.productId,
              name: row.productName,
              sku: row.sku,
              barcode: row.barcode,
              imageUrl: row.imageUrl,
              price: confirmedPrice,
              available: row.quantity,
              quantity: confirmedQty,
            ),
          );
        }
      }
    });

    HapticFeedback.lightImpact();
    if (mounted) {
      AppFeedback.success(
        context,
        'تم تعيين كمية ${row.productName}: $confirmedQty',
      );
    }

    if (scanNext && mounted) {
      await Future.delayed(const Duration(milliseconds: 250));
      if (mounted) {
        await _scanAndPickQuantity(allStock);
      }
    }
  }

  void _decreaseStockItem(VehicleStockRow row) {
    HapticFeedback.lightImpact();
    final existing = _lines.where((l) => l.productId == row.productId).toList();
    if (existing.isEmpty) return;
    setState(() {
      if (existing.first.quantity > 1) {
        existing.first.quantity -= 1;
      } else {
        _lines.remove(existing.first);
      }
    });
  }

  Future<void> _openProductPicker(List<VehicleStockRow> stock) async {
    final rows = stock.where((r) => r.quantity > 0).toList();
    if (rows.isEmpty) {
      AppFeedback.info(context, 'لا يوجد مخزون متاح في السيارة');
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => _ProductPicker(
          stock: rows,
          lines: _lines,
          onAdd: (row) {
            _addStockItem(row);
            setSheetState(() {});
          },
          onDecrease: (row) {
            _decreaseStockItem(row);
            setSheetState(() {});
          },
        ),
      ),
    );
    setState(() {});
  }

  Future<void> _save({
    required bool thenApprove,
    bool forceOffline = false,
  }) async {
    if (_shop == null) {
      AppFeedback.info(context, 'اختر المحل أولاً');
      return;
    }
    if (_lines.isEmpty) {
      AppFeedback.info(context, 'أضف صنفاً واحداً على الأقل');
      return;
    }
    if (_discountValue > _subtotal) {
      AppFeedback.info(context, 'الخصم أكبر من المجموع الفرعي');
      return;
    }

    setState(() => _busy = true);
    final sales = ref.read(salesRepositoryProvider);
    String? routeId;

    try {
      routeId = await _resolveRouteId();
      if (!widget.isEditing && routeId == null) {
        throw AppException('لا توجد رحلة مفتوحة لإنشاء الفاتورة');
      }

      if (forceOffline && !widget.isEditing && routeId != null) {
        await _saveAsOfflineDraft(
          routeId: routeId,
          thenApprove: thenApprove,
          explicit: true,
        );
        return;
      }

      final items = _lines
          .map(
            (l) => {
              'product_id': l.productId,
              'quantity': l.quantity,
              'unit_price': l.price,
            },
          )
          .toList();

      final currentRate = ref.read(usdSypRateProvider).valueOrNull;
      final effectiveRate =
          (_editingInvoice?.exchangeRate != null &&
              _editingInvoice!.exchangeRate! > 0)
          ? _editingInvoice!.exchangeRate
          : currentRate;

      final invoiceId = await sales.saveInvoice(
        invoiceId: widget.invoiceId,
        shopId: _shop!.id,
        routeId: routeId,
        discount: _discountValue,
        paymentStatus: _payment.db,
        paidAmount: _paidValue,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        adminNote: _adminNote.text.trim().isEmpty
            ? null
            : _adminNote.text.trim(),
        currency: _currency,
        exchangeRate: effectiveRate,
        items: items,
      );

      if (_isEditingApproved) {
        if (mounted) {
          AppFeedback.success(context, 'تم حفظ تعديلات الفاتورة');
        }
        ref.invalidate(myContextProvider);
        ref.invalidate(invoiceDetailProvider(invoiceId));
        ref.invalidate(pendingInvoicesProvider);
        ref.invalidate(allInvoicesProvider);
        ref.invalidate(centralStockProvider);
      } else if (thenApprove) {
        final result = await sales.approveInvoice(invoiceId);
        final invoiceNumber = result['invoice_number'];
        if (mounted) {
          AppFeedback.success(
            context,
            'تم اعتماد الفاتورة ${invoiceNumber == null ? '' : '#$invoiceNumber'}',
          );
        }
        ref.invalidate(myContextProvider);
        await _maybePrint(invoiceId);
      } else {
        if (mounted) AppFeedback.success(context, 'تم حفظ المسودة');
      }

      ref.invalidate(myInvoicesProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (!widget.isEditing && routeId != null && isNetworkError(e)) {
        await _saveAsOfflineDraft(
          routeId: routeId,
          thenApprove: thenApprove,
          explicit: false,
        );
        return;
      }
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveAsOfflineDraft({
    required String routeId,
    required bool thenApprove,
    required bool explicit,
  }) async {
    final userId = ref.read(currentProfileProvider)?.id ?? '';
    final draft = OfflineInvoiceDraft(
      localId: 'local_${DateTime.now().microsecondsSinceEpoch}',
      userId: userId,
      shopId: _shop!.id,
      shopName: _shop!.name,
      routeId: routeId,
      discount: _discountValue,
      paymentStatus: _payment.db,
      paidAmount: _paidValue,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      thenApprove: thenApprove,
      createdAt: DateTime.now(),
      items: _lines
          .map(
            (l) => {
              'product_id': l.productId,
              'product_name': l.name,
              'quantity': l.quantity,
              'unit_price': l.price,
            },
          )
          .toList(),
    );

    await ref.read(offlineDraftsProvider.notifier).addDraft(draft);
    if (mounted) {
      AppFeedback.info(
        context,
        explicit
            ? 'تم حفظ الفاتورة كمسودة محلية — يمكنك رفعها لاحقاً من «فواتيري»'
            : 'لا يوجد نت — تم حفظ الفاتورة كمسودة محلية وستُرفع عند توفر الاتصال',
      );
      context.pop();
    }
  }

  Future<void> _maybePrint(String invoiceId) async {
    final invoice = await ref
        .read(salesRepositoryProvider)
        .getInvoice(invoiceId);
    if (invoice == null || !mounted) return;

    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            AppIconTile(icon: Icons.receipt_long_outlined, size: 36),
            SizedBox(width: 10),
            Text('طباعة الفاتورة'),
          ],
        ),
        content: Text(
          'تم اعتماد الفاتورة ${invoice.numberLabel} بنجاح.\nهل تريد معاينة الفاتورة قبل الطباعة أو الطباعة مباشرة؟',
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('later'),
            child: const Text('لاحقاً'),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => Navigator.of(ctx).pop('preview'),
                icon: const Icon(Icons.preview_outlined, size: 18),
                label: const Text('معاينة قبل الطباعة'),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.of(ctx).pop('print'),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const Text('طباعة'),
              ),
            ],
          ),
        ],
      ),
    );

    if (!mounted || choice == null || choice == 'later') return;

    if (choice == 'preview') {
      await showInvoicePreviewDialog(context, ref, invoice);
    } else if (choice == 'print') {
      await printInvoiceWithFeedback(context, ref, invoice);
    }
  }

  void _previewDraft(String? vehicleId) {
    if (_lines.isEmpty) {
      AppFeedback.error(context, 'أضف صنفاً واحداً على الأقل للمعاينة');
      return;
    }
    final user = ref.read(currentProfileProvider);
    final ctx = ref.read(myContextProvider).valueOrNull;

    final draftInvoice = Invoice(
      id: widget.invoiceId ?? 'draft',
      invoiceNumber: null,
      routeId: ctx?.route?.id,
      vehicleId: vehicleId ?? ctx?.vehicle?.id,
      distributorId: user?.id ?? '',
      shopId: _shop?.id ?? '',
      status: InvoiceStatus.draft,
      subtotal: _subtotal,
      discount: _discountValue,
      total: _total,
      paymentStatus: _payment,
      paidAmount: _paidValue,
      remainingAmount: (_total - _paidValue).clamp(0, _total),
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      currency: _currency,
      exchangeRate:
          _editingInvoice?.exchangeRate ??
          ref.read(usdSypRateProvider).valueOrNull,
      createdAt: DateTime.now(),
      shopName: _shop?.name ?? 'معاينة تجريبية',
      distributorName: user?.fullName ?? 'المندوب',
      vehicleName: null,
      vehiclePlate: null,
      routeName: ctx?.route?.name,
      items: [
        for (var i = 0; i < _lines.length; i++)
          InvoiceItem(
            id: 'item_$i',
            invoiceId: widget.invoiceId ?? 'draft',
            productId: _lines[i].productId,
            productName: _lines[i].name,
            sku: _lines[i].sku,
            quantity: _lines[i].quantity,
            unitPrice: _lines[i].price,
            lineTotal: _lines[i].total,
          ),
      ],
    );

    showInvoicePreviewDialog(context, ref, draftInvoice);
  }

  Future<String?> _resolveRouteId() async {
    if (widget.isEditing) {
      final inv = ref
          .read(invoiceDetailProvider(widget.invoiceId!))
          .valueOrNull;
      return inv?.routeId;
    }
    final ctx = ref.read(myContextProvider).valueOrNull;
    if (ctx?.route?.id != null) return ctx!.route!.id;
    final userId = ref.read(currentProfileProvider)?.id;
    if (userId != null) {
      return ref.read(offlineInvoiceServiceProvider).loadCachedRouteId(userId);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEditing) {
      final detail = ref.watch(invoiceDetailProvider(widget.invoiceId!));
      return detail.when(
        loading: () => _frame(const LoadingView()),
        error: (e, _) => _frame(
          ErrorView(
            message: describeError(e),
            onRetry: () =>
                ref.invalidate(invoiceDetailProvider(widget.invoiceId!)),
          ),
        ),
        data: (invoice) {
          if (invoice == null) {
            return _frame(const EmptyState(message: 'الفاتورة غير موجودة'));
          }
          if (!_prefilled) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => setState(() => _prefill(invoice)),
            );
            return _frame(const LoadingView());
          }
          return _buildEditor(
            routeId: invoice.routeId,
            vehicleId: invoice.vehicleId,
          );
        },
      );
    }

    final ctxAsync = ref.watch(myContextProvider);
    return ctxAsync.when(
      loading: () => _frame(
        const LoadingView(message: 'جاري تحميل بيانات رحلة التوزيع...'),
      ),
      error: (e, _) => _frame(
        ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(myContextProvider),
        ),
      ),
      data: (ctx) {
        if (!ctx.hasOpenRoute) {
          final profile = ref.watch(currentProfileProvider);
          return _buildNoRouteScaffold(context, ref, ctx, profile);
        }
        return _buildEditor(routeId: ctx.route!.id, vehicleId: ctx.vehicle?.id);
      },
    );
  }

  Widget _frame(Widget child) => Scaffold(
    appBar: AppBar(
      title: Text(widget.isEditing ? 'تعديل فاتورة' : 'فاتورة جديدة'),
    ),
    body: child,
  );

  Widget _buildNoRouteScaffold(
    BuildContext context,
    WidgetRef ref,
    dynamic ctx,
    dynamic profile,
  ) {
    final isAdmin = profile?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'تعديل فاتورة' : 'فاتورة جديدة'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.ofSurface(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.ofBorder(context)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow.withValues(alpha: 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color:
                        (isAdmin
                                ? AppColors.ofInfo(context)
                                : AppColors.ofWarning(context))
                            .withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isAdmin
                        ? Icons.admin_panel_settings_outlined
                        : Icons.alt_route_rounded,
                    size: 38,
                    color: isAdmin
                        ? AppColors.ofInfo(context)
                        : AppColors.ofWarning(context),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  isAdmin ? 'حساب إدارة النظام' : 'لا توجد رحلة توزيع نشطة',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  isAdmin
                      ? 'أنت مسجّل كمدير نظام. إصدار فواتير البيع الميدانية وخصم المخزون مرتبط بمركبات ورحلات المندوبين اليومية.\n\nيمكنك مراجعة واعتماد وتعديل كافة الفواتير من قائمة الفواتير.'
                      : 'لإصدار فواتير بيع وخصم المنتجات من مخزون السيارة، يجب بدء رحلة التوزيع اليومية أولاً لربط الفاتورة بنشاطك.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.ofMuted(context),
                    height: 1.55,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                if (!isAdmin) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => _startRouteFromEditor(context, ref),
                      icon: const Icon(Icons.play_arrow_rounded, size: 22),
                      label: Text(
                        'بدء رحلة التوزيع الآن',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else ...[
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => context.go('/orders'),
                      icon: const Icon(Icons.receipt_long_outlined, size: 20),
                      label: Text(
                        'الانتقال إلى قائمة الفواتير',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => context.pop(),
                    child: const Text('العودة للرئيسية'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _startRouteFromEditor(
    BuildContext context,
    WidgetRef ref,
  ) async {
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
      if (!mounted) return;
      ref.invalidate(myContextProvider);
      ref.read(trackingControllerProvider.notifier).start(routeId);
      if (context.mounted) {
        AppFeedback.success(
          context,
          'تم بدء الرحلة. يمكنك إصدار الفاتورة الآن',
        );
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Widget _buildEditor({String? routeId, String? vehicleId}) {
    ref.watch(shopsProvider);
    final stockAsync = vehicleId != null
        ? ref.watch(vehicleStockProvider(vehicleId))
        : (widget.isEditing
            ? ref.watch(centralStockProvider).whenData(
                  (rows) => rows
                      .map(
                        (r) => VehicleStockRow(
                          id: r.product.id,
                          vehicleId: '',
                          productId: r.product.id,
                          quantity: r.quantity,
                          productName: r.product.name,
                          minStock: r.product.minStock,
                          defaultPrice: r.product.defaultPrice,
                          discountPrice: r.product.discountPrice,
                          sku: r.product.sku,
                          barcode: r.product.barcode,
                          imageUrl: r.product.imageUrl,
                          model3dUrl: r.product.model3dUrl,
                          category: r.product.category,
                          updatedAt: r.updatedAt,
                        ),
                      )
                      .toList(),
                )
            : const AsyncValue<List<VehicleStockRow>>.data([]));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'تعديل فاتورة' : 'فاتورة جديدة'),
        actions: [
          if (!widget.isEditing)
            IconButton(
              tooltip: 'حفظ كمسودة محلية (بدون نت)',
              icon: const Icon(Icons.cloud_off_rounded),
              onPressed: _busy
                  ? null
                  : () => _save(thenApprove: false, forceOffline: true),
            ),
          IconButton(
            tooltip: 'معاينة شكل الفاتورة قبل الاعتماد',
            icon: const Icon(Icons.preview_outlined),
            onPressed: () => _previewDraft(vehicleId),
          ),
        ],
      ),
      body: stockAsync.when(
        loading: () =>
            const LoadingView(message: 'جاري تحميل مخزون السيارة...'),
        error: (e, _) => ErrorView(message: describeError(e)),
        data: (rawStock) {
          final stock = _effectiveStock(rawStock);
          if (_isEditingApproved) {
            final availMap = {for (final r in stock) r.productId: r.quantity};
            for (final l in _lines) {
              final avail = availMap[l.productId];
              if (avail != null) {
                l.available = avail;
              }
            }
          }
          return Column(
          children: [
            // الشريط العلوي الثابت لاختيار المحل والإضافة اليدوية
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                color: AppColors.ofSurface(context),
                border: Border(
                  bottom: BorderSide(color: AppColors.ofBorder(context)),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadow.withValues(alpha: 0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _ShopSelector(
                          shop: _shop,
                          isAutoSelected: _isAutoSelected,
                          isOpen: _isShopDropdownOpen,
                          distance: _distanceToShop,
                          onTap: () {
                            setState(() {
                              _isShopDropdownOpen = !_isShopDropdownOpen;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 48,
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.ofPrimarySoft(context),
                            foregroundColor: AppColors.ofPrimaryText(context),
                            backgroundBuilder: AppTheme.flatButtonBackground,
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            if (_isShopDropdownOpen) {
                              setState(() => _isShopDropdownOpen = false);
                            }
                            _openProductPicker(stock);
                          },
                          icon: Icon(Icons.playlist_add_rounded, size: 18),
                          label: Text(
                            'إضافة يدوية',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: _isShopDropdownOpen
                        ? _ShopDropdownPanel(
                            shops:
                                ref.watch(shopsProvider).valueOrNull ??
                                const [],
                            userPosition: _userPosition,
                            selectedShopId: _shop?.id,
                            onSelect: (picked) {
                              setState(() {
                                _shop = picked;
                                _isAutoSelected = false;
                                _isShopDropdownOpen = false;
                                if (_userPosition != null &&
                                    picked.hasLocation) {
                                  _distanceToShop = Geolocator.distanceBetween(
                                    _userPosition!.latitude,
                                    _userPosition!.longitude,
                                    picked.latitude!,
                                    picked.longitude!,
                                  );
                                } else {
                                  _distanceToShop = null;
                                }
                              });
                            },
                            onClose: () =>
                                setState(() => _isShopDropdownOpen = false),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (_isShopDropdownOpen && n is ScrollUpdateNotification) {
                    setState(() => _isShopDropdownOpen = false);
                  }
                  return false;
                },
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  children: [
                    SectionTitle(
                      'الأصناف (${_lines.length})',
                      icon: Icons.inventory_2_outlined,
                    ),
                    const SizedBox(height: 4),
                    if (_lines.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: AppColors.ofSurface(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.ofBorder(context),
                            ),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.1,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.add_shopping_cart_outlined,
                                  size: 26,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'لا توجد أصناف في الفاتورة بعد',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ofTextPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                stock.isEmpty
                                    ? 'لا يوجد مخزون متاح في سيارتك حالياً'
                                    : 'المخزون المتاح في سيارتك: ${stock.where((r) => r.quantity > 0).length} صنف جاهز للبيع',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.ofMuted(context),
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Column(
                        children: [
                          for (final line in _lines)
                            _LineEditor(
                              key: ValueKey(line.productId),
                              line: line,
                              priceVersion: _priceSyncVersion,
                              onChanged: () => setState(() {}),
                              onRemove: () {
                                HapticFeedback.lightImpact();
                                setState(() => _lines.remove(line));
                              },
                            ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    _PaymentSection(
                      payment: _payment,
                      currency: _currency,
                      usdSypRate:
                          _editingInvoice?.exchangeRate ??
                          ref.watch(usdSypRateProvider).valueOrNull,
                      paid: _paid,
                      total: _total,
                      paidValue: _paidValue,
                      notes: _notes,
                      adminNote: _adminNote,
                      onPaymentChanged: (p) => setState(() => _payment = p),
                      onCurrencyChanged: (c) => setState(() => _currency = c),
                      onPaidChanged: () => setState(() {}),
                    ),
                  ],
                ),
              ),
            ),
            // الشريط السفلي: المجاميع المصغرة + أزرار الإجراءات
            Container(
              decoration: BoxDecoration(
                color: AppColors.ofSurface(context),
                border: Border(
                  top: BorderSide(color: AppColors.ofBorder(context)),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadow.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _AutoOffersStrip(
                      lines: _lines,
                      shop: _shop,
                      currentDiscount: _discountValue,
                      onApply: (updatedPrices, suggestedDiscount, summaryNote) {
                        setState(() {
                          for (final l in _lines) {
                            final p = updatedPrices[l.productId];
                            if (p != null) l.price = p;
                          }
                          if (updatedPrices.isNotEmpty) {
                            _priceSyncVersion++;
                          }
                          if (suggestedDiscount > 0) {
                            _discount.text = Fmt.formatClean(suggestedDiscount);
                          }
                        });
                        if (mounted) {
                          AppFeedback.success(
                            context,
                            summaryNote ?? 'تم تطبيق العروض والحسومات تلقائياً',
                          );
                        }
                      },
                    ),
                    _CompactTotalsRow(
                      subtotal: _subtotal,
                      discountValue: _discountValue,
                      total: _total,
                      currency: _currency,
                      discountController: _discount,
                      onDiscountChanged: () => setState(() {}),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (!_isEditingApproved) ...[
                          Expanded(
                            flex: 4,
                            child: SizedBox(
                              height: 38,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  side: BorderSide(
                                    color: AppColors.ofBorder(context),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: _busy
                                    ? null
                                    : () => _save(thenApprove: false),
                                child: Text(
                                  'حفظ مسودة',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ofTextPrimary(context),
                                  ),
                                  maxLines: 1,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          flex: 5,
                          child: SizedBox(
                            height: 38,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                elevation: 1,
                              ),
                              onPressed: () => _scanAndPickQuantity(stock),
                              icon: Icon(
                                Icons.qr_code_scanner_rounded,
                                size: 17,
                              ),
                              label: Text(
                                'مسح باركود',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: _isEditingApproved ? 5 : 4,
                          child: SizedBox(
                            height: 38,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.success,
                                backgroundBuilder:
                                    AppTheme.flatButtonBackground,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                elevation: 1,
                              ),
                              onPressed: _busy
                                  ? null
                                  : () => _save(thenApprove: true),
                              icon: _busy
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.white,
                                      ),
                                    )
                                  : Icon(
                                      _isEditingApproved
                                          ? Icons.save_outlined
                                          : Icons.check_circle_outline,
                                      size: 16,
                                    ),
                              label: Text(
                                _isEditingApproved ? 'حفظ التعديلات' : 'اعتماد',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
        },
      ),
    );
  }
}

class _ShopSelector extends StatelessWidget {
  const _ShopSelector({
    required this.shop,
    required this.onTap,
    this.isAutoSelected = false,
    this.isOpen = false,
    this.distance,
  });

  final Shop? shop;
  final VoidCallback onTap;
  final bool isAutoSelected;
  final bool isOpen;
  final double? distance;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.ofSurface(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isOpen
                ? AppColors.primary
                : (shop == null
                      ? AppColors.primary
                      : (isAutoSelected
                            ? AppColors.ofSuccess(
                                context,
                              ).withValues(alpha: 0.6)
                            : AppColors.ofBorder(context))),
            width: (isOpen || shop == null || isAutoSelected) ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color:
                    (isAutoSelected
                            ? AppColors.ofSuccess(context)
                            : AppColors.primary)
                        .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(
                Icons.storefront_outlined,
                size: 16,
                color: isAutoSelected
                    ? AppColors.ofSuccess(context)
                    : AppColors.primary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          shop?.name ?? 'اختر المحل',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: shop == null
                                ? AppColors.primary
                                : AppColors.ofTextPrimary(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isAutoSelected) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.ofSuccess(
                              context,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'الأقرب',
                            style: TextStyle(
                              color: AppColors.ofSuccess(context),
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    shop != null
                        ? [
                            if (shop!.area != null) shop!.area!,
                            if (distance != null)
                              distance! < 1000
                                  ? '${distance!.round()} م'
                                  : '${(distance! / 1000).toStringAsFixed(1)} كم',
                          ].join(' · ')
                        : (isOpen
                              ? 'اختر من القائمة أدناه'
                              : 'انقر لفتح القائمة المنسدلة'),
                    style: TextStyle(
                      fontSize: 10,
                      color: isAutoSelected
                          ? AppColors.ofSuccess(context)
                          : (isOpen
                                ? AppColors.primary
                                : AppColors.ofMuted(context)),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down,
              color: isOpen ? AppColors.primary : AppColors.ofMuted(context),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _LineEditor extends StatelessWidget {
  const _LineEditor({
    super.key,
    required this.line,
    required this.onChanged,
    required this.onRemove,
    this.priceVersion = 0,
  });

  final _Line line;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final int priceVersion;

  @override
  Widget build(BuildContext context) {
    final overStock = line.quantity > line.available;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: overStock
              ? AppColors.ofDanger(context)
              : AppColors.ofBorder(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppProductThumbnail(
                imageUrl: line.imageUrl,
                size: 26,
                borderRadius: 6,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    Text(
                      [
                        if ((line.sku ?? '').trim().isNotEmpty)
                          'رمز: ${line.sku!.trim()}',
                        if ((line.barcode ?? '').isNotEmpty)
                          'بار: ${line.barcode}',
                        'متوفر: ${line.available}',
                        if (overStock) 'يتجاوز المتوفر',
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 10,
                        color: overStock
                            ? AppColors.ofDanger(context)
                            : AppColors.ofMuted(context),
                        fontWeight: overStock
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onRemove,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.close,
                    size: 16,
                    color: AppColors.ofMuted(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              _QtyStepper(
                value: line.quantity,
                onChanged: (v) {
                  line.quantity = v < 1 ? 1 : v;
                  onChanged();
                },
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 75,
                height: 28,
                child: TextFormField(
                  key: ValueKey('price-${line.productId}-$priceVersion'),
                  initialValue: Fmt.formatClean(line.price),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 5,
                    ),
                    prefixText: 'س: ',
                    prefixStyle: TextStyle(
                      fontSize: 10,
                      color: AppColors.ofMuted(context),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(
                        color: AppColors.ofBorder(context),
                      ),
                    ),
                  ),
                  onChanged: (v) {
                    line.price = Fmt.toDouble(v.trim()) ?? 0;
                    onChanged();
                  },
                ),
              ),
              const Spacer(),
              Text(
                Fmt.moneyWithCurrency(line.total),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ofTextPrimary(context),
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  const _QtyStepper({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.ofBorder(context)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(Icons.remove, () => onChanged(value - 1)),
          Container(
            constraints: const BoxConstraints(minWidth: 26),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: AppColors.ofTextPrimary(context),
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _btn(Icons.add, () => onChanged(value + 1)),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, VoidCallback onTap) => InkWell(
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    borderRadius: BorderRadius.circular(4),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: Icon(icon, size: 14, color: AppColors.primary),
    ),
  );
}

class _CompactTotalsRow extends StatelessWidget {
  const _CompactTotalsRow({
    required this.subtotal,
    required this.discountValue,
    required this.total,
    required this.currency,
    required this.discountController,
    required this.onDiscountChanged,
  });

  final double subtotal;
  final double discountValue;
  final double total;
  final AppCurrency currency;
  final TextEditingController discountController;
  final VoidCallback onDiscountChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.ofBg(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppColors.ofBorder(context).withValues(alpha: 0.7),
        ),
      ),
      child: Row(
        children: [
          // المجموع الفرعي
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'المجموع',
                style: TextStyle(
                  fontSize: 9.5,
                  color: AppColors.ofMuted(context),
                ),
              ),
              Text(
                Fmt.money(subtotal),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ofTextPrimary(context),
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          Container(height: 22, width: 1, color: AppColors.ofBorder(context)),
          const SizedBox(width: 8),

          // الخصم
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'الخصم',
                style: TextStyle(
                  fontSize: 9.5,
                  color: AppColors.ofMuted(context),
                ),
              ),
              SizedBox(
                width: 58,
                height: 20,
                child: TextField(
                  controller: discountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: discountValue > 0
                        ? AppColors.ofDanger(context)
                        : AppColors.ofTextPrimary(context),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    hintText: '0',
                  ),
                  onChanged: (_) => onDiscountChanged(),
                ),
              ),
            ],
          ),

          const Spacer(),
          Container(height: 22, width: 1, color: AppColors.ofBorder(context)),
          const SizedBox(width: 8),

          // الإجمالي
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'الإجمالي الصافي',
                style: TextStyle(
                  fontSize: 9.5,
                  color: AppColors.ofMuted(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
              Consumer(
                builder: (context, ref, _) {
                  final rate = ref.watch(usdSypRateProvider).valueOrNull ?? 0;
                  final useSyp = currency.isSyp && rate > 0;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        useSyp
                            ? Fmt.moneySyp(total, rate)
                            : Fmt.moneyWithCurrency(total),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: AppColors.ofSuccess(context),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (rate > 0)
                        Text(
                          useSyp
                              ? Fmt.moneyWithCurrency(total)
                              : Fmt.moneySyp(total, rate),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuantitySelectorSheet extends StatefulWidget {
  const _QuantitySelectorSheet({
    required this.row,
    required this.existingQty,
    required this.initialQty,
    required this.initialPrice,
  });

  final VehicleStockRow row;
  final int existingQty;
  final int initialQty;
  final double initialPrice;

  @override
  State<_QuantitySelectorSheet> createState() => _QuantitySelectorSheetState();
}

class _QuantitySelectorSheetState extends State<_QuantitySelectorSheet> {
  late int _qty;
  late double _price;
  late TextEditingController _qtyCtrl;

  @override
  void initState() {
    super.initState();
    _qty = widget.initialQty.clamp(1, widget.row.quantity);
    _price = widget.initialPrice;
    _qtyCtrl = TextEditingController(text: '$_qty');
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  void _setQty(int val) {
    final clamped = val.clamp(1, widget.row.quantity);
    setState(() {
      _qty = clamped;
      _qtyCtrl.text = '$clamped';
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = _qty * _price;
    final isMax = _qty >= widget.row.quantity;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.ofBorder(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // بطاقة الصنف
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.ofBg(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.ofBorder(context)),
                ),
                child: Row(
                  children: [
                    AppProductThumbnail(
                      imageUrl: widget.row.imageUrl,
                      size: 42,
                      borderRadius: 8,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.row.productName,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ofTextPrimary(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if ((widget.row.barcode ?? '').isNotEmpty)
                                'بار: ${widget.row.barcode}',
                              'متوفر: ${widget.row.quantity}',
                              Fmt.moneyWithCurrency(_price),
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.ofMuted(context),
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.existingQty > 0) ...[
                const SizedBox(height: 6),
                Text(
                  'الصنف مضاف مسبقاً للفاتورة (الكمية الحالية: ${widget.existingQty})',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 12),

              // وحدة التحكم بالكمية
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 6,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.ofSurface(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.ofBorder(context)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // زر الإنقاص
                    IconButton.filledTonal(
                      icon: const Icon(Icons.remove, size: 20),
                      onPressed: _qty > 1 ? () => _setQty(_qty - 1) : null,
                      style: IconButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),

                    // حقل الكمية
                    SizedBox(
                      width: 70,
                      child: TextField(
                        controller: _qtyCtrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: AppColors.ofTextPrimary(context),
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          isDense: true,
                        ),
                        onChanged: (val) {
                          final parsed = int.tryParse(val.trim());
                          if (parsed != null) {
                            final clamped = parsed.clamp(
                              1,
                              widget.row.quantity,
                            );
                            setState(() => _qty = clamped);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 16),

                    // زر الزيادة
                    IconButton.filledTonal(
                      icon: const Icon(Icons.add, size: 20),
                      onPressed: !isMax ? () => _setQty(_qty + 1) : null,
                      style: IconButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // خيارات سريعة للكميات
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final q in [1, 2, 5, 10, 12, 24])
                      if (q <= widget.row.quantity)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ActionChip(
                            label: Text('+$q'),
                            labelStyle: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _qty == q
                                  ? AppColors.primary
                                  : AppColors.ofTextPrimary(context),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            onPressed: () => _setQty(q),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                    ActionChip(
                      label: Text('الكل (${widget.row.quantity})'),
                      labelStyle: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      onPressed: () => _setQty(widget.row.quantity),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // الإجمالي المحسوب
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.ofBg(context),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'إجمالي الصنف:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ofMuted(context),
                      ),
                    ),
                    Text(
                      Fmt.moneyWithCurrency(total),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ofTextPrimary(context),
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // أزرار الحفظ
              Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop({
                          'quantity': _qty,
                          'price': _price,
                          'scanNext': false,
                        });
                      },
                      icon: const Icon(Icons.check, size: 18),
                      label: Text(
                        'تأكيد وإضافة',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 5,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop({
                          'quantity': _qty,
                          'price': _price,
                          'scanNext': true,
                        });
                      },
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 17),
                      label: Text(
                        'تأكيد ومسح آخر',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentSection extends StatelessWidget {
  const _PaymentSection({
    required this.payment,
    required this.currency,
    required this.usdSypRate,
    required this.paid,
    required this.total,
    required this.paidValue,
    required this.notes,
    required this.adminNote,
    required this.onPaymentChanged,
    required this.onCurrencyChanged,
    required this.onPaidChanged,
  });

  final PaymentStatus payment;
  final AppCurrency currency;
  final double? usdSypRate;
  final TextEditingController paid;
  final double total;
  final double paidValue;
  final TextEditingController notes;
  final TextEditingController adminNote;
  final ValueChanged<PaymentStatus> onPaymentChanged;
  final ValueChanged<AppCurrency> onCurrencyChanged;
  final VoidCallback onPaidChanged;

  @override
  Widget build(BuildContext context) {
    final remaining = (total - paidValue).clamp(0.0, total);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.ofBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // اختيار عملة الفاتورة (دولار أو سوري)
          Row(
            children: [
              Icon(
                Icons.currency_exchange_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'عملة الفاتورة',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ofTextPrimary(context),
                ),
              ),
              const Spacer(),
              SegmentedButton<AppCurrency>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                segments: const [
                  ButtonSegment(
                    value: AppCurrency.usd,
                    label: Text('دولار (\$)'),
                  ),
                  ButtonSegment(
                    value: AppCurrency.syp,
                    label: Text('سوري (ل.س)'),
                  ),
                ],
                selected: {currency},
                onSelectionChanged: (sel) => onCurrencyChanged(sel.first),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // شريط أزرار حالة الدفع
          Row(
            children: [
              _buildStatusButton(
                context,
                status: PaymentStatus.paid,
                label: 'مدفوعة',
                icon: Icons.check_circle_outline_rounded,
                activeColor: AppColors.ofSuccess(context),
              ),
              const SizedBox(width: 6),
              _buildStatusButton(
                context,
                status: PaymentStatus.partial,
                label: 'مدفوعة جزئياً',
                icon: Icons.timelapse_rounded,
                activeColor: AppColors.ofInfo(context),
              ),
              const SizedBox(width: 6),
              _buildStatusButton(
                context,
                status: PaymentStatus.unpaid,
                label: 'غير مدفوعة',
                icon: Icons.cancel_outlined,
                activeColor: AppColors.ofWarning(context),
              ),
            ],
          ),

          // تفاصيل الدفع الجزئي في حال تفعيله
          if (payment == PaymentStatus.partial) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 5,
                  child: SizedBox(
                    height: 38,
                    child: TextField(
                      controller: paid,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                      onChanged: (_) => onPaidChanged(),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        labelText: 'المدفوع',
                        labelStyle: TextStyle(fontSize: 11),
                        suffixText: '\$',
                        suffixStyle: TextStyle(
                          fontSize: 11,
                          color: AppColors.ofMuted(context),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: AppColors.ofBorder(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppColors.ofDanger(
                        context,
                      ).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.ofDanger(
                          context,
                        ).withValues(alpha: 0.25),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'المتبقي:',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.ofDanger(context),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          Fmt.moneyInCurrency(
                            remaining,
                            currency: currency,
                            usdSypRate: usdSypRate,
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.ofDanger(context),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 8),

          // حقل الملاحظات المدمج والمصغر
          SizedBox(
            height: 38,
            child: TextField(
              controller: notes,
              style: TextStyle(fontSize: 12.5),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'ملاحظات على الفاتورة (اختياري)...',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: AppColors.ofMuted(context),
                ),
                prefixIcon: Icon(
                  Icons.edit_note_rounded,
                  size: 18,
                  color: AppColors.ofMuted(context),
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 32,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                filled: true,
                fillColor: AppColors.ofBg(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.ofBorder(context)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.ofBorder(context)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.primary, width: 1.2),
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),

          // حقل ملاحظة سرية للأدمن فقط
          SizedBox(
            height: 38,
            child: TextField(
              controller: adminNote,
              style: TextStyle(fontSize: 12.5),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'ملاحظة للأدمن فقط (لا يراها سوى الأدمن)...',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: AppColors.ofMuted(context),
                ),
                prefixIcon: Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 32,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                filled: true,
                fillColor: AppColors.primary.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.25),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.25),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.primary, width: 1.2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusButton(
    BuildContext context, {
    required PaymentStatus status,
    required String label,
    required IconData icon,
    required Color activeColor,
  }) {
    final isSelected = payment == status;
    return Expanded(
      child: Material(
        color: isSelected
            ? activeColor.withValues(alpha: 0.12)
            : AppColors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onPaymentChanged(status);
          },
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected ? activeColor : AppColors.ofBorder(context),
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: isSelected ? activeColor : AppColors.ofMuted(context),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isSelected
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: isSelected
                          ? activeColor
                          : AppColors.ofMuted(context),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

// ============================================================
//  منتقيات (منبثقة)
// ============================================================

class _ShopDropdownPanel extends StatefulWidget {
  const _ShopDropdownPanel({
    required this.shops,
    required this.onSelect,
    required this.onClose,
    this.userPosition,
    this.selectedShopId,
  });

  final List<Shop> shops;
  final ValueChanged<Shop> onSelect;
  final VoidCallback onClose;
  final Position? userPosition;
  final String? selectedShopId;

  @override
  State<_ShopDropdownPanel> createState() => _ShopDropdownPanelState();
}

class _ShopDropdownPanelState extends State<_ShopDropdownPanel> {
  final _searchCtrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final term = _q.trim().toLowerCase();
    var list = term.isEmpty
        ? List<Shop>.from(widget.shops)
        : widget.shops
              .where(
                (s) =>
                    s.name.toLowerCase().contains(term) ||
                    (s.area ?? '').toLowerCase().contains(term) ||
                    (s.phone ?? '').toLowerCase().contains(term),
              )
              .toList();

    final distances = <String, double?>{};
    if (widget.userPosition != null) {
      for (final s in list) {
        if (s.hasLocation) {
          distances[s.id] = Geolocator.distanceBetween(
            widget.userPosition!.latitude,
            widget.userPosition!.longitude,
            s.latitude!,
            s.longitude!,
          );
        }
      }
      list.sort((a, b) {
        final da = distances[a.id];
        final db = distances[b.id];
        if (da != null && db != null) return da.compareTo(db);
        if (da != null) return -1;
        if (db != null) return 1;
        return 0;
      });
    }

    final nearestShopId = list.isNotEmpty && distances[list.first.id] != null
        ? list.first.id
        : null;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _q = v),
                    style: TextStyle(fontSize: 12.5),
                    decoration: InputDecoration(
                      hintText: 'ابحث باسم المحل أو المنطقة...',
                      hintStyle: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.ofMuted(context),
                      ),
                      prefixIcon: Icon(
                        Icons.search,
                        size: 18,
                        color: AppColors.ofMuted(context),
                      ),
                      suffixIcon: _q.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 16),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _q = '');
                              },
                            )
                          : null,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      filled: true,
                      fillColor: AppColors.ofBg(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: AppColors.ofBorder(context),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: AppColors.ofBorder(context),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: widget.onClose,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 38,
                  width: 38,
                  decoration: BoxDecoration(
                    color: AppColors.ofBg(context),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.ofBorder(context)),
                  ),
                  child: Icon(
                    Icons.close,
                    size: 18,
                    color: AppColors.ofMuted(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: list.isEmpty
                ? Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'لا توجد نتائج',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.ofMuted(context),
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: list.length,
                    separatorBuilder: (context, index) =>
                        Divider(height: 1, color: AppColors.ofDivider(context)),
                    itemBuilder: (context, i) {
                      final s = list[i];
                      final dist = distances[s.id];
                      final isNearest = s.id == nearestShopId;
                      final isSelected = s.id == widget.selectedShopId;

                      return InkWell(
                        onTap: () => widget.onSelect(s),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.08)
                                : AppColors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              AppIconTile(
                                icon: isSelected
                                    ? Icons.check_circle
                                    : (isNearest
                                          ? Icons.near_me
                                          : Icons.storefront_outlined),
                                color: isSelected
                                    ? AppColors.primary
                                    : (isNearest
                                          ? AppColors.accent
                                          : AppColors.primary),
                                size: 32,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            s.name,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight:
                                                  (isSelected || isNearest)
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              color: isSelected
                                                  ? AppColors.primary
                                                  : AppColors.ofTextPrimary(
                                                      context,
                                                    ),
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isNearest) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.accent
                                                  .withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: AppColors.accent
                                                    .withValues(alpha: 0.4),
                                              ),
                                            ),
                                            child: Text(
                                              'الأقرب إليك',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.accent,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      [
                                        if (s.area != null &&
                                            s.area!.isNotEmpty)
                                          s.area!,
                                        if (s.phone != null &&
                                            s.phone!.isNotEmpty)
                                          s.phone!,
                                      ].join(' · '),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: AppColors.ofMuted(context),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              if (dist != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isNearest
                                        ? AppColors.accent.withValues(
                                            alpha: 0.1,
                                          )
                                        : AppColors.ofSurfaceSubtle(context),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.location_on,
                                        size: 10,
                                        color: isNearest
                                            ? AppColors.accent
                                            : AppColors.ofTextSecondary(
                                                context,
                                              ),
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        _formatDistance(dist),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: isNearest
                                              ? AppColors.accent
                                              : AppColors.ofTextSecondary(
                                                  context,
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (s.previousDebt > 0) ...[
                                const SizedBox(width: 6),
                                Text(
                                  'دين: ${Fmt.money(s.previousDebt)}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.ofDanger(context),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                              if (isSelected) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.check,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ProductPicker extends StatefulWidget {
  const _ProductPicker({
    required this.stock,
    required this.lines,
    required this.onAdd,
    required this.onDecrease,
  });

  final List<VehicleStockRow> stock;
  final List<_Line> lines;
  final ValueChanged<VehicleStockRow> onAdd;
  final ValueChanged<VehicleStockRow> onDecrease;

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int _quantityFor(String productId) {
    final match = widget.lines.where((l) => l.productId == productId);
    return match.isEmpty ? 0 : match.first.quantity;
  }

  int get _totalSelectedCount =>
      widget.lines.fold<int>(0, (sum, l) => sum + l.quantity);

  double get _totalSelectedPrice =>
      widget.lines.fold<double>(0, (sum, l) => sum + l.total);

  @override
  Widget build(BuildContext context) {
    final term = _q.trim().toLowerCase();
    final rows = term.isEmpty
        ? widget.stock
        : widget.stock
              .where(
                (r) =>
                    r.productName.toLowerCase().contains(term) ||
                    (r.barcode ?? '').toLowerCase().contains(term) ||
                    (r.sku ?? '').toLowerCase().contains(term),
              )
              .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      maxChildSize: 0.95,
      builder: (context, controller) => Column(
        children: [
          const _SheetHandle(title: 'إضافة أصناف من مخزون السيارة'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              autofocus: false,
              onChanged: (v) => setState(() => _q = v),
              onSubmitted: (val) {
                final code = val.trim().toLowerCase();
                if (code.isEmpty) return;
                // 1. مطابقة الباركود أولاً
                final barcodeMatch = widget.stock.where(
                  (r) =>
                      r.barcode != null &&
                      r.barcode!.trim().toLowerCase() == code,
                );
                if (barcodeMatch.isNotEmpty) {
                  widget.onAdd(barcodeMatch.first);
                  _searchCtrl.clear();
                  setState(() => _q = '');
                  return;
                }
                // 2. مطابقة رمز الصنف (SKU) أو الاسم
                final match = widget.stock.where(
                  (r) =>
                      (r.sku != null && r.sku!.trim().toLowerCase() == code) ||
                      r.productName.trim().toLowerCase() == code,
                );
                if (match.isNotEmpty) {
                  widget.onAdd(match.first);
                  _searchCtrl.clear();
                  setState(() => _q = '');
                }
              },
              decoration: InputDecoration(
                hintText: 'ابحث باسم الصنف أو الباركود...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_q.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _q = '');
                        },
                      ),
                    IconButton(
                      tooltip: 'مسح الباركود بالكاميرا',
                      icon: Icon(
                        Icons.qr_code_scanner_rounded,
                        color: AppColors.primary,
                      ),
                      onPressed: () async {
                        final scanned = await showBarcodeScanner(
                          context,
                          title: 'مسح باركود الصنف',
                        );
                        if (scanned != null && scanned.isNotEmpty) {
                          final code = scanned.trim().toLowerCase();

                          // 1. مطابقة الباركود الفعلي أولاً
                          final barcodeMatch = widget.stock.where(
                            (r) =>
                                r.barcode != null &&
                                r.barcode!.trim().toLowerCase() == code,
                          );
                          if (barcodeMatch.isNotEmpty) {
                            widget.onAdd(barcodeMatch.first);
                            if (context.mounted) {
                              AppFeedback.success(
                                context,
                                'تمت إضافة: ${barcodeMatch.first.productName}',
                              );
                            }
                            return;
                          }

                          // 2. مطابقة رمز المنتج (SKU) أو اسم المنتج
                          final match = widget.stock.where(
                            (r) =>
                                (r.sku != null &&
                                    r.sku!.trim().toLowerCase() == code) ||
                                r.productName.trim().toLowerCase() == code,
                          );
                          if (match.isNotEmpty) {
                            widget.onAdd(match.first);
                            if (context.mounted) {
                              AppFeedback.success(
                                context,
                                'تمت إضافة: ${match.first.productName}',
                              );
                            }
                          } else {
                            _searchCtrl.text = scanned;
                            setState(() => _q = scanned);
                            if (context.mounted) {
                              AppFeedback.warning(
                                context,
                                'لم يتم العثور على صنف بالباركود: $scanned',
                              );
                            }
                          }
                        }
                      },
                    ),
                  ],
                ),
                isDense: true,
                filled: true,
                fillColor: AppColors.ofBg(context),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: rows.isEmpty
                ? const EmptyState(message: 'لا توجد أصناف مطابقة للبحث')
                : ListView.builder(
                    controller: controller,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final r = rows[i];
                      final qty = _quantityFor(r.productId);
                      final isSelected = qty > 0;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.05)
                              : AppColors.ofSurface(context),
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusSmall,
                          ),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.4)
                                : AppColors.ofBorder(context),
                            width: isSelected ? 1.4 : 1,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          leading: AppProductThumbnail(
                            imageUrl: r.imageUrl,
                            size: 38,
                            borderRadius: 8,
                            color: r.isLow
                                ? AppColors.ofWarning(context)
                                : (isSelected
                                      ? AppColors.primary
                                      : AppColors.ofSuccess(context)),
                          ),
                          title: Text(
                            r.productName,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.ofTextPrimary(context),
                            ),
                          ),
                          subtitle: Text(
                            [
                              'المتوفر: ${r.quantity}',
                              Fmt.moneyWithCurrency(r.defaultPrice),
                              if ((r.barcode ?? '').isNotEmpty)
                                'بار: ${r.barcode}',
                              if ((r.sku ?? '').isNotEmpty) 'رمز: ${r.sku}',
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.ofMuted(context),
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          trailing: isSelected
                              ? Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.25,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      InkWell(
                                        onTap: () {
                                          HapticFeedback.lightImpact();
                                          widget.onDecrease(r);
                                          setState(() {});
                                        },
                                        borderRadius: BorderRadius.circular(6),
                                        child: Padding(
                                          padding: EdgeInsets.all(6),
                                          child: Icon(
                                            Icons.remove,
                                            size: 16,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                        ),
                                        child: Text(
                                          '$qty',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: qty >= r.quantity
                                            ? () {
                                                HapticFeedback.heavyImpact();
                                                AppFeedback.warning(
                                                  context,
                                                  'وصلت للحد الأقصى المتوفر (${r.quantity})',
                                                );
                                              }
                                            : () {
                                                HapticFeedback.lightImpact();
                                                widget.onAdd(r);
                                                setState(() {});
                                              },
                                        borderRadius: BorderRadius.circular(6),
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: Icon(
                                            Icons.add,
                                            size: 16,
                                            color: qty >= r.quantity
                                                ? AppColors.ofMuted(context)
                                                : AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.primary
                                        .withValues(alpha: 0.08),
                                    foregroundColor: AppColors.primary,
                                    backgroundBuilder:
                                        AppTheme.flatButtonBackground,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    minimumSize: const Size(0, 32),
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  icon: const Icon(Icons.add, size: 16),
                                  label: Text(
                                    'إضافة',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    widget.onAdd(r);
                                    setState(() {});
                                  },
                                ),
                          onTap: () {
                            if (qty >= r.quantity) {
                              HapticFeedback.heavyImpact();
                              AppFeedback.warning(
                                context,
                                'وصلت للحد الأقصى المتوفر (${r.quantity})',
                              );
                              return;
                            }
                            HapticFeedback.lightImpact();
                            widget.onAdd(r);
                            setState(() {});
                          },
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: BoxDecoration(
              color: AppColors.ofSurface(context),
              border: Border(
                top: BorderSide(color: AppColors.ofBorder(context)),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: _totalSelectedCount > 0
                  ? Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.shopping_bag_outlined,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '$_totalSelectedCount ${_totalSelectedCount == 1 ? 'صنف' : 'أصناف'} في الفاتورة',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ofTextPrimary(context),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              Fmt.moneyWithCurrency(_totalSelectedPrice),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ofSuccess(context),
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(context).pop();
                          },
                          icon: const Icon(Icons.check, size: 18),
                          label: Text(
                            'تأكيد وإضافة',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    )
                  : OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(40),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('إغلاق'),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 10),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.ofBorder(context),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.ofTextPrimary(context),
            ),
          ),
        ),
      ],
    );
  }
}

/// شريط ذكي يقترح تطبيق عروض الكمية وعروض إجمالي الفاتورة وحسم المحل المخصص بضغطة واحدة.
class _AutoOffersStrip extends ConsumerWidget {
  const _AutoOffersStrip({
    required this.lines,
    required this.shop,
    required this.currentDiscount,
    required this.onApply,
  });

  final List<_Line> lines;
  final Shop? shop;
  final double currentDiscount;
  final void Function(
    Map<String, double> updatedPrices,
    double suggestedDiscount,
    String? summaryNote,
  ) onApply;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (lines.isEmpty) return const SizedBox.shrink();

    final qtyOffers =
        ref.watch(activeProductQuantityOffersProvider).valueOrNull ?? const [];
    final invOffers =
        ref.watch(activeInvoiceThresholdOffersProvider).valueOrNull ?? const [];
    final shopProdDiscounts = (shop != null && shop!.id.isNotEmpty)
        ? (ref.watch(activeShopProductDiscountsProvider(shop!.id)).valueOrNull ??
            const [])
        : const <ShopProductDiscount>[];

    final updatedPrices = <String, double>{};
    var hasItemPriceChange = false;
    var originalSub = 0.0;
    var subAfterItems = 0.0;

    for (final l in lines) {
      final priced = PricingEngine.priceLine(
        productId: l.productId,
        quantity: l.quantity,
        defaultPrice: l.basePrice,
        quantityOffers: qtyOffers,
        shopProductDiscounts: shopProdDiscounts,
      );
      updatedPrices[l.productId] = priced.effectiveUnitPrice;
      if ((priced.effectiveUnitPrice - l.price).abs() > 0.009) {
        hasItemPriceChange = true;
      }
      originalSub += l.quantity * l.basePrice;
      subAfterItems += l.quantity * priced.effectiveUnitPrice;
    }

    final orderPricing = PricingEngine.priceOrder(
      originalSubtotal: originalSub,
      subtotalAfterItems: subAfterItems,
      invoiceOffers: invOffers,
      shop: shop,
    );

    final suggestedDiscount = orderPricing.orderLevelDiscount;
    final hasOrderDiscountDiff =
        (suggestedDiscount - currentDiscount).abs() > 0.009 &&
            suggestedDiscount > 0;

    if (!hasItemPriceChange && !hasOrderDiscountDiff) {
      return const SizedBox.shrink();
    }

    final parts = <String>[];
    if (hasItemPriceChange) parts.add('عروض كمية/محل للأصناف');
    final orderText = orderPricing.buildDiscountSummaryText();
    if (orderText != null) parts.add(orderText);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.successSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.successBorder),
      ),
      child: Row(
        children: [
          Icon(
            Icons.local_offer_rounded,
            size: 16,
            color: AppColors.ofSuccess(context),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              parts.join(' • '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.ofTextPrimary(context),
              ),
            ),
          ),
          const SizedBox(width: 6),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 28),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              textStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: () => onApply(
              updatedPrices,
              suggestedDiscount,
              parts.isEmpty ? null : 'تم تطبيق: ${parts.join(' · ')}',
            ),
            child: const Text('تطبيق'),
          ),
        ],
      ),
    );
  }
}
