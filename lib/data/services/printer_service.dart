import 'dart:io';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sales_models.dart';
import 'receipt_builder.dart';

/// طابعة مُقرنة على الجهاز.
class PrinterDevice {
  const PrinterDevice({required this.name, required this.mac});

  final String name;
  final String mac;

  @override
  String toString() => '$name ($mac)';
}

/// إعدادات الطابعة المحفوظة محلياً.
class PrinterSettings {
  const PrinterSettings({this.name, this.mac, this.paper80 = true});

  final String? name;
  final String? mac;

  /// true = ورق 80mm (576 نقطة)، false = ورق 58mm (384 نقطة).
  final bool paper80;

  bool get isConfigured => mac != null && mac!.trim().isNotEmpty;

  String get paperLabel => paper80 ? '80mm' : '58mm';

  PrinterSettings copyWith({String? name, String? mac, bool? paper80}) =>
      PrinterSettings(
        name: name ?? this.name,
        mac: mac ?? this.mac,
        paper80: paper80 ?? this.paper80,
      );
}

/// خدمة الطباعة الحرارية عبر البلوتوث (ESC/POS).
///
/// تُطبع الفاتورة كصورة نقطية لدعم العربية بشكل صحيح.
class PrinterService {
  const PrinterService();

  static const String _kName = 'printer_name';
  static const String _kMac = 'printer_mac';
  static const String _kPaper80 = 'printer_paper80';

  // ---------------- الإعدادات المحلية ----------------

  Future<PrinterSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return PrinterSettings(
      name: prefs.getString(_kName),
      mac: prefs.getString(_kMac),
      paper80: prefs.getBool(_kPaper80) ?? true,
    );
  }

  Future<void> saveSettings(PrinterSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    if (settings.mac == null) {
      await prefs.remove(_kMac);
    } else {
      await prefs.setString(_kMac, settings.mac!);
    }
    if (settings.name == null) {
      await prefs.remove(_kName);
    } else {
      await prefs.setString(_kName, settings.name!);
    }
    await prefs.setBool(_kPaper80, settings.paper80);
  }

  Future<void> clearSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kMac);
    await prefs.remove(_kName);
  }

  // ---------------- صلاحيات وحالة البلوتوث ----------------

  Future<bool> get isSupported async =>
      Platform.isAndroid ||
      Platform.isIOS ||
      Platform.isWindows ||
      Platform.isMacOS;

  /// فحص هل الصلاحيات ممنوحة حالياً
  Future<bool> get hasPermissions async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final pluginOk = await PrintBluetoothThermal.isPermissionBluetoothGranted;
      final connect = await Permission.bluetoothConnect.status;
      if (!pluginOk || connect.isDenied || connect.isPermanentlyDenied) {
        return false;
      }
      return true;
    } catch (e) {
      debugPrint('hasPermissions error: $e');
      return false;
    }
  }

  /// طلب صلاحيات البلوتوث والأجهزة المجاورة
  Future<bool> requestPermissions() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final statuses = await [
        Permission.bluetoothConnect,
        Permission.bluetoothScan,
        Permission.bluetooth,
        Permission.location,
      ].request();

      final connectGranted =
          statuses[Permission.bluetoothConnect]?.isGranted ?? false;
      final pluginOk = await PrintBluetoothThermal.isPermissionBluetoothGranted;

      return connectGranted || pluginOk;
    } catch (e) {
      debugPrint('requestPermissions error: $e');
      return false;
    }
  }

  Future<bool> get isBluetoothEnabled async {
    if (kIsWeb) return false;
    return PrintBluetoothThermal.bluetoothEnabled;
  }

  Future<bool> get isConnected async {
    if (kIsWeb) return false;
    return PrintBluetoothThermal.connectionStatus;
  }

  /// الأجهزة المُقرنة (أو القريبة على iOS).
  Future<List<PrinterDevice>> pairedDevices() async {
    if (kIsWeb) return const [];
    try {
      if (Platform.isAndroid) {
        final ok = await hasPermissions;
        if (!ok) {
          await requestPermissions();
        }
      }
      final list = await PrintBluetoothThermal.pairedBluetooths;
      return list
          .map(
            (e) => PrinterDevice(
              name: (e.name.trim().isEmpty) ? 'طابعة' : e.name,
              mac: e.macAdress,
            ),
          )
          .toList();
    } catch (e) {
      debugPrint('pairedDevices error: $e');
      return const [];
    }
  }

  Future<bool> connect(PrinterSettings settings) async {
    if (!settings.isConfigured) return false;
    if (Platform.isAndroid) {
      final ok = await hasPermissions;
      if (!ok) {
        final granted = await requestPermissions();
        if (!granted) {
          throw 'صلاحية البلوتوث والأجهزة المجاورة غير ممنوحة';
        }
      }
    }
    return PrintBluetoothThermal.connect(macPrinterAddress: settings.mac!);
  }

  Future<void> disconnect() async {
    await PrintBluetoothThermal.disconnect;
  }

  // ---------------- الطباعة ----------------

  /// يطبع الفاتورة ويُعيد عدد النسخ الجديدة (print_count) عند النجاح.
  ///
  /// يرمي استثناءً نصّياً عربياً عند الفشل ليُسجَّل في `last_print_error`.
  Future<int> printInvoice({
    required Invoice invoice,
    required PrinterSettings settings,
    required String companyName,
    required String currency,
    double? usdSypRate,
  }) async {
    if (!settings.isConfigured) {
      throw 'لم يتم إعداد الطابعة بعد';
    }

    if (Platform.isAndroid) {
      final ok = await hasPermissions;
      if (!ok) {
        final granted = await requestPermissions();
        if (!granted) {
          throw 'صلاحية البلوتوث والأجهزة المجاورة غير ممنوحة';
        }
      }
    }

    if (!await isBluetoothEnabled) {
      throw 'البلوتوث غير مُفعّل';
    }

    if (!await isConnected) {
      final ok = await connect(settings);
      if (!ok) {
        throw 'تعذّر الاتصال بالطابعة «${settings.name ?? settings.mac}»';
      }
    }

    final width = settings.paper80
        ? ReceiptBuilder.width80
        : ReceiptBuilder.width58;

    final uiImage = await ReceiptBuilder.buildInvoice(
      invoice: invoice,
      companyName: companyName,
      currency: currency,
      widthPx: width,
      usdSypRate: usdSypRate,
    );
    final gray = await uiImageToGrayscale(uiImage);
    uiImage.dispose();

    final profile = await CapabilityProfile.load();
    final paper = settings.paper80 ? PaperSize.mm80 : PaperSize.mm58;
    final generator = Generator(paper, profile);

    final List<int> bytes = [];
    bytes.addAll(generator.reset());
    bytes.addAll(generator.imageRaster(gray));
    bytes.addAll(generator.feed(2));
    bytes.addAll(generator.cut());

    final ok = await PrintBluetoothThermal.writeBytes(bytes);
    if (!ok) {
      throw 'فشل إرسال بيانات الطباعة إلى الطابعة';
    }
    return invoice.printCount + 1;
  }
}
