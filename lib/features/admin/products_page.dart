import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/config/app_env.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_barcode_scanner.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';

/// تعريف المنتجات (الأصناف والأسعار).
class ProductsPage extends ConsumerStatefulWidget {
  const ProductsPage({super.key});

  @override
  ConsumerState<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends ConsumerState<ProductsPage> {
  final _searchCtrl = TextEditingController();
  Timer? _searchDebounce;
  String _query = '';
  bool _onlyActive = false;

  void _onSearchChanged(String v) {
    _searchDebounce?.cancel();
    if (v.isEmpty) {
      if (_query.isNotEmpty) setState(() => _query = '');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (mounted && _query != v) setState(() => _query = v);
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(productsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('المنتجات'),
        actions: [
          IconButton(
            tooltip: _onlyActive ? 'عرض الكل' : 'النشطة فقط',
            onPressed: () => setState(() => _onlyActive = !_onlyActive),
            icon: Icon(
              _onlyActive ? Icons.filter_alt : Icons.filter_alt_outlined,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: AppSearchField(
              controller: _searchCtrl,
              hintText: 'ابحث بالاسم أو الرمز أو الباركود',
              onChanged: _onSearchChanged,
              suffixWidget: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_query.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
                  IconButton(
                    tooltip: 'مسح الباركود للبحث',
                    icon: Icon(
                      Icons.qr_code_scanner_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    onPressed: () async {
                      final scanned = await showBarcodeScanner(
                        context,
                        title: 'مسح باركود المنتج',
                      );
                      if (scanned != null && scanned.isNotEmpty) {
                        _searchCtrl.text = scanned;
                        setState(() => _query = scanned);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(productsProvider);
                await ref.read(productsProvider.future);
              },
              child: async.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) =>
                    Center(child: ErrorView(message: describeError(e))),
                data: (products) {
                  final filtered = products.where((p) {
                    if (_onlyActive && !p.isActive) return false;
                    if (_query.isEmpty) return true;
                    final q = _query.toLowerCase();
                    return p.name.toLowerCase().contains(q) ||
                        (p.sku?.toLowerCase().contains(q) ?? false) ||
                        (p.barcode?.toLowerCase().contains(q) ?? false) ||
                        (p.category?.toLowerCase().contains(q) ?? false);
                  }).toList();

                  if (filtered.isEmpty) {
                    return const EmptyState(
                      icon: Icons.inventory_2_outlined,
                      message: 'لا توجد منتجات',
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 80),
                    itemCount: filtered.length,
                    separatorBuilder: (_, i) => SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final product = filtered[index];
                      return _ProductRow(
                        product: product,
                        onEdit: () =>
                            _openForm(product: product, allProducts: products),
                        onToggle: () => _toggleActive(product),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
      floatingActionButton:
          (ref.watch(currentProfileProvider)?.isAdmin ?? false)
              ? AppPrimaryFab(
                  label: 'منتج جديد',
                  icon: Icons.add_rounded,
                  onPressed: () =>
                      _openForm(allProducts: async.valueOrNull ?? []),
                )
              : null,
    );
  }

  Future<void> _openForm({
    Product? product,
    List<Product> allProducts = const [],
  }) async {
    final result = await showDialog<Product>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _ProductFormDialog(product: product, allProducts: allProducts),
    );
    if (result == null) return;
    final repo = ref.read(catalogRepositoryProvider);
    try {
      if (product == null) {
        final ownerId = ref.read(currentProfileProvider)?.id;
        if (ownerId == null) return;
        await repo.createProduct(result, ownerId);
      } else {
        await repo.updateProduct(product.id, result);
      }
      ref.invalidate(productsProvider);
      ref.invalidate(centralStockProvider);
      if (mounted) AppFeedback.success(context, 'تم حفظ المنتج بنجاح');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _toggleActive(Product product) async {
    try {
      await ref
          .read(catalogRepositoryProvider)
          .updateProduct(
            product.id,
            product.copyWith(isActive: !product.isActive),
          );
      ref.invalidate(productsProvider);
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    required this.product,
    required this.onEdit,
    required this.onToggle,
  });

  final Product product;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.ofBorder(context), width: 0.9),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          children: [
            AppProductThumbnail(
              imageUrl: product.imageUrl,
              size: 38,
              borderRadius: 8,
              transparent: true,
              fit: BoxFit.contain,
              color: product.isActive
                  ? AppColors.primary
                  : AppColors.ofMuted(context),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    [
                      if ((product.barcode ?? '').isNotEmpty)
                        'بار: ${product.barcode}',
                      if ((product.sku ?? '').isNotEmpty) 'رمز: ${product.sku}',
                      if ((product.category ?? '').isNotEmpty)
                        product.category!,
                      'حد أدنى: ${product.minStock}',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.ofMuted(context),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  Fmt.moneyWithCurrency(product.effectivePrice),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: product.hasDiscount
                        ? AppColors.primary
                        : AppColors.ofTextPrimary(context),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (product.hasDiscount)
                  Text(
                    Fmt.moneyWithCurrency(product.defaultPrice),
                    style: TextStyle(
                      fontSize: 10.5,
                      decoration: TextDecoration.lineThrough,
                      color: AppColors.ofMuted(context),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert,
                size: 18,
                color: AppColors.ofMuted(context),
              ),
              onSelected: (v) => v == 'edit' ? onEdit() : onToggle(),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                PopupMenuItem(
                  value: 'toggle',
                  child: Text(product.isActive ? 'إيقاف' : 'تنشيط'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductFormDialog extends ConsumerStatefulWidget {
  const _ProductFormDialog({this.product, this.allProducts = const []});

  final Product? product;
  final List<Product> allProducts;

  @override
  ConsumerState<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends ConsumerState<_ProductFormDialog> {
  late final _name = TextEditingController(text: widget.product?.name ?? '');
  late final _barcode = TextEditingController(
    text: widget.product?.barcode ?? '',
  );
  late final _sku = TextEditingController(text: widget.product?.sku ?? '');
  late final _category = TextEditingController(
    text: widget.product?.category ?? '',
  );
  late final _notes = TextEditingController(
    text: widget.product?.notes ?? '',
  );
  late final _price = TextEditingController(
    text: widget.product == null
        ? ''
        : (widget.product!.defaultPrice > 0
              ? Fmt.formatClean(widget.product!.defaultPrice)
              : ''),
  );
  late final _discountPrice = TextEditingController(
    text: widget.product?.discountPrice != null &&
            widget.product!.discountPrice! > 0
        ? Fmt.formatClean(widget.product!.discountPrice)
        : '',
  );
  late final _minStock = TextEditingController(
    text: widget.product == null ? '5' : '${widget.product!.minStock}',
  );
  late final _minOrderQty = TextEditingController(
    text: widget.product == null ? '1' : '${widget.product!.minOrderQty}',
  );
  late final _seriesStepQty = TextEditingController(
    text: widget.product == null ? '10' : '${widget.product!.seriesStepQty}',
  );
  final _seriesModelCtrl = TextEditingController();
  late final _urlCtrl = TextEditingController();
  late final _model3dCtrl = TextEditingController(
    text: widget.product?.model3dUrl ?? '',
  );

  String? _imageUrl;
  bool _isUploading = false;
  String? _uploadStatusText;
  bool _showUrlField = false;
  late bool _isActive = widget.product?.isActive ?? true;
  late bool _isSeries = widget.product?.isSeries ?? false;
  late final List<String> _seriesModels = List<String>.from(
    widget.product?.seriesModels ?? const <String>[],
  );

  Product? _duplicateBarcodeProduct;
  Product? _duplicateSkuProduct;
  List<String> _existingCategories = [];
  bool _wasNameEmpty = true;

  void _onNameChanged() {
    final nowEmpty = _name.text.trim().isEmpty;
    if (nowEmpty != _wasNameEmpty) {
      _wasNameEmpty = nowEmpty;
      if (mounted) setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _imageUrl = widget.product?.imageUrl;
    _wasNameEmpty = _name.text.trim().isEmpty;
    _name.addListener(_onNameChanged);
    _barcode.addListener(_checkBarcodeDuplicate);
    _sku.addListener(_checkSkuDuplicate);

    final catSet = <String>{};
    for (final p in widget.allProducts) {
      final c = p.category?.trim();
      if (c != null && c.isNotEmpty) catSet.add(c);
    }
    _existingCategories = catSet.toList();
    if (_barcode.text.trim().isNotEmpty) _checkBarcodeDuplicate(notify: false);
    if (_sku.text.trim().isNotEmpty) _checkSkuDuplicate(notify: false);
  }

  @override
  void dispose() {
    _name.removeListener(_onNameChanged);
    _name.dispose();
    _barcode.dispose();
    _sku.dispose();
    _category.dispose();
    _notes.dispose();
    _price.dispose();
    _discountPrice.dispose();
    _minStock.dispose();
    _minOrderQty.dispose();
    _seriesStepQty.dispose();
    _seriesModelCtrl.dispose();
    _urlCtrl.dispose();
    _model3dCtrl.dispose();
    super.dispose();
  }

  void _checkBarcodeDuplicate({bool notify = true}) {
    final barcode = _barcode.text.trim();
    final currentId = widget.product?.id;
    if (barcode.isEmpty) {
      if (_duplicateBarcodeProduct != null) {
        if (notify) {
          setState(() => _duplicateBarcodeProduct = null);
        } else {
          _duplicateBarcodeProduct = null;
        }
      }
      return;
    }

    Product? found;
    for (final p in widget.allProducts) {
      if (p.id == currentId) continue;
      if (p.barcode?.trim().toLowerCase() == barcode.toLowerCase()) {
        found = p;
        break;
      }
    }

    if (found != _duplicateBarcodeProduct) {
      if (notify) {
        setState(() => _duplicateBarcodeProduct = found);
      } else {
        _duplicateBarcodeProduct = found;
      }
    }
  }

  void _checkSkuDuplicate({bool notify = true}) {
    final sku = _sku.text.trim();
    final currentId = widget.product?.id;
    if (sku.isEmpty) {
      if (_duplicateSkuProduct != null) {
        if (notify) {
          setState(() => _duplicateSkuProduct = null);
        } else {
          _duplicateSkuProduct = null;
        }
      }
      return;
    }

    Product? found;
    for (final p in widget.allProducts) {
      if (p.id == currentId) continue;
      if (p.sku?.trim().toLowerCase() == sku.toLowerCase()) {
        found = p;
        break;
      }
    }

    if (found != _duplicateSkuProduct) {
      if (notify) {
        setState(() => _duplicateSkuProduct = found);
      } else {
        _duplicateSkuProduct = found;
      }
    }
  }

  bool _isDownloading = false;

  Future<void> _downloadImage() async {
    final url = _imageUrl?.trim();
    if (url == null || url.isEmpty) {
      AppFeedback.info(context, 'لا توجد صورة لتنزيلها');
      return;
    }

    setState(() => _isDownloading = true);
    HapticFeedback.lightImpact();

    try {
      Uint8List? bytes;

      if (url.startsWith('data:image')) {
        final commaIdx = url.indexOf(',');
        if (commaIdx != -1) {
          bytes = base64Decode(url.substring(commaIdx + 1));
        }
      } else if (url.startsWith('http://') || url.startsWith('https://')) {
        final client = HttpClient();
        final request = await client.getUrl(Uri.parse(url));
        final response = await request.close();
        if (response.statusCode == 200) {
          bytes = await consolidateHttpClientResponseBytes(response);
        } else {
          throw Exception('تعذر جلب الصورة من الخادم (${response.statusCode})');
        }
      }

      if (bytes == null || bytes.isEmpty) {
        throw Exception('تعذر استخراج بيانات الصورة');
      }

      final rawName = _name.text.trim().isNotEmpty
          ? _name.text.trim()
          : (_sku.text.trim().isNotEmpty ? _sku.text.trim() : 'product');
      final cleanName = rawName.replaceAll(RegExp(r'[\\/:*?"<>| ]'), '_');
      final fileName =
          'product_${cleanName}_${DateTime.now().millisecondsSinceEpoch}.jpg';

      // 1. محاولة الحفظ في مجلد Download العام (أندرويد)
      final androidDownload = Directory('/storage/emulated/0/Download');
      if (await androidDownload.exists()) {
        final file = File('${androidDownload.path}/$fileName');
        await file.writeAsBytes(bytes);
      } else {
        // 2. محاولة الحفظ في مجلد Pictures العام
        final androidPictures = Directory('/storage/emulated/0/Pictures');
        if (await androidPictures.exists()) {
          final file = File('${androidPictures.path}/$fileName');
          await file.writeAsBytes(bytes);
        } else {
          // 3. مجلد التنزيلات/المستندات عبر path_provider
          final dir =
              await getDownloadsDirectory() ??
              await getApplicationDocumentsDirectory();
          final file = File('${dir.path}/$fileName');
          await file.writeAsBytes(bytes);
        }
      }

      setState(() => _isDownloading = false);

      if (mounted) {
        AppFeedback.success(
          context,
          'تم تنزيل الصورة بنجاح في مجلد التنزيلات (Downloads):\n$fileName',
        );
      }
    } catch (e) {
      setState(() => _isDownloading = false);
      if (mounted) {
        AppFeedback.error(context, 'فشل تنزيل الصورة: $e');
      }
    }
  }

  Future<void> _showChangeImagePickerOptions() async {
    HapticFeedback.lightImpact();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'تغيير صورة المنتج',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              SizedBox(height: 8),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.ofPrimarySoft(context),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.primary,
                  ),
                ),
                title: Text(
                  'اختيار من المعرض',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'اختر صورة واضحة من ألبوم الصور بالهاتف',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.ofMuted(context),
                  ),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              SizedBox(height: 4),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.ofPrimarySoft(context),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.camera_alt_outlined,
                    color: AppColors.primary,
                  ),
                ),
                title: Text(
                  'التقاط بالكاميرا',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'تصوير المنتج مباشرة بكاميرا الهاتف',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.ofMuted(context),
                  ),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );

    if (source != null) {
      await _pickImage(source);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final imageService = ref.read(productImageServiceProvider);
    final XFile? file = source == ImageSource.camera
        ? await imageService.pickFromCamera()
        : await imageService.pickFromGallery();

    if (file == null) return;

    setState(() {
      _isUploading = true;
      _uploadStatusText = 'جاري ضغط الصورة بدقة 800px...';
    });

    try {
      final rawBytes = await file.readAsBytes();
      setState(() {
        _uploadStatusText = 'جاري رفع الصورة إلى التخزين السحابي...';
      });

      final uploadedUrl = await imageService.processAndUploadImage(rawBytes);

      setState(() {
        _imageUrl = uploadedUrl;
        _isUploading = false;
        _uploadStatusText = null;
      });
      if (mounted) {
        AppFeedback.success(context, 'تم ضغط وحفظ صورة المنتج بنجاح');
      }
    } catch (e) {
      setState(() {
        _isUploading = false;
        _uploadStatusText = null;
      });
      if (mounted) {
        AppFeedback.fromError(context, e);
      }
    }
  }

  Future<void> _uploadModel3d() async {
    setState(() {
      _isUploading = true;
      _uploadStatusText = 'جاري رفع ملف المجسم ثلاثي الأبعاد...';
    });
    try {
      final url =
          await ref.read(productImageServiceProvider).pickAndUploadModel3d();
      if (!mounted) return;
      if (url != null) {
        setState(() {
          _model3dCtrl.text = url;
        });
        AppFeedback.success(context, 'تم رفع المجسم ثلاثي الأبعاد بنجاح');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadStatusText = null;
        });
      }
    }
  }

  Future<void> _pickCloudModel3d() async {
    setState(() {
      _isUploading = true;
      _uploadStatusText = 'جاري جلب ملفات 3D من السحابة...';
    });
    List<({String name, String url})> models = [];
    try {
      models = await ref.read(productImageServiceProvider).listCloudModels();
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadStatusText = null;
        });
      }
    }
    if (!mounted) return;
    if (models.isEmpty) {
      AppFeedback.info(
        context,
        'لم يُعثر على ملفات .glb في التخزين السحابي — يمكنك رفع ملف مباشرة من الجهاز.',
      );
      return;
    }

    String query = '';
    final picked = await showDialog<({String name, String url})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? models
              : models.where((m) => m.name.toLowerCase().contains(q)).toList();

          return AlertDialog(
            title: Text('اختيار مجسم 3D (${models.length})'),
            content: SizedBox(
              width: double.maxFinite,
              height: 360,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'ابحث باسم الملف (مثلاً JB009)...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) => setLocal(() => query = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final m = filtered[i];
                        return ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.view_in_ar_rounded,
                            color: AppColors.primary,
                          ),
                          title: Text(
                            m.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.of(ctx).pop(m),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('إلغاء'),
              ),
            ],
          );
        },
      ),
    );

    if (picked != null && mounted) {
      setState(() {
        _model3dCtrl.text = picked.url;
      });
      AppFeedback.success(context, 'تم ربط ${picked.name} بالمنتج');
    }
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      AppFeedback.info(context, 'اسم المنتج مطلوب');
      return;
    }

    _checkBarcodeDuplicate();
    _checkSkuDuplicate();
    if (_duplicateBarcodeProduct != null || _duplicateSkuProduct != null) {
      AppFeedback.error(
        context,
        'لا يمكن الحفظ: يوجد تكرار في الباركود أو رمز المنتج',
      );
      return;
    }

    final parsedMinOrderQty = int.tryParse(_minOrderQty.text.trim()) ?? 1;
    final parsedSeriesStepQty = int.tryParse(_seriesStepQty.text.trim()) ?? 10;
    if (_isSeries) {
      if (_seriesModels.isEmpty) {
        AppFeedback.info(
          context,
          'أضف موديلاً واحداً على الأقل لهذا المنتج السيريه',
        );
        return;
      }
      if (parsedMinOrderQty < 1) {
        AppFeedback.info(context, 'الحد الأدنى للطلب يجب أن يكون 1 على الأقل');
        return;
      }
      if (parsedSeriesStepQty < 1) {
        AppFeedback.info(
          context,
          'عدد القطع لكل ضغطة في السيري يجب أن يكون 1 على الأقل',
        );
        return;
      }
    }

    Navigator.of(context).pop(
      Product(
        id: widget.product?.id ?? '',
        name: name,
        sku: _sku.text.trim().isEmpty ? null : _sku.text.trim(),
        barcode: _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
        imageUrl: _imageUrl?.trim().isEmpty ?? true ? null : _imageUrl!.trim(),
        model3dUrl:
            _model3dCtrl.text.trim().isEmpty ? null : _model3dCtrl.text.trim(),
        category: _category.text.trim().isEmpty ? null : _category.text.trim(),
        defaultPrice: Fmt.toDouble(_price.text.trim()) ?? 0,
        discountPrice: Fmt.toDouble(_discountPrice.text.trim()),
        minStock: int.tryParse(_minStock.text.trim()) ?? 0,
        isActive: _isActive,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        isSeries: _isSeries,
        seriesModels: _isSeries ? _seriesModels : const <String>[],
        minOrderQty: parsedMinOrderQty < 1 ? 1 : parsedMinOrderQty,
        seriesStepQty: parsedSeriesStepQty < 1 ? 10 : parsedSeriesStepQty,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasDuplicates =
        _duplicateBarcodeProduct != null || _duplicateSkuProduct != null;
    final isNameEmpty = _name.text.trim().isEmpty;

    return Dialog(
      backgroundColor: AppColors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: MediaQuery.of(context).size.width > 600 ? 32 : 12,
        vertical: 16,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.ofSurface(context),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppColors.ofBorder(context).withValues(alpha: 0.9),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow.withValues(alpha: 0.14),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildImageCard(),
                        SizedBox(height: 10),
                        _buildBasicInfoCard(),
                        SizedBox(height: 10),
                        _buildBarcodeAndSkuCard(),
                        SizedBox(height: 10),
                        _buildPricingAndStockCard(),
                        SizedBox(height: 10),
                        _buildSeriesCard(),
                        SizedBox(height: 10),
                        _buildStatusCard(),
                      ],
                    ),
                  ),
                ),
                _buildBottomBar(hasDuplicates, isNameEmpty),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _addSeriesModel() {
    final model = _seriesModelCtrl.text.trim();
    if (model.isEmpty) return;
    final exists = _seriesModels.any(
      (m) => m.toLowerCase() == model.toLowerCase(),
    );
    if (exists) {
      AppFeedback.info(context, 'هذا الموديل مضاف مسبقاً');
      return;
    }
    setState(() {
      _seriesModels.add(model);
      _seriesModelCtrl.clear();
    });
  }

  Future<void> _exportSeriesModelsJson() async {
    if (_seriesModels.isEmpty) {
      AppFeedback.info(context, 'لا توجد موديلات لتصديرها');
      return;
    }
    final jsonString = const JsonEncoder.withIndent('  ').convert(_seriesModels);
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'تصدير موديلات السيريه (JSON)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(sheetCtx),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'عدد الموديلات: ${_seriesModels.length}',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.ofTextSecondary(sheetCtx),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(sheetCtx).pop();
                await _saveSeriesJsonFile(jsonString);
              },
              icon: const Icon(Icons.save_alt_rounded),
              label: const Text('حفظ كملف JSON'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: jsonString));
                if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                if (mounted) {
                  AppFeedback.success(context, 'تم نسخ موديلات السيريه (JSON)');
                }
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('نسخ للحافظة'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveSeriesJsonFile(String jsonString) async {
    try {
      final bytes = Uint8List.fromList(utf8.encode(jsonString));
      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'حفظ موديلات السيريه JSON',
        fileName: 'series_models.json',
        type: FileType.custom,
        allowedExtensions: const ['json'],
        bytes: bytes,
      );
      if (savedPath == null) return;
      if (!kIsWeb && savedPath.isNotEmpty) {
        final file = File(savedPath);
        if (!await file.exists() || await file.length() == 0) {
          await file.writeAsBytes(bytes, flush: true);
        }
      }
      if (mounted) {
        AppFeedback.success(context, 'تم تصدير ملف الموديلات بنجاح');
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, describeError(e));
    }
  }

  Future<void> _importSeriesModelsJson() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'استيراد موديلات السيريه (JSON)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(sheetCtx),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'يدعم مصفوفة نصوص مثل ["smart 10", "hot 50 pro"] أو كائن يحتوي على models / series_models.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.ofTextSecondary(sheetCtx),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(sheetCtx).pop();
                await _pickAndImportSeriesJsonFile();
              },
              icon: const Icon(Icons.folder_open_rounded),
              label: const Text('اختيار ملف JSON'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.of(sheetCtx).pop();
                await _pasteAndImportSeriesJson();
              },
              icon: const Icon(Icons.paste_rounded),
              label: const Text('لصق نص JSON'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndImportSeriesJsonFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final picked = result.files.single;
      String rawJson;
      if (picked.bytes != null) {
        rawJson = utf8.decode(picked.bytes!);
      } else if (!kIsWeb && picked.path != null) {
        rawJson = await File(picked.path!).readAsString();
      } else {
        if (mounted) AppFeedback.error(context, 'تعذّر قراءة الملف المحدد');
        return;
      }
      _processSeriesJsonImport(rawJson);
    } catch (e) {
      if (mounted) AppFeedback.error(context, describeError(e));
    }
  }

  Future<void> _pasteAndImportSeriesJson() async {
    final ctrl = TextEditingController();
    final rawJson = await showDialog<String>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('لصق موديلات السيريه (JSON)'),
        content: TextField(
          controller: ctrl,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: '["smart 10", "hot 50 pro"]',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dCtx).pop(ctrl.text),
            child: const Text('استيراد'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (rawJson == null || rawJson.trim().isEmpty || !mounted) return;
    _processSeriesJsonImport(rawJson);
  }

  void _processSeriesJsonImport(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      final List<dynamic> rawList;
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map) {
        final candidate = decoded['models'] ??
            decoded['series_models'] ??
            decoded['items'];
        if (candidate is! List) {
          AppFeedback.error(
            context,
            'تنسيق JSON غير صالح: يجب أن يحتوي على مصفوفة موديلات',
          );
          return;
        }
        rawList = candidate;
      } else {
        AppFeedback.error(context, 'تنسيق JSON غير صالح');
        return;
      }

      var added = 0;
      var skipped = 0;
      setState(() {
        for (final entry in rawList) {
          String? name;
          if (entry is String) {
            name = entry.trim();
          } else if (entry is Map) {
            final v = entry['name'] ?? entry['model'] ?? entry['model_name'];
            if (v != null) name = v.toString().trim();
          }
          if (name == null || name.isEmpty) continue;
          final exists = _seriesModels.any(
            (m) => m.toLowerCase() == name!.toLowerCase(),
          );
          if (exists) {
            skipped++;
          } else {
            _seriesModels.add(name);
            added++;
          }
        }
      });

      if (added == 0 && skipped > 0) {
        AppFeedback.info(context, 'جميع الموديلات المستوردة مضافة مسبقاً');
      } else if (added == 0) {
        AppFeedback.info(context, 'لم يتم العثور على موديلات صالحة في الملف');
      } else {
        final extra = skipped > 0 ? ' (تم تخطي $skipped مكرر)' : '';
        AppFeedback.success(context, 'تم استيراد $added موديل$extra');
      }
    } catch (_) {
      AppFeedback.error(context, 'تعذّر قراءة JSON: تأكد من صحة التنسيق');
    }
  }

  Widget _buildSeriesCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.ofBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _isSeries
              ? AppColors.primary.withValues(alpha: 0.45)
              : AppColors.ofBorder(context).withValues(alpha: 0.8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _isSeries,
            onChanged: (v) => setState(() => _isSeries = v),
            secondary: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: _isSeries
                    ? AppColors.ofPrimarySoft(context)
                    : AppColors.ofSurface(context),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                Icons.layers_outlined,
                color: _isSeries
                    ? AppColors.primary
                    : AppColors.ofMuted(context),
                size: 18,
              ),
            ),
            title: Text(
              'منتج سيريه (موديلات متعددة)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(context),
              ),
            ),
            subtitle: Text(
              'يظهر في صفحة «سيريهات» ويختار العميل العدد من كل موديل',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.ofMuted(context),
              ),
            ),
          ),
          if (_isSeries) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _minOrderQty,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'الحد الأدنى للطلب',
                      hintText: 'مثلاً 10',
                      prefixIcon: Icon(Icons.production_quantity_limits_rounded),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _seriesStepQty,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'الزيادة لكل ضغطة',
                      hintText: 'الافتراضي 10',
                      prefixIcon: Icon(Icons.exposure_plus_1_rounded),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'قيمة سريعة للضغطة:',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.ofTextSecondary(context),
                  ),
                ),
                for (final step in const [1, 5, 10, 20, 25, 50])
                  ChoiceChip(
                    label: Text('$step'),
                    visualDensity: VisualDensity.compact,
                    selected:
                        (int.tryParse(_seriesStepQty.text.trim()) ?? 10) == step,
                    onSelected: (_) => setState(() {
                      _seriesStepQty.text = '$step';
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _seriesModelCtrl,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addSeriesModel(),
                    decoration: const InputDecoration(
                      labelText: 'إضافة موديل مدعوم',
                      hintText: 'مثال: smart 10 أو hot 50 pro',
                      prefixIcon: Icon(Icons.phone_android_rounded),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _addSeriesModel,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('إضافة'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _importSeriesModelsJson,
                    icon: const Icon(Icons.upload_file_rounded, size: 17),
                    label: const Text('استيراد JSON'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _seriesModels.isEmpty
                        ? null
                        : _exportSeriesModelsJson,
                    icon: const Icon(Icons.download_rounded, size: 17),
                    label: const Text('تصدير JSON'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_seriesModels.isEmpty)
              Text(
                'لم تتم إضافة أي موديلات بعد.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.ofMuted(context),
                ),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in _seriesModels)
                    InputChip(
                      label: Text(
                        m,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onDeleted: () => setState(() {
                        _seriesModels.remove(m);
                      }),
                      deleteIcon: const Icon(Icons.close_rounded, size: 16),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        border: Border(
          bottom: BorderSide(
            color: AppColors.ofBorder(context).withValues(alpha: 0.8),
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.18),
                  AppColors.primary.withValues(alpha: 0.06),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Icon(
              widget.product == null
                  ? Icons.add_box_rounded
                  : Icons.edit_note_rounded,
              color: AppColors.primary,
              size: 20,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.product == null
                      ? 'إضافة منتج جديد'
                      : 'تعديل بيانات المنتج',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                SizedBox(height: 1),
                Text(
                  widget.product == null
                      ? 'أدخل بيانات الصنف بدقة لضبط المخزون وتسهيل الفوترة'
                      : 'تحديث الأسعار، الباركود، والصورة',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.ofMuted(context),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'إغلاق',
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.ofBg(context),
            ),
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: AppColors.ofMuted(context),
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildCardWrapper({
    required String title,
    required IconData icon,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ofBorder(context), width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.primary),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _buildImageCard() {
    return _buildCardWrapper(
      title: 'صورة المنتج',
      icon: Icons.image_outlined,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          'تُضغط تلقائياً',
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: AppColors.ofPrimaryText(context),
          ),
        ),
      ),
      child: Column(
        children: [
          if (_isUploading) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _uploadStatusText ?? 'جاري معالجة الصورة...',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ofPrimaryText(context),
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
                          'يتم ضغط الصورة وتصغير حجمها لتسريع التحميل',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: AppColors.ofMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_imageUrl != null && _imageUrl!.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.ofBg(context).withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.ofBorder(context)),
              ),
              child: Row(
                children: [
                  Stack(
                    children: [
                      AppProductThumbnail(
                        imageUrl: _imageUrl,
                        size: 64,
                        borderRadius: 10,
                        transparent: true,
                        fit: BoxFit.contain,
                      ),
                      Positioned(
                        bottom: 2,
                        right: 2,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.check,
                            size: 10,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.cloud_done_rounded,
                              size: 14,
                              color: AppColors.ofSuccess(context),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'الصورة جاهزة ومضغوطة',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 2),
                        Text(
                          'محفوظة في السحابة وجاهزة للعرض في الفواتير',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: AppColors.ofMuted(context),
                          ),
                        ),
                        SizedBox(height: 6),
                        Row(
                          children: [
                            // 1. زر تنزيل الصورة
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: _isDownloading ? null : _downloadImage,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.ofSurface(context),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.ofBorder(context),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_isDownloading)
                                      SizedBox(
                                        width: 11,
                                        height: 11,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 1.5,
                                          color: AppColors.ofTextPrimary(
                                            context,
                                          ),
                                        ),
                                      )
                                    else
                                      Icon(
                                        Icons.file_download_outlined,
                                        size: 13,
                                        color: AppColors.ofTextPrimary(context),
                                      ),
                                    SizedBox(width: 4),
                                    Text(
                                      'تنزيل',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ofTextPrimary(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: 6),
                            // 2. زر تغيير الصورة (يدعم المعرض والكاميرا)
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: _showChangeImagePickerOptions,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.ofSurface(context),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.ofBorder(context),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.edit_outlined,
                                      size: 13,
                                      color: AppColors.primary,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'تغيير',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: 6),
                            // 3. زر إزالة الصورة
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () => setState(() => _imageUrl = null),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.ofDanger(
                                    context,
                                  ).withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.delete_outline_rounded,
                                      size: 13,
                                      color: AppColors.ofDanger(context),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'إزالة',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ofDanger(context),
                                      ),
                                    ),
                                  ],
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
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.ofBg(context).withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.ofBorder(context),
                  width: 0.9,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.add_a_photo_outlined,
                          color: AppColors.primary,
                          size: 18,
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'التقط صورة واضحة للمنتج',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                            SizedBox(height: 1),
                            Text(
                              'تسهل التعرف السريع على الصنف في الفواتير',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: AppColors.ofMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary.withValues(
                              alpha: 0.1,
                            ),
                            foregroundColor: AppColors.ofPrimaryText(context),
                            backgroundBuilder: AppTheme.flatButtonBackground,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () => _pickImage(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_rounded, size: 14),
                          label: Text(
                            'الكاميرا',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            visualDensity: VisualDensity.compact,
                            side: BorderSide(
                              color: AppColors.ofBorder(context),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () => _pickImage(ImageSource.gallery),
                          icon: Icon(
                            Icons.photo_library_outlined,
                            size: 14,
                            color: AppColors.ofTextPrimary(context),
                          ),
                          label: Text(
                            'المعرض',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      IconButton(
                        tooltip: 'رابط صورة (URL)',
                        visualDensity: VisualDensity.compact,
                        style: IconButton.styleFrom(
                          backgroundColor: _showUrlField
                              ? AppColors.ofPrimarySoft(context)
                              : AppColors.ofSurface(context),
                          side: BorderSide(
                            color: _showUrlField
                                ? AppColors.ofPrimaryBorder(context)
                                : AppColors.ofBorder(context),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: Icon(
                          _showUrlField ? Icons.close : Icons.link_rounded,
                          size: 16,
                          color: _showUrlField
                              ? AppColors.primary
                              : AppColors.ofMuted(context),
                        ),
                        onPressed: () =>
                            setState(() => _showUrlField = !_showUrlField),
                      ),
                    ],
                  ),
                  if (_showUrlField) ...[
                    SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _urlCtrl,
                            decoration: InputDecoration(
                              hintText: 'https://example.com/product.jpg',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 6),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            minimumSize: const Size(0, 36),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () {
                            final u = _urlCtrl.text.trim();
                            if (u.isNotEmpty) {
                              setState(() {
                                _imageUrl = u;
                                _showUrlField = false;
                              });
                            }
                          },
                          child: Text('تطبيق', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          SizedBox(height: 10),
          Divider(height: 1),
          SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.view_in_ar_rounded,
                size: 18,
                color: _model3dCtrl.text.trim().isNotEmpty
                    ? AppColors.ofSuccess(context)
                    : AppColors.ofMuted(context),
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  _model3dCtrl.text.trim().isNotEmpty
                      ? 'مجسم 3D مرتبط: ${Uri.tryParse(_model3dCtrl.text.trim())?.pathSegments.lastOrNull ?? 'ملف 3D'}'
                      : 'مجسم 3D (.glb) - اختياري',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _model3dCtrl.text.trim().isNotEmpty
                        ? AppColors.ofSuccess(context)
                        : AppColors.ofTextSecondary(context),
                  ),
                ),
              ),
              if (_model3dCtrl.text.trim().isNotEmpty)
                IconButton(
                  tooltip: 'إزالة المجسم',
                  onPressed: () => setState(() => _model3dCtrl.clear()),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: AppColors.ofDanger(context),
                  ),
                ),
            ],
          ),
          SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isUploading ? null : _pickCloudModel3d,
                  icon: Icon(Icons.cloud_download_outlined, size: 17),
                  label: Text(
                    'جلب من السحابة',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isUploading ? null : _uploadModel3d,
                  icon: Icon(Icons.upload_file_rounded, size: 17),
                  label: Text(
                    'رفع من الجهاز',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBasicInfoCard() {
    return _buildCardWrapper(
      title: 'البيانات الأساسية',
      icon: Icons.info_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            autofocus: widget.product == null,
            decoration: InputDecoration(
              labelText: 'اسم المنتج *',
              hintText: 'مثال: شاحن TC ',
              prefixIcon: Icon(Icons.shopping_bag_outlined, size: 18),
              isDense: true,
            ),
          ),
          SizedBox(height: 10),
          TextField(
            controller: _category,
            decoration: InputDecoration(
              labelText: 'التصنيف',
              hintText: 'مثال: شواحن',
              prefixIcon: Icon(Icons.category_outlined, size: 18),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notes,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'وصف المنتج (يظهر للعميل)',
              hintText: 'مثال: شاحن سريع 25 واط مع كابل Type-C',
              prefixIcon: Icon(Icons.description_outlined, size: 18),
              isDense: true,
            ),
          ),
          if (_existingCategories.isNotEmpty) ...[
            SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.auto_awesome,
                  size: 13,
                  color: AppColors.ofMuted(context),
                ),
                SizedBox(width: 4),
                Text(
                  'تصنيفات سريعة:',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.ofMuted(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            SizedBox(height: 6),
            SizedBox(
              height: 30,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _existingCategories.length,
                separatorBuilder: (_, i) => SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final cat = _existingCategories[index];
                  final isSelected =
                      _category.text.trim().toLowerCase() == cat.toLowerCase();
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      setState(() {
                        _category.text = isSelected ? '' : cat;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.ofBg(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.ofBorder(context),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isSelected) ...[
                            Icon(Icons.check, size: 12, color: AppColors.white),
                            SizedBox(width: 4),
                          ],
                          Text(
                            cat,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? AppColors.white
                                  : AppColors.ofTextPrimary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBarcodeAndSkuCard() {
    return _buildCardWrapper(
      title: 'الباركود الشريطي ورمز المنتج (إدخال يدوي)',
      icon: Icons.view_week_rounded,
      trailing: Text(
        'منع تكرار ذكي',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppColors.ofMuted(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _barcode,
            decoration: InputDecoration(
              labelText: 'باركود المنتج الشريطي (Barcode) - يدوي أو مسح',
              hintText: 'اكتب الباركود الشريطي يدوياً أو استخدم الكاميرا',
              prefixIcon: const Icon(Icons.view_week_rounded, size: 20),
              isDense: true,
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_barcode.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, size: 16),
                      onPressed: () {
                        _barcode.clear();
                        setState(() {});
                      },
                    ),
                  IconButton(
                    tooltip: 'مسح الباركود الشريطي بالكاميرا (خطوط فقط)',
                    icon: Icon(
                      Icons.camera_alt_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    onPressed: () async {
                      final scanned = await showBarcodeScanner(
                        context,
                        title: 'مسح الباركود الشريطي',
                        hint: 'وجّه الكاميرا نحو الباركود الشريطي (الخطوط) فقط',
                      );
                      if (scanned != null && scanned.isNotEmpty) {
                        _barcode.text = scanned;
                        setState(() {});
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          if (_duplicateBarcodeProduct != null) ...[
            SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.ofDanger(context).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.ofDanger(context).withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 15,
                    color: AppColors.ofDanger(context),
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'الباركود مسجّل مسبقاً للمنتج: "${_duplicateBarcodeProduct!.name}"',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofDanger(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_barcode.text.trim().isNotEmpty) ...[
            SizedBox(height: 5),
            Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 13,
                  color: AppColors.ofSuccess(context),
                ),
                SizedBox(width: 4),
                Text(
                  'الباركود متاح ولا يوجد تكرار',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ofSuccess(context),
                  ),
                ),
              ],
            ),
          ],
          SizedBox(height: 10),

          TextField(
            controller: _sku,
            decoration: InputDecoration(
              labelText: 'رمز المنتج الداخلي (SKU / Code) - إدخال يدوي',
              prefixIcon: const Icon(Icons.tag_rounded, size: 18),
              isDense: true,
              hintText: 'اكتب رمز الصنف يدوياً (مثال: PRD-001 أو SKU-ALMARAI)',
              suffixIcon:
                  (_barcode.text.trim().isNotEmpty && _sku.text.trim().isEmpty)
                  ? InkWell(
                      onTap: () {
                        _sku.text = _barcode.text.trim();
                        setState(() {});
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        child: Text(
                          'نسخ الباركود',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
          if (_duplicateSkuProduct != null) ...[
            SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.ofDanger(context).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.ofDanger(context).withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 15,
                    color: AppColors.ofDanger(context),
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'رمز المنتج مسجّل مسبقاً للمنتج: "${_duplicateSkuProduct!.name}"',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofDanger(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_sku.text.trim().isNotEmpty) ...[
            SizedBox(height: 5),
            Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 13,
                  color: AppColors.ofSuccess(context),
                ),
                SizedBox(width: 4),
                Text(
                  'رمز المنتج متاح للتسجيل',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ofSuccess(context),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPricingAndStockCard() {
    return _buildCardWrapper(
      title: 'التسعير والمخزون',
      icon: Icons.payments_outlined,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: 'السعر الافتراضي *',
                    prefixIcon: Icon(Icons.monetization_on_outlined, size: 17),
                    suffixText: AppEnv.currency,
                    suffixStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ofMuted(context),
                    ),
                    isDense: true,
                  ),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _minStock,
                  keyboardType: TextInputType.number,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: 'حد تنبيه النقص',
                    prefixIcon: Icon(Icons.warning_amber_rounded, size: 17),
                    suffixText: 'قطعة',
                    suffixStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ofMuted(context),
                    ),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _discountPrice,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
            decoration: InputDecoration(
              labelText: 'سعر التخفيض للعميل (اختياري)',
              hintText: 'اتركه فارغاً إذا لم يكن هناك خصم',
              prefixIcon: Icon(Icons.local_offer_outlined, size: 17),
              suffixText: AppEnv.currency,
              suffixStyle: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.ofMuted(context),
              ),
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.ofBg(context).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.ofBorder(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color:
                  (_isActive
                          ? AppColors.ofSuccess(context)
                          : AppColors.ofMuted(context))
                      .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              _isActive
                  ? Icons.check_circle_rounded
                  : Icons.pause_circle_outline_rounded,
              size: 18,
              color: _isActive
                  ? AppColors.ofSuccess(context)
                  : AppColors.ofMuted(context),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isActive ? 'المنتج نشط ومتاح للطلب' : 'المنتج متوقف مؤقتاً',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _isActive
                        ? AppColors.ofTextPrimary(context)
                        : AppColors.ofMuted(context),
                  ),
                ),
                SizedBox(height: 1),
                Text(
                  _isActive
                      ? 'يمكن للمناديب إضافة هذا المنتج للفواتير'
                      : 'لن يظهر للمناديب في قائمة البيع',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.ofMuted(context),
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _isActive,
            activeThumbColor: AppColors.primary,
            onChanged: (v) => setState(() => _isActive = v),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(bool hasDuplicates, bool isNameEmpty) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        border: Border(
          top: BorderSide(
            color: AppColors.ofBorder(context).withValues(alpha: 0.8),
          ),
        ),
      ),
      child: Row(
        children: [
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'إلغاء',
              style: TextStyle(
                color: AppColors.ofMuted(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _isUploading || hasDuplicates || isNameEmpty
                  ? null
                  : _submit,
              icon: _isUploading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_rounded, size: 18),
              label: Text(
                widget.product == null ? 'إضافة المنتج' : 'حفظ التعديلات',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
