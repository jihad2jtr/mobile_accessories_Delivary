import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../models/sales_models.dart';

/// بناء صورة الفاتورة (عربية RTL) لطباعتها على طابعة حرارية كصورة نقطية.
///
/// الطابعات الحرارية الرخيصة لا تدعم العربية عبر صفحات الترميز (code pages)،
/// لذلك نرسم الفاتورة كاملةً على Canvas ثم نحوّلها إلى صورة أحادية اللون.
class ReceiptBuilder {
  ReceiptBuilder._();

  /// عرض الطابعة بالنقاط: 58mm = 384 نقطة، 80mm = 576 نقطة.
  static const double width58 = 384;
  static const double width80 = 576;

  static const double _padding = 12;

  /// يبني صورة الفاتورة. [widthPx] يجب أن يطابق عرض الطابعة.
  static Future<ui.Image> buildInvoice({
    required Invoice invoice,
    required String companyName,
    required String currency,
    double widthPx = width80,
    double? usdSypRate,
  }) async {
    final doc = _Document(width: widthPx, padding: _padding);
    final base = widthPx >= width80 ? 20.0 : 17.0;
    final effectiveRate = invoice.effectiveRate(usdSypRate);
    final useSyp =
        invoice.currency.isSyp && effectiveRate != null && effectiveRate > 0;
    final activeCurrency = useSyp ? AppCurrency.syp : AppCurrency.usd;
    final displaySymbol = useSyp ? AppCurrency.syp.symbol : currency;
    String fmtNum(num value) => Fmt.moneyNumberInCurrency(
          value,
          currency: activeCurrency,
          usdSypRate: effectiveRate,
        );

    // ---------- شعار الفاتورة والرأس ----------
    try {
      final logoBytes = await rootBundle.load('assets/images/logo.png');
      final codec = await ui.instantiateImageCodec(
        logoBytes.buffer.asUint8List(),
        targetWidth: (widthPx >= width80 ? 140 : 100).round(),
      );
      final frame = await codec.getNextFrame();
      doc.add(
        _ImageNode(frame.image, targetHeight: widthPx >= width80 ? 90 : 68),
      );
      doc.add(_SpaceNode(4));
    } catch (e) {
      debugPrint('Receipt logo load error: $e');
    }

    doc.add(
      _TextNode(
        companyName,
        style: TextStyle(fontSize: base * 1.5, fontWeight: FontWeight.w800),
        align: TextAlign.center,
        padY: 2,
      ),
    );
    doc.add(
      _TextNode(
        'فاتورة بيع',
        style: TextStyle(fontSize: base * 1.05, fontWeight: FontWeight.w600),
        align: TextAlign.center,
        padY: 1,
      ),
    );
    doc.add(_SpaceNode(4));
    doc.add(_DividerNode(padY: 4));

    // ---------- بيانات الفاتورة ----------
    final dateStr = Fmt.dateTime(invoice.approvedAt ?? invoice.createdAt);
    doc.add(
      _ColumnsNode([
        _Cell(
          'رقم الفاتورة: ${invoice.numberLabel}',
          flex: 5,
          bold: true,
          size: base,
          align: TextAlign.right,
        ),
        _Cell(
          'التاريخ: $dateStr',
          flex: 6,
          size: base * 0.9,
          align: TextAlign.left,
        ),
      ]),
    );

    final shopName = invoice.shopName;
    final distName = invoice.distributorName;
    if (shopName != null || distName != null) {
      doc.add(
        _ColumnsNode([
          _Cell(
            shopName != null ? 'المحل: $shopName' : '',
            flex: 1,
            bold: true,
            size: base * 0.95,
            align: TextAlign.right,
          ),
          _Cell(
            distName != null ? 'المندوب: $distName' : '',
            flex: 1,
            size: base * 0.95,
            align: TextAlign.left,
          ),
        ]),
      );
    }
    doc.add(_SpaceNode(2));
    doc.add(_DividerNode(padY: 4, dashed: true));

    // ---------- جدول الأصناف (RTL من اليمين إلى اليسار) ----------
    doc.add(
      _TableRowNode(
        cells: [
          _Cell(
            'الصنف / الرمز',
            flex: 5,
            bold: true,
            size: base,
            align: TextAlign.right,
          ),
          _Cell(
            'الكمية',
            flex: 2,
            bold: true,
            size: base,
            align: TextAlign.center,
          ),
          _Cell(
            'السعر',
            flex: 2,
            bold: true,
            size: base,
            align: TextAlign.center,
          ),
          _Cell(
            'الإجمالي',
            flex: 3,
            bold: true,
            size: base,
            align: TextAlign.left,
          ),
        ],
        bold: true,
      ),
    );
    doc.add(_DividerNode(padY: 3, dashed: true));

    for (final item in invoice.items) {
      final skuPart = (item.sku != null && item.sku!.trim().isNotEmpty)
          ? '\n[${item.sku!.trim()}]'
          : '';
      doc.add(
        _TableRowNode(
          cells: [
            _Cell(
              '${item.productName}$skuPart',
              flex: 5,
              size: base * 0.95,
              align: TextAlign.right,
            ),
            _Cell(
              '${item.quantity}',
              flex: 2,
              size: base,
              align: TextAlign.center,
            ),
            _Cell(
              fmtNum(item.unitPrice),
              flex: 2,
              size: base,
              align: TextAlign.center,
            ),
            _Cell(
              fmtNum(item.lineTotal),
              flex: 3,
              size: base,
              align: TextAlign.left,
            ),
          ],
        ),
      );
    }

    doc.add(_SpaceNode(2));
    doc.add(_DividerNode(padY: 4));

    // ---------- المجاميع ----------
    doc.add(
      _ColumnsNode([
        _Cell(
          'المجموع الفرعي',
          flex: 1,
          bold: true,
          size: base,
          align: TextAlign.right,
        ),
        _Cell(
          fmtNum(invoice.subtotal),
          flex: 1,
          align: TextAlign.left,
          size: base,
        ),
      ]),
    );
    if (invoice.discount > 0) {
      doc.add(
        _ColumnsNode([
          _Cell(
            'الخصم',
            flex: 1,
            bold: true,
            size: base,
            align: TextAlign.right,
          ),
          _Cell(
            '- ${fmtNum(invoice.discount)}',
            flex: 1,
            align: TextAlign.left,
            size: base,
          ),
        ]),
      );
    }
    doc.add(
      _ColumnsNode([
        _Cell(
          'الإجمالي ($displaySymbol)',
          flex: 1,
          bold: true,
          size: base * 1.15,
          align: TextAlign.right,
        ),
        _Cell(
          fmtNum(invoice.total),
          flex: 1,
          align: TextAlign.left,
          size: base * 1.15,
          bold: true,
        ),
      ]),
    );
    if (!useSyp && effectiveRate != null && effectiveRate > 0) {
      doc.add(
        _ColumnsNode([
          _Cell(
            'الإجمالي (ل.س)',
            flex: 1,
            bold: true,
            size: base * 1.05,
            align: TextAlign.right,
          ),
          _Cell(
            Fmt.moneySyp(invoice.total, effectiveRate),
            flex: 1,
            align: TextAlign.left,
            size: base * 1.05,
            bold: true,
          ),
        ]),
      );
    }
    doc.add(_SpaceNode(3));

    doc.add(
      _ColumnsNode([
        _Cell('حالة الدفع', flex: 1, size: base, align: TextAlign.right),
        _Cell(
          invoice.paymentStatus.label,
          flex: 1,
          align: TextAlign.left,
          size: base,
          bold: true,
        ),
      ]),
    );
    doc.add(
      _ColumnsNode([
        _Cell('المدفوع', flex: 1, size: base, align: TextAlign.right),
        _Cell(
          fmtNum(invoice.paidAmount),
          flex: 1,
          align: TextAlign.left,
          size: base,
        ),
      ]),
    );
    doc.add(
      _ColumnsNode([
        _Cell('المتبقي', flex: 1, size: base, align: TextAlign.right),
        _Cell(
          fmtNum(invoice.remainingAmount),
          flex: 1,
          align: TextAlign.left,
          size: base,
          bold: true,
        ),
      ]),
    );

    if (invoice.notes != null && invoice.notes!.trim().isNotEmpty) {
      doc.add(_SpaceNode(4));
      doc.add(_DividerNode(padY: 4, dashed: true));
      doc.add(
        _TextNode(
          'ملاحظات: ${invoice.notes!.trim()}',
          style: TextStyle(fontSize: base * 0.9),
          padY: 2,
        ),
      );
    }

    // ---------- التذييل ----------
    doc.add(_SpaceNode(8));
    doc.add(_DividerNode(padY: 4, dashed: true));
    doc.add(
      _TextNode(
        'يرجى مراجعة الفاتورة قبل مغادرة الموزع',
        style: TextStyle(fontSize: base * 0.95),
        align: TextAlign.center,
        padY: 3,
      ),
    );
    doc.add(_SpaceNode(24));

    return doc.render();
  }
}

