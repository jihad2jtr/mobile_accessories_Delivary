import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/formatters.dart';
import 'app_product_image.dart';

/// كرت المنتج العضوي بتصميم الدمعة (Teardrop Product Card)
class TeardropProductCard extends StatefulWidget {
  const TeardropProductCard({
    super.key,
    required this.name,
    required this.price,
    this.quantity,
    this.sku,
    this.barcode,
    this.category,
    this.imageUrl,
    this.isAlt = false,
    this.salt = 0,
    this.badgeText,
    this.showAddButton = true,
    this.onTap,
    this.onAdd,
  });

  final String name;
  final double price;
  final int? quantity;
  final String? sku;
  final String? barcode;
  final String? category;
  final String? imageUrl;
  final bool isAlt;
  final int salt;
  final String? badgeText;
  final bool showAddButton;
  final VoidCallback? onTap;
  final VoidCallback? onAdd;

  @override
  State<TeardropProductCard> createState() => _TeardropProductCardState();
}

class _TeardropProductCardState extends State<TeardropProductCard> {
  bool _pressed = false;

  IconData _categoryIcon() {
    final cat = (widget.category ?? '').toLowerCase();
    final name = widget.name.toLowerCase();
    if (cat.contains('سماع') ||
        name.contains('سماع') ||
        cat.contains('audio') ||
        cat.contains('head')) {
      return Icons.headphones_rounded;
    }
    if (cat.contains('شاحن') ||
        name.contains('شاحن') ||
        cat.contains('charger') ||
        cat.contains('power')) {
      return Icons.power_rounded;
    }
    if (cat.contains('كيبل') ||
        name.contains('كيبل') ||
        cat.contains('كابل') ||
        cat.contains('cable')) {
      return Icons.cable_rounded;
    }
    if (cat.contains('كفر') ||
        name.contains('كفر') ||
        cat.contains('حماي') ||
        cat.contains('case')) {
      return Icons.smartphone_rounded;
    }
    return Icons.inventory_2_rounded;
  }

  void _openFullScreen(BuildContext context) {
    HapticFeedback.lightImpact();
    showProductFullScreenImage(
      context,
      imageUrl: widget.imageUrl,
      title: widget.name,
      category: widget.category,
      price: Fmt.moneyWithCurrency(widget.price),
    );
  }

  @override
  Widget build(BuildContext context) {
    final borderRadius =
        widget.isAlt ? AppRadius.teardropCardB : AppRadius.teardropCardA;
    final pastelColor = AppColors.productPastel(widget.category, widget.salt);
    final badge = widget.badgeText ??
        (widget.sku != null && widget.sku!.isNotEmpty
            ? widget.sku
            : (widget.barcode != null && widget.barcode!.isNotEmpty
                ? widget.barcode
                : widget.category));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Container(
          decoration: BoxDecoration(
            color: pastelColor,
            borderRadius: borderRadius,
            boxShadow: AppShadows.teardropCard,
            border: Border.all(
              color: Colors.black.withValues(alpha: 0.03),
              width: 1.0,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // الشارة العلوية (Badge)
              if (badge != null && badge.isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.04),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkSlate,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                )
              else
                const SizedBox(height: 16),

              const SizedBox(height: 4),

              // الرسمة التوضيحية أو صورة المنتج (Product Visual) - مكبرة وقابلة للنقر لملء الشاشة
              Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _openFullScreen(context),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        height: 108,
                        child: widget.imageUrl != null &&
                                widget.imageUrl!.isNotEmpty
                            ? AppProductThumbnail(
                                imageUrl: widget.imageUrl,
                                size: 108,
                                borderRadius: 12,
                                transparent: true,
                                fit: BoxFit.contain,
                              )
                            : Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  _categoryIcon(),
                                  size: 44,
                                  color: AppColors.darkSlate
                                      .withValues(alpha: 0.75),
                                ),
                              ),
                      ),
                      // زر إشارة تكبير ناعم
                      Positioned(
                        bottom: 0,
                        left: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.25),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.fullscreen_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 8),

              // اسم المنتج
              Text(
                widget.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkSlate,
                  height: 1.25,
                ),
              ),

              const SizedBox(height: 2),

              // الكمية المتوفرة
              Text(
                widget.quantity != null
                    ? 'متوفر: ${Fmt.qty(widget.quantity!)} قطعة'
                    : (widget.category ?? 'صنف معتمد'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: widget.quantity != null && widget.quantity! <= 3
                      ? AppColors.danger
                      : AppColors.textSecondary,
                ),
              ),

              const SizedBox(height: 8),

              // السعر: إما كبسولة كاملة مع زر + أو فقط السعر بشكل صغير
              if (widget.showAddButton)
                _BottomPillCapsule(
                  price: widget.price,
                  onAdd: widget.onAdd ?? widget.onTap,
                )
              else
                _CompactPricePill(price: widget.price),
            ],
          ),
        ),
      ),
    );
  }
}

