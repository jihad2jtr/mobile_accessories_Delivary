import 'dart:developer' as dev;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../models/catalog_models.dart';

/// المنتجات + المخزن العام + مخزون السيارات + حركات المخزون.
class CatalogRepository {
  CatalogRepository(this._client);

  final SupabaseClient _client;

  // ==========================================================
  //  المنتجات (التعريف)
  // ==========================================================
  Future<List<Product>> listProducts({
    bool onlyActive = false,
    String? search,
  }) async {
    var query = _client.from('products').select();
    if (onlyActive) {
      query = query.eq('is_active', true);
    }
    if (search != null && search.trim().isNotEmpty) {
      final term = '%${search.trim()}%';
      query = query.or('name.ilike.$term,sku.ilike.$term,category.ilike.$term');
    }
    final rows = await query.order('name');
    return rows.map((e) => Product.fromJson(e)).toList();
  }

  /// البحث عن منتج بواسطة الباركود (للتحقق من التكرار)
  Future<Product?> findProductByBarcode(String barcode, {String? excludeId}) async {
    final clean = barcode.trim();
    if (clean.isEmpty) return null;
    try {
      final rows = await _client
          .from('products')
          .select()
          .ilike('barcode', clean)
          .limit(5);
      for (final r in rows) {
        final p = Product.fromJson(r);
        if (excludeId != null && p.id == excludeId) continue;
        if (p.barcode?.trim().toLowerCase() == clean.toLowerCase()) {
          return p;
        }
      }
      return null;
    } catch (_) {
      // احتياطي فقط إذا تعذّر الاستعلام المباشر على عمود barcode
      final all = await listProducts();
      for (final p in all) {
        if (excludeId != null && p.id == excludeId) continue;
        if (p.barcode?.trim().toLowerCase() == clean.toLowerCase()) {
          return p;
        }
      }
      return null;
    }
  }

  /// البحث عن منتج بواسطة رمز المنتج SKU (للتحقق من التكرار)
  Future<Product?> findProductBySku(String sku, {String? excludeId}) async {
    final clean = sku.trim();
    if (clean.isEmpty) return null;
    try {
      final rows = await _client
          .from('products')
          .select()
          .ilike('sku', clean)
          .limit(5);
      for (final r in rows) {
        final p = Product.fromJson(r);
        if (excludeId != null && p.id == excludeId) continue;
        if (p.sku?.trim().toLowerCase() == clean.toLowerCase()) {
          return p;
        }
      }
      return null;
    } catch (_) {
      final all = await listProducts();
      for (final p in all) {
        if (excludeId != null && p.id == excludeId) continue;
        if (p.sku?.trim().toLowerCase() == clean.toLowerCase()) {
          return p;
        }
      }
      return null;
    }
  }