// ============================================================
//  محرّك رسم داخلي (تخطيط بسيط: قياس ثم رسم)
// ============================================================

class _Document {
  _Document({required this.width, required this.padding});

  final double width;
  final double padding;
  final List<_Node> _nodes = [];

  double get contentWidth => width - padding * 2;

  void add(_Node node) => _nodes.add(node);

  Future<ui.Image> render() async {
    double y = padding;
    for (final node in _nodes) {
      node.measure(contentWidth);
      y += node.height;
    }
    final totalHeight = y + padding;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, totalHeight),
      Paint()..color = AppColors.white,
    );

    double cursor = padding;
    for (final node in _nodes) {
      node.paint(canvas, cursor, padding, contentWidth);
      cursor += node.height;
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.round(), totalHeight.round());
    picture.dispose();
    return image;
  }
}

abstract class _Node {
  double height = 0;
  void measure(double contentWidth);
  void paint(Canvas canvas, double y, double padX, double contentWidth);
}

class _ImageNode extends _Node {
  _ImageNode(this.image, {this.targetHeight = 90});

  final ui.Image image;
  final double targetHeight;
  double _drawWidth = 0;
  double _drawHeight = 0;

  @override
  void measure(double contentWidth) {
    final aspect = image.width / image.height;
    _drawHeight = targetHeight;
    _drawWidth = _drawHeight * aspect;
    if (_drawWidth > contentWidth) {
      _drawWidth = contentWidth;
      _drawHeight = _drawWidth / aspect;
    }
    height = _drawHeight + 6;
  }

