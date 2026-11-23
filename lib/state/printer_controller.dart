import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/services/printer_service.dart';
import 'core_providers.dart';

/// إعدادات الطابعة المحفوظة.
class PrinterController extends AsyncNotifier<PrinterSettings> {
  @override
  Future<PrinterSettings> build() =>
      ref.watch(printerServiceProvider).loadSettings();

  Future<void> selectDevice(PrinterDevice device) async {
    final current = state.valueOrNull ?? const PrinterSettings();
    final next = current.copyWith(name: device.name, mac: device.mac);
    await ref.read(printerServiceProvider).saveSettings(next);
    state = AsyncData(next);
  }

  Future<void> setPaper(bool paper80) async {
    final current = state.valueOrNull ?? const PrinterSettings();
    final next = current.copyWith(paper80: paper80);
    await ref.read(printerServiceProvider).saveSettings(next);
    state = AsyncData(next);
  }

  Future<void> clear() async {
    await ref.read(printerServiceProvider).clearSettings();
    state = const AsyncData(PrinterSettings());
  }

  Future<bool> connect() async {
    final s = state.valueOrNull;
    if (s == null || !s.isConfigured) return false;
    return ref.read(printerServiceProvider).connect(s);
  }

  Future<void> disconnect() => ref.read(printerServiceProvider).disconnect();

  Future<bool> get isConnected =>
      ref.read(printerServiceProvider).isConnected;
}

final printerControllerProvider =
    AsyncNotifierProvider<PrinterController, PrinterSettings>(
  PrinterController.new,
);

/// الطابعات المُقرنة على الجهاز.
final pairedPrintersProvider =
    FutureProvider.autoDispose<List<PrinterDevice>>(
  (ref) => ref.watch(printerServiceProvider).pairedDevices(),
);
