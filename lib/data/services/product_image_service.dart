import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// خدمة معالجة وضغط ورفع صور المنتجات إلى قاعدة البيانات / Supabase Storage
class ProductImageService {
  ProductImageService(this._client);

  final SupabaseClient _client;
  final ImagePicker _picker = ImagePicker();

  /// التقاط صورة من الكاميرا
  Future<XFile?> pickFromCamera() async {
    try {
      return await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
      );
    } catch (e) {
      debugPrint('Error picking from camera: $e');
      return null;
    }
  }

  /// اختيار صورة من المعرض
  Future<XFile?> pickFromGallery() async {
    try {
      return await _picker.pickImage(
        source: ImageSource.gallery,
      );
    } catch (e) {
      debugPrint('Error picking from gallery: $e');
      return null;
    }
  }

  /// فحص ما إذا كانت الصورة تحتوي على شفافية أو بصيغة PNG
  static bool isPngOrHasAlpha(Uint8List rawBytes, img.Image? decoded) {
    if (decoded != null && decoded.hasAlpha) return true;
    if (rawBytes.length >= 8 &&
        rawBytes[0] == 0x89 &&
        rawBytes[1] == 0x50 &&
        rawBytes[2] == 0x4E &&
        rawBytes[3] == 0x47) {
      return true;
    }
    return false;
  }

  /// ضغط الصورة قبل الرفع لتوفير المساحة وسرعة التحميل مع الحفاظ التام على شفافية PNG
  static (Uint8List bytes, bool isPng) compressImage(
    Uint8List rawBytes, {
    int maxDimension = 800,
    int quality = 75,
  }) {
    try {
      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) return (rawBytes, false);

      final hasAlpha = isPngOrHasAlpha(rawBytes, decoded);

      img.Image processed = decoded;

      // ضبط الأبعاد إذا كانت الصورة أكبر من 800 بكسل
      if (decoded.width > maxDimension || decoded.height > maxDimension) {
        if (decoded.width >= decoded.height) {
          processed = img.copyResize(decoded, width: maxDimension, interpolation: img.Interpolation.linear);
        } else {
          processed = img.copyResize(decoded, height: maxDimension, interpolation: img.Interpolation.linear);
        }
      }

      Uint8List compressed;
      if (hasAlpha) {
        // الحفاظ على شفافية صورة PNG
        compressed = Uint8List.fromList(img.encodePng(processed, level: 6));
        debugPrint('PNG product image preserved with transparency: ${rawBytes.length} -> ${compressed.length} bytes');
      } else {
        // ضغط الصورة إلى JPEG بجودة 75% للصور غير الشفافة
        compressed = Uint8List.fromList(img.encodeJpg(processed, quality: quality));
        debugPrint('JPEG product image compressed: ${rawBytes.length} -> ${compressed.length} bytes');
      }
      return (compressed, hasAlpha);
    } catch (e) {
      debugPrint('Image compression error, using raw bytes: $e');
      return (rawBytes, false);
    }
  }

  /// دالة مساعدة لتشغيل ضغط الصورة على Isolate مستقل عبر compute()
  static (Uint8List bytes, bool isPng) _compressInIsolate(Uint8List rawBytes) =>
      compressImage(rawBytes);

  /// معالجة ورفع صورة المنتج إلى Supabase Storage مع توفير بديل تلقائي Base64 في حال عدم إنشاء الوعاء
  Future<String> processAndUploadImage(Uint8List rawBytes) async {
    // 1) ضغط ومعالجة الصورة على خيط خلفي لمنع تجميد واجهة المستخدم
    final (compressedBytes, isPng) = await compute(_compressInIsolate, rawBytes);
    final ext = isPng ? 'png' : 'jpg';
    final contentType = isPng ? 'image/png' : 'image/jpeg';

    // 2) محاولة الرفع إلى Supabase Storage (product-images bucket)
    try {
      final fileName = 'p_${DateTime.now().millisecondsSinceEpoch}_${const Uuid().v4().substring(0, 6)}.$ext';
      final path = 'products/$fileName';

      final storage = _client.storage.from('product-images');
      await storage.uploadBinary(
        path,
        compressedBytes,
        fileOptions: FileOptions(
          contentType: contentType,
          upsert: true,
        ),
      );

      final publicUrl = storage.getPublicUrl(path);
      if (publicUrl.isNotEmpty) {
        return publicUrl;
      }
    } catch (e) {
      debugPrint('Supabase storage upload failed, falling back to data URL: $e');
    }

    // 3) بديل ذكي: حفظ الصورة المضغوطة مباشرة كـ Data URI (Base64) داخل قاعدة البيانات
    final base64String = base64Encode(compressedBytes);
    return 'data:$contentType;base64,$base64String';
  }

  /// اختيار ملف مجسم 3D (.glb / .gltf) من الجهاز ورفعه إلى Supabase Storage.
  Future<String?> pickAndUploadModel3d() async {
    final result = await FilePicker.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;

    final file = result.files.first;
    final name = file.name;
    final lower = name.toLowerCase();
    if (!lower.endsWith('.glb') && !lower.endsWith('.gltf')) {
      throw Exception('يرجى اختيار ملف بصيغة .glb أو .gltf');
    }

    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      throw Exception('تعذر قراءة بيانات الملف');
    }

    final cleanName = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}_${const Uuid().v4().substring(0, 6)}_$cleanName';
    final contentType =
        lower.endsWith('.gltf') ? 'model/gltf+json' : 'model/gltf-binary';

    // محاولة الرفع إلى product-models أولاً، ثم product-images/models كبديل
    final targets = [
      (bucket: 'product-models', path: fileName),
      (bucket: 'product-images', path: 'models/$fileName'),
    ];

    Object? lastError;
    for (final t in targets) {
      try {
        final storage = _client.storage.from(t.bucket);
        await storage.uploadBinary(
          t.path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
        final publicUrl = storage.getPublicUrl(t.path);
        if (publicUrl.isNotEmpty) return publicUrl;
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('تعذر رفع المجسم: $lastError');
  }

  /// جلب قائمة ملفات الـ 3D (.glb / .gltf) الموجودة في Supabase Storage.
  Future<List<({String name, String url})>> listCloudModels() async {
    final results = <({String name, String url})>[];
    final seenUrls = <String>{};

    final locations = [
      (bucket: 'product-models', prefix: ''),
      (bucket: 'models', prefix: ''),
      (bucket: 'product-images', prefix: 'models'),
      (bucket: 'product-images', prefix: ''),
    ];

    for (final loc in locations) {
      try {
        final storage = _client.storage.from(loc.bucket);
        final items = await storage.list(
          path: loc.prefix.isEmpty ? null : loc.prefix,
        );
        for (final item in items) {
          final lower = item.name.toLowerCase();
          if (!lower.endsWith('.glb') && !lower.endsWith('.gltf')) continue;
          final fullPath =
              loc.prefix.isEmpty ? item.name : '${loc.prefix}/${item.name}';
          final url = storage.getPublicUrl(fullPath);
          if (seenUrls.add(url)) {
            results.add((name: item.name, url: url));
          }
        }
      } catch (_) {
        // تجاهل الـ Bucket غير الموجود
      }
    }

    results.sort((a, b) => a.name.compareTo(b.name));
    return results;
  }
}