  @override
  void paint(Canvas canvas, double y, double padX, double contentWidth) {
    final x = padX + (contentWidth - _drawWidth) / 2;
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dst = Rect.fromLTWH(x, y + 2, _drawWidth, _drawHeight);
    final paint = Paint()
      ..colorFilter = const ColorFilter.mode(
        AppColors.printInk,
        BlendMode.srcIn,
      );
    canvas.drawImageRect(image, src, dst, paint);
  }
}

class _SpaceNode extends _Node {
  _SpaceNode(this.space);
  final double space;

  @override
  void measure(double contentWidth) => height = space;

  @override
  void paint(Canvas canvas, double y, double padX, double contentWidth) {}
}

class _TextNode extends _Node {
  _TextNode(
    this.text, {
    this.style = const TextStyle(),
    this.align = TextAlign.right,
    this.padY = 3,
  });

  final String text;
  final TextStyle style;
  final TextAlign align;
  final double padY;

  late final TextPainter _painter;

  @override
  void measure(double contentWidth) {
    _painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(color: AppColors.printInk),
      ),
      textDirection: TextDirection.rtl,
      textAlign: align,
    )..layout(minWidth: contentWidth, maxWidth: contentWidth);
    height = _painter.height + padY * 2;
  }

  @override
  void paint(Canvas canvas, double y, double padX, double contentWidth) {
    _painter.paint(canvas, Offset(padX, y + padY));
  }
}

class _Cell {
  const _Cell(
    this.text, {
    this.flex = 1,
    this.align = TextAlign.right,
    this.bold = false,
    this.size = 16,
  });

  final String text;
  final int flex;
  final TextAlign align;
  final bool bold;
  final double size;
}

