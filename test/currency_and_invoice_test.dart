import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masar/core/constants/enums.dart';
import 'package:masar/core/utils/formatters.dart';
import 'package:masar/data/models/sales_models.dart';
import 'package:masar/data/services/invoice_pdf_service.dart';
import 'package:masar/state/currency_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppCurrency and Fmt', () {
    test('parses USD and SYP cleanly', () {
      expect(AppCurrency.fromDb('USD'), AppCurrency.usd);
      expect(AppCurrency.fromDb('SYP'), AppCurrency.syp);
      expect(AppCurrency.fromDb('syp'), AppCurrency.syp);
      expect(AppCurrency.fromDb(null), AppCurrency.usd);
    });

    test('formats money in USD and SYP with fallback', () {
      expect(
        Fmt.moneyInCurrency(10, currency: AppCurrency.usd, usdSypRate: 15000),
        r'10.00 $',
      );
      expect(
        Fmt.moneyInCurrency(10, currency: AppCurrency.syp, usdSypRate: 15000),
        '150,000 ل.س',
      );
      // Falls back to USD when exchange rate is missing or zero
      expect(
        Fmt.moneyInCurrency(10, currency: AppCurrency.syp, usdSypRate: 0),
        r'10.00 $',
      );
    });
  });

  group('Invoice currency and edit permissions', () {
    Invoice makeInvoice(InvoiceStatus status, {String? vehicleId = 'veh-1'}) =>
        Invoice(
          id: 'inv-12345678',
          invoiceNumber: 42,
          distributorId: 'dist-1',
          shopId: 'shop-1',
          vehicleId: vehicleId,
          status: status,
          subtotal: 20,
          discount: 0,
          total: 20,
          paymentStatus: PaymentStatus.paid,
          paidAmount: 20,
          remainingAmount: 0,
          currency: AppCurrency.syp,
          exchangeRate: 15000,
          shopName: 'محل التجربة',
          distributorName: 'أحمد',
          createdAt: DateTime(2026, 1, 1),
          items: const [
            InvoiceItem(
              id: 'item-1',
              invoiceId: 'inv-12345678',
              productId: 'prod-1',
              productName: 'شاحن سريع',
              sku: 'CHG-01',
              quantity: 2,
              unitPrice: 10,
              lineTotal: 20,
            ),
          ],
        );

    test('parses currency and exchange_rate from JSON', () {
      final inv = Invoice.fromJson({
        'id': 'inv-1',
        'distributor_id': 'd-1',
        'shop_id': 's-1',
        'status': 'approved',
        'subtotal': 50,
        'discount': 0,
        'total': 50,
        'payment_status': 'paid',
        'paid_amount': 50,
        'remaining_amount': 0,
        'currency': 'SYP',
        'exchange_rate': 14500,
      });
      expect(inv.currency, AppCurrency.syp);
      expect(inv.exchangeRate, 14500);
      expect(inv.effectiveRate(15000), 14500);
    });

    test('both distributor and admin can edit non-cancelled invoices', () {
      for (final status in [
        InvoiceStatus.draft,
        InvoiceStatus.approved,
        InvoiceStatus.printed,
        InvoiceStatus.sentToAdmin,
        InvoiceStatus.reviewed,
      ]) {
        final inv = makeInvoice(status);
        expect(inv.canEditFor(isAdmin: true), isTrue, reason: 'admin $status');
        expect(
          inv.canEditFor(isAdmin: false),
          isTrue,
          reason: 'distributor $status',
        );
      }

      for (final status in [
        InvoiceStatus.cancelled,
        InvoiceStatus.partiallyReturned,
      ]) {
        final inv = makeInvoice(status);
        expect(inv.canEditFor(isAdmin: true), isFalse, reason: 'admin $status');
        expect(
          inv.canEditFor(isAdmin: false),
          isFalse,
          reason: 'distributor $status',
        );
      }
    });

    test('generates A4 PDF bytes for USD and SYP invoices', () async {
      final sypInv = makeInvoice(InvoiceStatus.approved);
      final usdInv = sypInv.copyWith(currency: AppCurrency.usd);

      final sypPdf = await InvoicePdfService.buildInvoicePdf(
        invoice: sypInv,
        usdSypRate: 15000,
      );
      final usdPdf = await InvoicePdfService.buildInvoicePdf(
        invoice: usdInv,
        usdSypRate: 15000,
      );

      expect(sypPdf.isNotEmpty, isTrue);
      expect(usdPdf.isNotEmpty, isTrue);
      // PDF magic header %PDF
      expect(String.fromCharCodes(sypPdf.take(4)), '%PDF');
      expect(String.fromCharCodes(usdPdf.take(4)), '%PDF');
    });
  });

  group('CustomerCurrencyController', () {
    test('toggles and persists display currency', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(customerCurrencyProvider), AppCurrency.usd);
      await container.read(customerCurrencyProvider.notifier).toggle();
      expect(container.read(customerCurrencyProvider), AppCurrency.syp);
      await container.read(customerCurrencyProvider.notifier).toggle();
      expect(container.read(customerCurrencyProvider), AppCurrency.usd);
    });
  });
}
