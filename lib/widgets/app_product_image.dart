import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// ويدجت عرض صورة المنتج:
/// - يدعم روابط الويب (HTTPS / HTTP)
/// - يدعم الصور المضمنة بصيغة Base64 Data URI (data:image/...)
/// - يستخدم كاش للذاكرة والقرص للصور الشبكية
/// - يظهر بديلاً أنيقاً (Placeholder) في حال عدم توفر الصورة أو حدوث خطأ
class AppProductThumbnail extends StatelessWidget {
  const AppProductThumbnail({
    super.key,
    required this.imageUrl,
    this.size = 40,
    this.borderRadius = 8,
    this.color = AppColors.primary,
    this.transparent = false,
    this.fit = BoxFit.cover,
  });

  final String? imageUrl;
  final double size;
  final double borderRadius;
  final Color color;
  final bool transparent;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();

    if (url == null || url.isEmpty) {
      return _buildPlaceholder();
    }

    // صورة Base64 Data URI
    if (url.startsWith('data:image')) {
      try {
        final commaIndex = url.indexOf(',');
        if (commaIndex != -1) {
          final base64Data = url.substring(commaIndex + 1);
          final bytes = base64Decode(base64Data);
          return _buildMemoryImage(context, bytes);
        }
      } catch (e) {
        debugPrint('Error decoding base64 product image: $e');
      }
      return _buildPlaceholder();
    }

    // صورة عبر رابط ويب
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Container(
          width: size,
          height: size,
          decoration: transparent
              ? const BoxDecoration(color: AppColors.transparent)
              : BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(borderRadius),
                  border: Border.all(
                    color: AppColors.ofBorder(context).withValues(alpha: 0.8),
                    width: 0.8,
                  ),
                ),
          child: CachedNetworkImage(
            imageUrl: url,
            width: size,
            height: size,
            fit: fit,
            memCacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                .round(),
            memCacheHeight: (size * MediaQuery.devicePixelRatioOf(context))
                .round(),
            progressIndicatorBuilder: (context, url, progress) {
              return Center(
                child: SizedBox(
                  width: size * 0.4,
                  height: size * 0.4,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    value: progress.progress,
                  ),
                ),
              );
            },
            errorWidget: (context, url, error) => _buildPlaceholder(),
          ),
        ),
      );
    }

    return _buildPlaceholder();
  }

  Widget _buildMemoryImage(BuildContext context, Uint8List bytes) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: size,
        height: size,
        decoration: transparent
            ? const BoxDecoration(color: AppColors.transparent)
            : BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(borderRadius),
                border: Border.all(
                  color: AppColors.ofBorder(context).withValues(alpha: 0.8),
                  width: 0.8,
                ),
              ),
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: fit,
          errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
        ),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      width: size,
      height: size,
      decoration: transparent
          ? BoxDecoration(
              color: color.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(borderRadius),
            )
          : BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: color.withValues(alpha: 0.25),
                width: 0.8,
              ),
            ),
      child: Center(
        child: Icon(
          Icons.inventory_2_outlined,
          color: color.withValues(alpha: 0.7),
          size: size * 0.5,
        ),
      ),
    );
  }
}
