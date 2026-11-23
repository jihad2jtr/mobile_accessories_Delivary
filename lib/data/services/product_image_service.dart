import 'dart:convert';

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

  /// ضغط الصورة قبل الرفع لتوفير المساحة وسرعة التحميل
  /// يقوم بتصغير الأبعاد إلى أقصى حد 800px وضغط الجودة بصيغة JPEG
  static Uint8List compressImage(Uint8List rawBytes, {int maxDimension = 800, int quality = 75}) {
    try {
      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) return rawBytes;

      img.Image processed = decoded;

      // ضبط الأبعاد إذا كانت الصورة أكبر من 800 بكسل
      if (decoded.width > maxDimension || decoded.height > maxDimension) {
        if (decoded.width >= decoded.height) {
          processed = img.copyResize(decoded, width: maxDimension, interpolation: img.Interpolation.linear);
        } else {
          processed = img.copyResize(decoded, height: maxDimension, interpolation: img.Interpolation.linear);
        }
      }

      // ضغط الصورة إلى JPEG بجودة 75%
      final compressed = img.encodeJpg(processed, quality: quality);
      debugPrint('Product image compressed: ${rawBytes.length} bytes -> ${compressed.length} bytes');
      return Uint8List.fromList(compressed);
    } catch (e) {
      debugPrint('Image compression error, using raw bytes: $e');
      return rawBytes;
    }
  }

  /// معالجة ورفع صورة المنتج إلى Supabase Storage مع توفير بديل تلقائي Base64 في حال عدم إنشاء الوعاء
  Future<String> processAndUploadImage(Uint8List rawBytes) async {
    // 1) ضغط الصورة أولاً
    final compressedBytes = compressImage(rawBytes);

    // 2) محاولة الرفع إلى Supabase Storage (product-images bucket)
    try {
      final ext = 'jpg';
      final fileName = 'p_${DateTime.now().millisecondsSinceEpoch}_${const Uuid().v4().substring(0, 6)}.$ext';
      final path = 'products/$fileName';

      final storage = _client.storage.from('product-images');
      await storage.uploadBinary(
        path,
        compressedBytes,
        fileOptions: const FileOptions(
          contentType: 'image/jpeg',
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
    return 'data:image/jpeg;base64,$base64String';
  }
}
