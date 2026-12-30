import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// كاش ذاكرة محدود (LRU) لصور Base64 المفكوكة لمنع إعادة فك التشفير والوميض في كل build().
class _Base64ImageCache {
  static const int _maxEntries = 150;
  static final LinkedHashMap<String, MemoryImage> _cache =
      LinkedHashMap<String, MemoryImage>();

  static MemoryImage? getOrDecode(String dataUri) {
    final existing = _cache.remove(dataUri);
    if (existing != null) {
      _cache[dataUri] = existing;
      return existing;
    }

    try {
      final commaIndex = dataUri.indexOf(',');
      if (commaIndex == -1) return null;
      final base64Data = dataUri.substring(commaIndex + 1);
      final Uint8List bytes = base64Decode(base64Data);
      if (bytes.isEmpty) return null;
      final provider = MemoryImage(bytes);
      _cache[dataUri] = provider;
      if (_cache.length > _maxEntries) {
        _cache.remove(_cache.keys.first);
      }
      return provider;
    } catch (e) {
      debugPrint('Error decoding base64 product image: $e');
      return null;
    }
  }
}

/// ويدجت عرض صورة المنتج:
/// - يدعم روابط الويب (HTTPS / HTTP) مع كاش قرص وذاكرة ودون تشويه أبعاد
/// - يدعم الصور المضمنة بصيغة Base64 Data URI عبر كاش LRU بدون وميض (gaplessPlayback)
/// - يظهر بديلاً هادئاً (Placeholder) دون مؤشرات تحميل دوّارة تبطئ التمرير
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

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cachePx = (size * dpr).round().clamp(32, 1200);

    // صورة Base64 Data URI (مع كاش LRU + gaplessPlayback لمنع الوميض تماماً)
    if (url.startsWith('data:image')) {
      final provider = _Base64ImageCache.getOrDecode(url);
      if (provider != null) {
        return _buildFrame(
          context,
          child: Image(
            image: ResizeImage.resizeIfNeeded(cachePx, null, provider),
            width: size,
            height: size,
            fit: fit,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (context, error, stackTrace) => _buildPlaceholder(),
          ),
        );
      }
      return _buildPlaceholder();
    }

    // صورة عبر رابط ويب (memCacheWidth فقط للحفاظ على نسبة العرض للارتفاع)
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return _buildFrame(
        context,
        child: CachedNetworkImage(
          imageUrl: url,
          width: size,
          height: size,
          fit: fit,
          memCacheWidth: cachePx,
          fadeInDuration: const Duration(milliseconds: 120),
          fadeOutDuration: Duration.zero,
          placeholder: (context, _) => _buildLoadingWell(context),
          errorWidget: (context, url, error) => _buildPlaceholder(),
        ),
      );
    }

    return _buildPlaceholder();
  }

  Widget _buildFrame(BuildContext context, {required Widget child}) {
    final radius = BorderRadius.circular(borderRadius);
    if (transparent) {
      return ClipRRect(
        borderRadius: radius,
        child: SizedBox(width: size, height: size, child: child),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.ofSurfaceSubtle(context),
        borderRadius: radius,
        border: Border.all(
          color: AppColors.ofBorder(context).withValues(alpha: 0.8),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _buildLoadingWell(BuildContext context) {
    return ColoredBox(
      color: transparent
          ? AppColors.ofSurfaceSubtle(context).withValues(alpha: 0.45)
          : AppColors.ofSurfaceSubtle(context),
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
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: color.withValues(alpha: 0.22),
                width: 0.8,
              ),
            ),
      child: Center(
        child: Icon(
          Icons.inventory_2_outlined,
          color: color.withValues(alpha: 0.65),
          size: (size * 0.46).clamp(14.0, 44.0),
        ),
      ),
    );
  }
}