class _ColumnsNode extends _Node {
  _ColumnsNode(this.cells);
  final List<_Cell> cells;
  static const double padY = 3;
  final List<TextPainter> _painters = [];

  @override
  void measure(double contentWidth) {
    _painters.clear();
    final totalFlex = cells.fold<int>(0, (s, c) => s + c.flex);
    double maxH = 0;
    for (final cell in cells) {
      final w = contentWidth * cell.flex / totalFlex;
      final p = TextPainter(
        text: TextSpan(
          text: cell.text,
          style: TextStyle(
            fontSize: cell.size,
            fontWeight: cell.bold ? FontWeight.w700 : FontWeight.w400,
            color: AppColors.printInk,
          ),
        ),
        textDirection: TextDirection.rtl,
        textAlign: cell.align,
      )..layout(minWidth: w, maxWidth: w);
      _painters.add(p);
      if (p.height > maxH) maxH = p.height;
    }
    height = maxH + padY * 2;
  }

  @override
  void paint(Canvas canvas, double y, double padX, double contentWidth) {
    final totalFlex = cells.fold<int>(0, (s, c) => s + c.flex);
    double x = contentWidth; // نرسم من اليمين إلى اليسار
    for (var i = 0; i < cells.length; i++) {
      final w = contentWidth * cells[i].flex / totalFlex;
      _painters[i].paint(canvas, Offset(padX + x - w, y + padY));
      x -= w;
    }
  }
}

class _TableRowNode extends _Node {
  _TableRowNode({required this.cells, this.bold = false});
  final List<_Cell> cells;
  final bool bold;
  static const double padY = 3;
  final List<TextPainter> _painters = [];

  @override
  void measure(double contentWidth) {
    _painters.clear();
    final totalFlex = cells.fold<int>(0, (s, c) => s + c.flex);
    double maxH = 0;
    for (final cell in cells) {
      final w = contentWidth * cell.flex / totalFlex;
      final p = TextPainter(
        text: TextSpan(
          text: cell.text,
          style: TextStyle(
            fontSize: cell.size,
            fontWeight: (bold || cell.bold) ? FontWeight.w700 : FontWeight.w400,
            color: AppColors.printInk,
          ),
        ),
        textDirection: TextDirection.rtl,
        textAlign: cell.align,
        maxLines: 4,
        ellipsis: '…',
      )..layout(minWidth: w, maxWidth: w);
      _painters.add(p);
      if (p.height > maxH) maxH = p.height;
    }
    height = maxH + padY * 2;
  }

  @override
  void paint(Canvas canvas, double y, double padX, double contentWidth) {
    final totalFlex = cells.fold<int>(0, (s, c) => s + c.flex);
    double x = contentWidth;
    for (var i = 0; i < cells.length; i++) {
      final w = contentWidth * cells[i].flex / totalFlex;
      _painters[i].paint(canvas, Offset(padX + x - w, y + padY));
      x -= w;
    }
  }
}

class _DividerNode extends _Node {
  _DividerNode({this.padY = 4, this.dashed = false});

  static const double _strokeWidth = 2;

  final double padY;
  final bool dashed;

  @override
  void measure(double contentWidth) => height = _strokeWidth + padY * 2;

  @override
  void paint(Canvas canvas, double y, double padX, double contentWidth) {
    final paint = Paint()
      ..color = AppColors.printInk
      ..strokeWidth = _strokeWidth;
    final cy = y + padY + _strokeWidth / 2;
    if (!dashed) {
      canvas.drawLine(Offset(padX, cy), Offset(padX + contentWidth, cy), paint);
    } else {
      double x = padX;
      while (x < padX + contentWidth) {
        canvas.drawLine(Offset(x, cy), Offset(x + 4, cy), paint);
        x += 8;
      }
    }
  }
}

/// تحويل صورة Flutter إلى صورة رمادية يفهمها مولّد ESC/POS.
Future<img.Image> uiImageToGrayscale(ui.Image image) async {
  final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (byteData == null) {
    throw StateError('تعذّر تحويل صورة الفاتورة');
  }
  final rgba = img.Image.fromBytes(
    width: image.width,
    height: image.height,
    bytes: byteData.buffer,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return img.grayscale(rgba);
}