/// كبسولة السعر المصغرة (فقط السعر بشكل صغير بدون إشارة +)
class _CompactPricePill extends StatelessWidget {
  const _CompactPricePill({required this.price});

  final double price;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.darkSlate,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkSlate.withValues(alpha: 0.12),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        Fmt.moneyWithCurrency(price),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// كبسولة السعر مع زر الزائد (+)
class _BottomPillCapsule extends StatelessWidget {
  const _BottomPillCapsule({
    required this.price,
    this.onAdd,
  });

  final double price;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: AppColors.darkSlate,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkSlate.withValues(alpha: 0.16),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(3, 3, 12, 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // السعر بالأبيض العريض
          Expanded(
            child: Text(
              Fmt.moneyWithCurrency(price),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),

          const SizedBox(width: 4),

          // زر الزائد الدائري البرتقالي (+)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              if (onAdd != null) onAdd!();
            },
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                gradient: AppColors.primaryGradient,
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// عرض صورة المنتج بملء الشاشة مع دعم التكبير والتحريك (Interactive Zoom & Pan)
void showProductFullScreenImage(
  BuildContext context, {
  required String? imageUrl,
  required String title,
  String? category,
  String? price,
}) {
  showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.92),
    builder: (ctx) => _FullScreenImageViewer(
      imageUrl: imageUrl,
      title: title,
      category: category,
      price: price,
    ),
  );
}

class _FullScreenImageViewer extends StatelessWidget {
  const _FullScreenImageViewer({
    required this.imageUrl,
    required this.title,
    this.category,
    this.price,
  });

  final String? imageUrl;
  final String title;
  final String? category;
  final String? price;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            // الشريط العلوي مع زر الإغلاق واسم المنتج
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: Colors.white, size: 28),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (category != null || price != null)
                          Text(
                            [
                              if (category != null) category,
                              if (price != null) price,
                            ].join(' · '),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // منطقة الصورة التفاعلية (Zoom & Pan)
            Expanded(
              child: Center(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.5,
                  child: _buildImage(url),
                ),
              ),
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildImage(String? url) {
    if (url != null && url.startsWith('data:image')) {
      try {
        final commaIndex = url.indexOf(',');
        if (commaIndex != -1) {
          final bytes = base64Decode(url.substring(commaIndex + 1));
          return Image.memory(
            bytes,
            fit: BoxFit.contain,
          );
        }
      } catch (_) {}
    } else if (url != null &&
        (url.startsWith('http://') || url.startsWith('https://'))) {
      return Image.network(
        url,
        fit: BoxFit.contain,
        loadingBuilder: (_, child, progress) {
          if (progress == null) return child;
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        },
        errorBuilder: (_, _, _) => _buildPlaceholder(),
      );
    }
    return _buildPlaceholder();
  }

  Widget _buildPlaceholder() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(24),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inventory_2_outlined, color: Colors.white54, size: 72),
          SizedBox(height: 12),
          Text(
            'لا توجد صورة مسجلة لهذا المنتج',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
