import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/config/app_env.dart';
import '../../core/constants/enums.dart';
import '../../core/utils/formatters.dart';
import '../models/sales_models.dart';

/// خدمة إنشاء وطباعة ومشاركة الفواتير بصيغة PDF (دعم عربي RTL كامل).
class InvoicePdfService {
  InvoicePdfService._();

  static Future<Uint8List> buildInvoicePdf({
    required Invoice invoice,
    double? usdSypRate,
  }) async {
    final regularFontData = await rootBundle.load(
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    );
    final boldFontData = await rootBundle.load(
      'assets/fonts/IBMPlexSansArabic-Bold.ttf',
    );
    final fontRegular = pw.Font.ttf(regularFontData);
    final fontBold = pw.Font.ttf(boldFontData);

    pw.MemoryImage? logoImage;
    try {
      final logoBytes = await rootBundle.load('assets/images/logo.png');
      logoImage = pw.MemoryImage(logoBytes.buffer.asUint8List());
    } catch (_) {
      logoImage = null;
    }

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: fontRegular,
        bold: fontBold,
      ),
    );

    final invNumber = invoice.invoiceNumber ?? invoice.id.substring(0, 8);
    final effectiveRate = invoice.effectiveRate(usdSypRate);
    final useSyp =
        invoice.currency.isSyp && effectiveRate != null && effectiveRate > 0;
    final activeCurrency = useSyp ? AppCurrency.syp : AppCurrency.usd;
    String fmtMoney(num value) => Fmt.moneyInCurrency(
          value,
          currency: activeCurrency,
          usdSypRate: effectiveRate,
        );
    String fmtNum(num value) => Fmt.moneyNumberInCurrency(
          value,
          currency: activeCurrency,
          usdSypRate: effectiveRate,
        );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // ترويسة الفاتورة
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    AppEnv.companyName,
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#1E293B'),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    invoice.isPhonesInvoice
                        ? 'فاتورة جوالات — رقم #$invNumber'
                        : 'فاتورة إكسسوارات — رقم #$invNumber',
                    style: pw.TextStyle(
                      fontSize: 13,
                      color: PdfColor.fromHex('#F97316'),
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (logoImage != null)
                pw.Container(
                  width: 56,
                  height: 56,
                  child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Divider(color: PdfColor.fromHex('#E2E8F0')),
          pw.SizedBox(height: 10),

          // بيانات العميل والتاريخ
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F8FAFC'),
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0')),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'المحل / العميل: ${invoice.shopName ?? '-'}',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (invoice.distributorName != null)
                      pw.Text(
                        'الموزع: ${invoice.distributorName}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'التاريخ: ${Fmt.dateTime(invoice.createdAt)}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'العملة: ${useSyp ? 'ليرة سورية (ل.س)' : 'دولار أمريكي (${AppEnv.currency})'}',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'حالة الدفع: ${invoice.paymentStatus.label}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // جدول الأصناف
          pw.TableHelper.fromTextArray(
            context: context,
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              fontSize: 10,
            ),
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#1E293B'),
            ),
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 6,
            ),
            cellAlignment: pw.Alignment.centerRight,
            headerAlignment: pw.Alignment.centerRight,
            headers: [
              'الإجمالي (${activeCurrency.symbol})',
              'سعر الوحدة (${activeCurrency.symbol})',
              'الكمية',
              'الصنف',
            ],
            data: invoice.items.map((item) {
              final skuSuffix =
                  (item.sku != null && item.sku!.trim().isNotEmpty)
                      ? ' [${item.sku!.trim()}]'
                      : '';
              return [
                fmtMoney(item.lineTotal),
                fmtNum(item.unitPrice),
                '${item.quantity}',
                '${item.productName}$skuSuffix',
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 16),

          // الملخص المالي
          pw.Align(
            alignment: pw.Alignment.centerLeft,
            child: pw.Container(
              width: 260,
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0')),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                children: [
                  _summaryRow(
                    'المجموع الفرعي',
                    fmtMoney(invoice.subtotal),
                  ),
                  if (invoice.discount > 0)
                    _summaryRow(
                      'الخصم',
                      '- ${fmtMoney(invoice.discount)}',
                    ),
                  pw.Divider(color: PdfColor.fromHex('#E2E8F0')),
                  _summaryRow(
                    'الإجمالي النهائي',
                    fmtMoney(invoice.total),
                    isBold: true,
                  ),
                  if (!useSyp && effectiveRate != null && effectiveRate > 0)
                    _summaryRow(
                      'الإجمالي بالليرة السورية',
                      Fmt.moneySyp(invoice.total, effectiveRate),
                      isBold: true,
                    ),
                  _summaryRow(
                    'المدفوع',
                    fmtMoney(invoice.paidAmount),
                  ),
                  if (invoice.remainingAmount > 0)
                    _summaryRow(
                      'المتبقي',
                      fmtMoney(invoice.remainingAmount),
                    ),
                ],
              ),
            ),
          ),

          if (invoice.notes != null && invoice.notes!.trim().isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              'ملاحظات: ${invoice.notes}',
              style: const pw.TextStyle(fontSize: 10),
            ),
          ],
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _summaryRow(
    String label,
    String value, {
    bool isBold = false,
  }) {
    final style = pw.TextStyle(
      fontSize: isBold ? 12 : 10,
      fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(value, style: style),
          pw.Text(label, style: style),
        ],
      ),
    );
  }

  static Future<void> printInvoice(
    Invoice invoice, {
    double? usdSypRate,
  }) async {
    final bytes = await buildInvoicePdf(
      invoice: invoice,
      usdSypRate: usdSypRate,
    );
    await Printing.layoutPdf(
      name: 'invoice_${invoice.invoiceNumber ?? invoice.id}.pdf',
      onLayout: (_) async => bytes,
    );
  }

  static Future<void> shareInvoicePdf(
    Invoice invoice, {
    double? usdSypRate,
  }) async {
    final bytes = await buildInvoicePdf(
      invoice: invoice,
      usdSypRate: usdSypRate,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'invoice_${invoice.invoiceNumber ?? invoice.id}.pdf',
    );
  }
}