  Future<Product> createProduct(Product product, String ownerId) async {
    // 1) فحص ومنع تكرار الباركود
    if (product.barcode != null && product.barcode!.trim().isNotEmpty) {
      final dup = await findProductByBarcode(product.barcode!.trim());
      if (dup != null) {
        throw AppException(
          'الباركود "${product.barcode}" مسجّل مسبقاً للمنتج: "${dup.name}"',
        );
      }
    }

    // 2) فحص ومنع تكرار رمز المنتج (SKU)
    if (product.sku != null && product.sku!.trim().isNotEmpty) {
      final dup = await findProductBySku(product.sku!.trim());
      if (dup != null) {
        throw AppException(
          'رمز المنتج "${product.sku}" مسجّل مسبقاً للمنتج: "${dup.name}"',
        );
      }
    }

    // 3) الحفظ مع المعالجة الذكية في حال عدم تنفيذ migration الأعمدة بعد
    final data = {...product.toInsert(), 'created_by': ownerId};
    try {
      final row = await _client
          .from('products')
          .insert(data)
          .select()
          .single();
      return Product.fromJson(row);
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw AppException('رمز المنتج أو الباركود مسجّل مسبقاً ولا يمكن تكراره');
      }
      // إذا كانت أعمدة barcode أو image_url غير مضافة في جدول products
      if (e.message.contains('barcode') || e.message.contains('image_url')) {
        final fallback = Map<String, dynamic>.from(data);
        fallback.remove('barcode');
        fallback.remove('image_url');
        final tags = [
          if (product.barcode != null) '[barcode:${product.barcode}]',
          if (product.imageUrl != null) '[image:${product.imageUrl}]',
          if (product.notes != null) product.notes!,
        ].join(' ');
        fallback['notes'] = tags.isEmpty ? null : tags;

        final row = await _client
            .from('products')
            .insert(fallback)
            .select()
            .single();
        return Product.fromJson(row);
      }
      rethrow;
    }
  }

  Future<Product> updateProduct(String id, Product product) async {
    // 1) فحص ومنع تكرار الباركود لمنتج آخر
    if (product.barcode != null && product.barcode!.trim().isNotEmpty) {
      final dup = await findProductByBarcode(product.barcode!.trim(), excludeId: id);
      if (dup != null) {
        throw AppException(
          'الباركود "${product.barcode}" مسجّل مسبقاً للمنتج: "${dup.name}"',
        );
      }
    }

    // 2) فحص ومنع تكرار رمز المنتج (SKU) لمنتج آخر
    if (product.sku != null && product.sku!.trim().isNotEmpty) {
      final dup = await findProductBySku(product.sku!.trim(), excludeId: id);
      if (dup != null) {
        throw AppException(
          'رمز المنتج "${product.sku}" مسجّل مسبقاً للمنتج: "${dup.name}"',
        );
      }
    }

    final data = product.toUpdate();
    try {
      final row = await _client
          .from('products')
          .update(data)
          .eq('id', id)
          .select()
          .single();
      return Product.fromJson(row);
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw AppException('رمز المنتج أو الباركود مسجّل مسبقاً ولا يمكن تكراره');
      }
      if (e.message.contains('barcode') || e.message.contains('image_url')) {
        final fallback = Map<String, dynamic>.from(data);
        fallback.remove('barcode');
        fallback.remove('image_url');
        final tags = [
          if (product.barcode != null) '[barcode:${product.barcode}]',
          if (product.imageUrl != null) '[image:${product.imageUrl}]',
          if (product.notes != null) product.notes!,
        ].join(' ');
        fallback['notes'] = tags.isEmpty ? null : tags;

        final row = await _client
            .from('products')
            .update(fallback)
            .eq('id', id)
            .select()
            .single();
        return Product.fromJson(row);
      }
      rethrow;
    }
  }

  // ==========================================================
  //  المخزن العام (الإدارة فقط — RLS يحجبها عن المندوب)
  // ==========================================================
  Future<List<CentralStockRow>> listCentralStock({String? search}) async {
    // نبدأ من products لضمان ظهور المنتجات التي لا يوجد لها صف مخزون بعد
    var query = _client
        .from('products')
        .select('*, central_stock(quantity, updated_at)');
    if (search != null && search.trim().isNotEmpty) {
      final term = '%${search.trim()}%';
      query = query.or('name.ilike.$term,sku.ilike.$term');
    }
    final rows = await query.order('name');

    return rows.map((raw) {
      final map = Map<String, dynamic>.from(raw);
      final cs = map['central_stock'];
      return CentralStockRow(
        product: Product.fromJson(map),
        quantity: cs is Map ? (cs['quantity'] as num?)?.toInt() ?? 0 : 0,
        updatedAt: cs is Map ? DateTime.tryParse('${cs['updated_at']}') : null,
      );
    }).toList();
  }

  /// إضافة كمية للمخزن العام (RPC ذرية)
  Future<int> receiveCentralStock({
    required String productId,
    required int quantity,
    String? note,
    String movementType = 'central_receipt',
  }) async {
    final res = await _client.rpc('admin_receive_central_stock', params: {
      'p_product_id': productId,
      'p_quantity': quantity,
      'p_note': note,
      'p_movement_type': movementType,
    });
    return (Map<String, dynamic>.from(res as Map)['central_stock'] as num?)
            ?.toInt() ??
        0;
  }

  /// تعديل كمية المخزن العام إلى قيمة محددة (RPC ذرية)
  Future<int> adjustCentralStock({
    required String productId,
    required int newQuantity,
    String? note,
  }) async {
    final res = await _client.rpc('admin_adjust_central_stock', params: {
      'p_product_id': productId,
      'p_new_quantity': newQuantity,
      'p_note': note,
    });
    return (Map<String, dynamic>.from(res as Map)['central_stock'] as num?)
            ?.toInt() ??
        0;
  }

  // ==========================================================
  //  مخزون السيارات
  // ==========================================================
  /// تحميل كمية من المخزن العام إلى سيارة (RPC ذرية)
  Future<Map<String, dynamic>> loadToVehicle({
    required String vehicleId,
    required String productId,
    required int quantity,
    String? note,
  }) async {
    final res = await _client.rpc('admin_load_to_vehicle', params: {
      'p_vehicle_id': vehicleId,
      'p_product_id': productId,
      'p_quantity': quantity,
      'p_note': note,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  /// إرجاع كمية من بضاعة السيارة إلى المخزن العام
  Future<Map<String, dynamic>> returnFromVehicle({
    required String vehicleId,
    required String productId,
    required int quantity,
    String? note,
  }) async {
    try {
      final res = await _client.rpc('admin_return_from_vehicle', params: {
        'p_vehicle_id': vehicleId,
        'p_product_id': productId,
        'p_quantity': quantity,
        'p_note': note,
      });
      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' ||
          e.message.contains('admin_return_from_vehicle') ||
          e.message.contains('function') ||
          e.code == '42883') {
        // Fallback في حال لم تكن دالة الـ RPC منشورة بعد على الخادم
        final vStock = await _client
            .from('vehicle_stock')
            .select('quantity')
            .eq('vehicle_id', vehicleId)
            .eq('product_id', productId)
            .maybeSingle();
        final currentVQty = (vStock?['quantity'] as num?)?.toInt() ?? 0;
        if (currentVQty < quantity) {
          throw AppException(
              'الكمية المراد إرجاعها ($quantity) أكبر من المتوفر في السيارة ($currentVQty)');
        }
        final newVQty = currentVQty - quantity;
        if (newVQty <= 0) {
          // إذا نفذت الكمية في السيارة بالكامل (0)، يُحذف الصف من مخزون السيارة
          await _client
              .from('vehicle_stock')
              .delete()
              .eq('vehicle_id', vehicleId)
              .eq('product_id', productId);
        } else {
          await _client
              .from('vehicle_stock')
              .update({
                'quantity': newVQty,
                'updated_at': DateTime.now().toIso8601String(),
              })
              .eq('vehicle_id', vehicleId)
              .eq('product_id', productId);
        }

        final cStock = await _client
            .from('central_stock')
            .select('quantity')
            .eq('product_id', productId)
            .maybeSingle();
        final currentCQty = (cStock?['quantity'] as num?)?.toInt() ?? 0;
        final newCQty = currentCQty + quantity;
        await _client.from('central_stock').upsert({
          'product_id': productId,
          'quantity': newCQty,
          'updated_at': DateTime.now().toIso8601String(),
        });

        final prod = await _client
            .from('products')
            .select('name')
            .eq('id', productId)
            .maybeSingle();
        final prodName = prod?['name'] as String? ?? '';
        final userId = _client.auth.currentUser?.id;

        await _client.from('stock_movements').insert({
          'movement_type': 'return',
          'product_id': productId,
          'product_name': prodName,
          'quantity': quantity,
          'vehicle_id': vehicleId,
          'central_stock_after': newCQty,
          'vehicle_stock_after': newVQty,
          'note': note ?? 'إرجاع من السيارة إلى المخزن العام',
          'created_by': userId,
        });

        return {
          'ok': true,
          'central_stock': newCQty,
          'vehicle_stock': newVQty,
        };
      }
      rethrow;
    }
  }

  /// مخزون سيارة معيّنة (RLS: المندوب يرى سيارته فقط — يُستثنى أي منتج كميته 0)
  Future<List<VehicleStockRow>> listVehicleStock(
    String vehicleId, {
    String? search,
  }) async {
    try {
      var query = _client
          .from('vehicle_stock')
          .select('*, products(*)')
          .eq('vehicle_id', vehicleId)
          .gt('quantity', 0);
      final rows = await query.order('updated_at', ascending: false);
      final list = rows
          .map((e) => VehicleStockRow.fromJson(e))
          .where((e) => e.quantity > 0)
          .toList();
      if (search != null && search.trim().isNotEmpty) {
        final term = search.trim().toLowerCase();
        return list
            .where((e) =>
                e.productName.toLowerCase().contains(term) ||
                (e.barcode ?? '').toLowerCase().contains(term) ||
                (e.sku ?? '').toLowerCase().contains(term))
            .toList();
      }
      return list;
    } catch (e, st) {
      dev.log('listVehicleStock error: $e', stackTrace: st);
      try {
        final rows = await _client
            .from('vehicle_stock')
            .select('*')
            .eq('vehicle_id', vehicleId)
            .gt('quantity', 0)
            .order('updated_at', ascending: false);
        return rows
            .map((e) => VehicleStockRow.fromJson(e))
            .where((e) => e.quantity > 0)
            .toList();
      } catch (_) {
        rethrow;
      }
    }
  }

  // ==========================================================
  //  حركات المخزون (الإدارة فقط)
  // ==========================================================
  Future<List<StockMovement>> listStockMovements({
    int limit = 100,
    String? productId,
    String? vehicleId,
  }) async {
    var query = _client.from('stock_movements').select();
    if (productId != null) query = query.eq('product_id', productId);
    if (vehicleId != null) query = query.eq('vehicle_id', vehicleId);
    final rows = await query.order('created_at', ascending: false).limit(limit);
    return rows.map((e) => StockMovement.fromJson(e)).toList();
  }

  // ==========================================================
  //  العروض والتخفيضات (offers)
  // ==========================================================
  Future<List<AppOffer>> listOffers({bool onlyActive = false}) async {
    try {
      var query = _client.from('offers').select('*, products(name)');
      if (onlyActive) {
        query = query.eq('is_active', true);
      }
      final rows = await query.order('created_at', ascending: false);
      return rows.map((e) => AppOffer.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  Future<AppOffer> createOffer({
    required String title,
    required String imageUrl,
    String? description,
    String? productId,
  }) async {
    final row = await _client
        .from('offers')
        .insert({
          'title': title.trim(),
          'description': (description?.trim().isEmpty ?? true)
              ? null
              : description!.trim(),
          'image_url': imageUrl.trim(),
          'product_id': (productId?.isEmpty ?? true) ? null : productId,
          'is_active': true,
        })
        .select('*, products(name)')
        .single();
    return AppOffer.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> setOfferActive(String id, bool isActive) async {
    await _client.from('offers').update({'is_active': isActive}).eq('id', id);
  }

  Future<void> deleteOffer(String id) async {
    await _client.from('offers').delete().eq('id', id);
  }

  /// إرسال إشعار للعملاء بتوفر عرض جديد (في جدول التنبيهات + Push)
  Future<void> sendOfferNotification({
    required String title,
    required String body,
    String? offerId,
  }) async {
    await _client.from('notifications').insert({
      'target_role': 'customer',
      'type': 'offer',
      'title': title,
      'body': body,
      'data': {
        'offer_id': ?offerId,
      },
    });
    try {
      await _client.functions.invoke(
        'send-push-notification',
        body: {
          'record': {
            'target_role': 'customer',
            'type': 'offer',
            'title': title,
            'body': body,
            if (offerId != null) 'data': {'offer_id': offerId},
          },
        },
      );
    } catch (_) {
      // لا نُفشل العملية إذا لم تكن دالة Edge منشورة بعد
    }
  }

  // ==========================================================
  //  قسم الضمان (product_warranties)
  // ==========================================================
  Future<List<ProductWarranty>> listWarranties() async {
    try {
      final rows = await _client
          .from('product_warranties')
          .select('*, products(name, barcode, sku, image_url)')
          .order('created_at', ascending: false);
      return rows
          .map((e) => ProductWarranty.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<ProductWarranty> upsertWarranty({
    required String productId,
    required DateTime expiresAt,
    String? note,
    bool isActive = true,
  }) async {
    final dateStr =
        '${expiresAt.year.toString().padLeft(4, '0')}-${expiresAt.month.toString().padLeft(2, '0')}-${expiresAt.day.toString().padLeft(2, '0')}';
    final row = await _client
        .from('product_warranties')
        .upsert({
          'product_id': productId,
          'warranty_expires_at': dateStr,
          'note': (note?.trim().isEmpty ?? true) ? null : note!.trim(),
          'is_active': isActive,
        }, onConflict: 'product_id')
        .select('*, products(name, barcode, sku, image_url)')
        .single();
    return ProductWarranty.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteWarranty(String id) async {
    await _client.from('product_warranties').delete().eq('id', id);
  }

  Future<WarrantyCheckResult> checkWarrantyByCode(String code) async {
    final res = await _client.rpc(
      'check_product_warranty_by_code',
      params: {'p_code': code.trim()},
    );
    if (res is Map) {
      return WarrantyCheckResult.fromJson(Map<String, dynamic>.from(res));
    }
    return const WarrantyCheckResult(found: false);
  }

  // ==========================================================
  //  الجوالات (phones)
  // ==========================================================
  Future<List<PhoneItem>> listPhones({bool onlyActive = false}) async {
    try {
      var query = _client.from('phones').select();
      if (onlyActive) {
        query = query.eq('is_active', true);
      }
      final rows = await query.order('brand').order('model_name');
      return rows
          .map((e) => PhoneItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      dev.log('listPhones failed: $e', name: 'CatalogRepository');
      rethrow;
    }
  }

  Future<PhoneItem> createPhone({
    required String brand,
    required String modelName,
    required double price,
    required String ram,
    required String storage,
    bool isActive = true,
  }) async {
    final row = await _client
        .from('phones')
        .insert({
          'brand': brand.trim(),
          'model_name': modelName.trim(),
          'price': price,
          'ram': ram.trim(),
          'storage': storage.trim(),
          'is_active': isActive,
        })
        .select()
        .single();
    return PhoneItem.fromJson(Map<String, dynamic>.from(row));
  }

  Future<PhoneItem> updatePhone({
    required String id,
    required String brand,
    required String modelName,
    required double price,
    required String ram,
    required String storage,
    bool isActive = true,
  }) async {
    final row = await _client
        .from('phones')
        .update({
          'brand': brand.trim(),
          'model_name': modelName.trim(),
          'price': price,
          'ram': ram.trim(),
          'storage': storage.trim(),
          'is_active': isActive,
        })
        .eq('id', id)
        .select()
        .single();
    return PhoneItem.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deletePhone(String id) async {
    await _client.from('phones').delete().eq('id', id);
  }

  /// تفعيل أو تعطيل ظهور كل الجوالات للعملاء دفعة واحدة.
  Future<void> setAllPhonesActive(bool isActive) async {
    await _client
        .from('phones')
        .update({'is_active': isActive})
        .neq('id', '00000000-0000-0000-0000-000000000000');
  }

  /// استيراد نشرة جوالات (دمج/تحديث أو استبدال كامل).
  Future<({int inserted, int updated})> bulkImportPhones(
    List<Map<String, dynamic>> items, {
    bool replaceAll = false,
  }) async {
    if (items.isEmpty) return (inserted: 0, updated: 0);
    final nowIso = DateTime.now().toUtc().toIso8601String();

    if (replaceAll) {
      await _client
          .from('phones')
          .delete()
          .neq('id', '00000000-0000-0000-0000-000000000000');
      final stamped = items.map((e) => {...e, 'updated_at': nowIso}).toList();
      await _client.from('phones').insert(stamped);
      return (inserted: stamped.length, updated: 0);
    }

    final existing = await listPhones();
    String keyOf(String b, String m, String r, String s) =>
        '${b.trim().toLowerCase()}|${m.trim().toLowerCase()}|${r.trim().toLowerCase()}|${s.trim().toLowerCase()}';

    final existingByKey = <String, PhoneItem>{
      for (final p in existing)
        keyOf(p.brand, p.modelName, p.ram, p.storage): p,
    };

    final toInsert = <Map<String, dynamic>>[];
    var updated = 0;

    for (final item in items) {
      final k = keyOf(
        item['brand'] as String,
        item['model_name'] as String,
        item['ram'] as String,
        item['storage'] as String,
      );
      final match = existingByKey[k];
      if (match != null) {
        await _client.from('phones').update({
          'price': item['price'],
          'is_active': item['is_active'] ?? true,
        }).eq('id', match.id);
        updated++;
      } else {
        toInsert.add(item);
      }
    }

    if (toInsert.isNotEmpty) {
      await _client.from('phones').insert(toInsert);
    }

    return (inserted: toInsert.length, updated: updated);
  }

  // ==========================================================
  //  عروض الكمية للمنتجات (product_quantity_offers)
  // ==========================================================
  Future<List<ProductQuantityOffer>> listProductQuantityOffers({
    bool onlyActive = false,
    String? productId,
  }) async {
    try {
      var query = _client
          .from('product_quantity_offers')
          .select('*, products(name, default_price, image_url)');
      if (onlyActive) query = query.eq('is_active', true);
      if (productId != null) query = query.eq('product_id', productId);
      final rows = await query.order('min_quantity', ascending: true);
      return rows
          .map(
            (e) => ProductQuantityOffer.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<ProductQuantityOffer> upsertProductQuantityOffer({
    String? id,
    required String productId,
    required int minQuantity,
    required OfferDiscountType discountType,
    required double discountValue,
    String? title,
    bool isActive = true,
  }) async {
    final payload = {
      'product_id': productId,
      'min_quantity': minQuantity,
      'discount_type': discountType.db,
      'discount_value': discountValue,
      'title': (title?.trim().isEmpty ?? true) ? null : title!.trim(),
      'is_active': isActive,
    };
    final Map<String, dynamic> row;
    if (id != null && id.isNotEmpty) {
      row = await _client
          .from('product_quantity_offers')
          .update(payload)
          .eq('id', id)
          .select('*, products(name, default_price, image_url)')
          .single();
    } else {
      row = await _client
          .from('product_quantity_offers')
          .upsert(payload, onConflict: 'product_id,min_quantity')
          .select('*, products(name, default_price, image_url)')
          .single();
    }
    return ProductQuantityOffer.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> setProductQuantityOfferActive(String id, bool isActive) async {
    await _client
        .from('product_quantity_offers')
        .update({'is_active': isActive})
        .eq('id', id);
  }

  Future<void> deleteProductQuantityOffer(String id) async {
    await _client.from('product_quantity_offers').delete().eq('id', id);
  }

  // ==========================================================
  //  عروض إجمالي الفاتورة (invoice_threshold_offers)
  // ==========================================================
  Future<List<InvoiceThresholdOffer>> listInvoiceThresholdOffers({
    bool onlyActive = false,
  }) async {
    try {
      var query = _client.from('invoice_threshold_offers').select();
      if (onlyActive) query = query.eq('is_active', true);
      final rows = await query.order('min_invoice_total', ascending: true);
      return rows
          .map(
            (e) => InvoiceThresholdOffer.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<InvoiceThresholdOffer> saveInvoiceThresholdOffer({
    String? id,
    required String title,
    required double minInvoiceTotal,
    required InvoiceOfferDiscountType discountType,
    required double discountValue,
    bool isActive = true,
  }) async {
    final payload = {
      'title': title.trim(),
      'min_invoice_total': minInvoiceTotal,
      'discount_type': discountType.db,
      'discount_value': discountValue,
      'is_active': isActive,
    };
    final Map<String, dynamic> row;
    if (id != null && id.isNotEmpty) {
      row = await _client
          .from('invoice_threshold_offers')
          .update(payload)
          .eq('id', id)
          .select()
          .single();
    } else {
      row = await _client
          .from('invoice_threshold_offers')
          .insert(payload)
          .select()
          .single();
    }
    return InvoiceThresholdOffer.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> setInvoiceThresholdOfferActive(String id, bool isActive) async {
    await _client
        .from('invoice_threshold_offers')
        .update({'is_active': isActive})
        .eq('id', id);
  }

  Future<void> deleteInvoiceThresholdOffer(String id) async {
    await _client.from('invoice_threshold_offers').delete().eq('id', id);
  }

  // ==========================================================
  //  حسومات/أسعار المحل المخصصة للمنتجات (shop_product_discounts)
  // ==========================================================
  Future<List<ShopProductDiscount>> listShopProductDiscounts({
    String? shopId,
    bool onlyActive = false,
  }) async {
    try {
      var query = _client
          .from('shop_product_discounts')
          .select('*, products(name, default_price, image_url)');
      if (shopId != null && shopId.isNotEmpty) {
        query = query.eq('shop_id', shopId);
      }
      if (onlyActive) query = query.eq('is_active', true);
      final rows = await query.order('created_at', ascending: false);
      return rows
          .map(
            (e) => ShopProductDiscount.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<ShopProductDiscount> upsertShopProductDiscount({
    required String shopId,
    required String productId,
    required OfferDiscountType discountType,
    required double discountValue,
    String? note,
    bool isActive = true,
  }) async {
    final row = await _client
        .from('shop_product_discounts')
        .upsert({
          'shop_id': shopId,
          'product_id': productId,
          'discount_type': discountType.db,
          'discount_value': discountValue,
          'note': (note?.trim().isEmpty ?? true) ? null : note!.trim(),
          'is_active': isActive,
        }, onConflict: 'shop_id,product_id')
        .select('*, products(name, default_price, image_url)')
        .single();
    return ShopProductDiscount.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteShopProductDiscount(String id) async {
    await _client.from('shop_product_discounts').delete().eq('id', id);
  }

  // ==========================================================
  //  صفحات المتجر الديناميكية للعميل (customer_store_pages)
  // ==========================================================
  Future<List<CustomerStorePage>> listCustomerStorePages({
    bool onlyVisible = false,
  }) async {
    try {
      var query = _client.from('customer_store_pages').select();
      if (onlyVisible) query = query.eq('is_visible', true);
      final rows = await query
          .order('sort_order', ascending: true)
          .order('created_at', ascending: true);
      return rows
          .map((e) => CustomerStorePage.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<CustomerStorePage> createCustomerStorePage(
    CustomerStorePage page,
  ) async {
    final row = await _client
        .from('customer_store_pages')
        .insert(page.toPayload())
        .select()
        .single();
    return CustomerStorePage.fromJson(Map<String, dynamic>.from(row));
  }

  Future<CustomerStorePage> updateCustomerStorePage(
    CustomerStorePage page,
  ) async {
    final row = await _client
        .from('customer_store_pages')
        .update(page.toPayload())
        .eq('id', page.id)
        .select()
        .single();
    return CustomerStorePage.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteCustomerStorePage(String id) async {
    await _client.from('customer_store_pages').delete().eq('id', id);
  }

  // ==========================================================
  //  منشورات وعروض الإدارة (admin_posts) — صفحة الأخبار
  // ==========================================================
  Future<List<AdminPost>> listAdminPosts({bool onlyActive = false}) async {
    try {
      var query = _client.from('admin_posts').select('*, products(name)');
      if (onlyActive) query = query.eq('is_active', true);
      final rows = await query
          .order('is_pinned', ascending: false)
          .order('created_at', ascending: false)
          .limit(100);
      return rows
          .map((e) => AdminPost.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<AdminPost> createAdminPost(AdminPost post) async {
    final row = await _client
        .from('admin_posts')
        .insert(post.toPayload())
        .select('*, products(name)')
        .single();
    return AdminPost.fromJson(Map<String, dynamic>.from(row));
  }

  Future<AdminPost> updateAdminPost(AdminPost post) async {
    final row = await _client
        .from('admin_posts')
        .update(post.toPayload())
        .eq('id', post.id)
        .select('*, products(name)')
        .single();
    return AdminPost.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteAdminPost(String id) async {
    await _client.from('admin_posts').delete().eq('id', id);
  }
}
