import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/services/printer_service.dart';
import '../../state/core_providers.dart';
import '../../state/printer_controller.dart';
import '../../widgets/app_widgets.dart';

/// إعدادات الطابعة الحرارية عبر البلوتوث.
class PrinterSettingsPage extends ConsumerStatefulWidget {
  const PrinterSettingsPage({super.key});

  @override
  ConsumerState<PrinterSettingsPage> createState() =>
      _PrinterSettingsPageState();
}

class _PrinterSettingsPageState extends ConsumerState<PrinterSettingsPage> {
  bool? _bluetoothOn;
  bool? _connected;
  bool _hasPermission = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final printer = ref.read(printerServiceProvider);
    final hasPerm = await printer.hasPermissions;
    if (!hasPerm) {
      await printer.requestPermissions();
    }
    await _refreshStatus();
    ref.invalidate(pairedPrintersProvider);
  }

  Future<void> _refreshStatus() async {
    final printer = ref.read(printerServiceProvider);
    final hasPerm = await printer.hasPermissions;
    final bt = await printer.isBluetoothEnabled;
    final conn = await printer.isConnected;
    if (mounted) {
      setState(() {
        _hasPermission = hasPerm;
        _bluetoothOn = bt;
        _connected = conn;
      });
    }
  }

  Future<void> _requestPermissions() async {
    final printer = ref.read(printerServiceProvider);
    final granted = await printer.requestPermissions();
    if (!granted && mounted) {
      final open = await AppFeedback.confirm(
        context,
        title: 'صلاحية البلوتوث والأجهزة المجاورة',
        message:
            'يحتاج التطبيق إذن الأجهزة المجاورة (Nearby Devices/Bluetooth) للبحث عن الطابعة الحرارية والاتصال بها. هل تريد فتح إعدادات التطبيق لتفعيلها؟',
        confirmLabel: 'فتح الإعدادات',
      );
      if (open) {
        await openAppSettings();
      }
    }
    await _refreshStatus();
    ref.invalidate(pairedPrintersProvider);
  }

  Future<void> _withBusy(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
      await _refreshStatus();
    }
  }

  Future<void> _manualAddPrinter() async {
    final mac = await promptText(
      context,
      title: 'إدخال عنوان الماك (MAC)',
      hint: 'مثال: 66:02:BD:06:18:7B',
      confirmLabel: 'التالي',
    );
    if (mac == null || mac.trim().isEmpty || !mounted) return;

    final name = await promptText(
      context,
      title: 'اسم الطابعة',
      hint: 'S.M.H-80001D',
      initialValue: 'S.M.H-80001D',
      confirmLabel: 'حفظ واختيار',
    );
    if (!mounted) return;

    final finalName = (name?.trim().isEmpty ?? true)
        ? 'S.M.H-80001D'
        : name!.trim();
    await ref
        .read(printerControllerProvider.notifier)
        .selectDevice(PrinterDevice(name: finalName, mac: mac.trim()));
    if (mounted) {
      AppFeedback.success(context, 'تم اختيار الطابعة $finalName ($mac)');
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(printerControllerProvider);
    final devicesAsync = ref.watch(pairedPrintersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('إعدادات الطابعة'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () {
              ref.invalidate(pairedPrintersProvider);
              _refreshStatus();
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: settingsAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (settings) => ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            if (!_hasPermission) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: AppRadius.borderSm,
                  border: Border.all(
                    color: AppColors.warningBorder,
                    width: 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.ofWarning(context),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'صلاحية البلوتوث والأجهزة المجاورة غير مفعّلة',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                    ),
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.ofPrimarySoft(context),
                        foregroundColor: AppColors.ofPrimaryText(context),
                        backgroundBuilder: AppTheme.flatButtonBackground,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: _requestPermissions,
                      child: const Text('منح الإذن'),
                    ),
                  ],
                ),
              ),
            ],
            _StatusCard(
              bluetoothOn: _bluetoothOn,
              connected: _connected,
              deviceName: settings.name,
            ),
            const SizedBox(height: 18),
            const SectionTitle('حجم الورق', icon: Icons.receipt_outlined),
            UnifiedList(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('58mm')),
                      ButtonSegment(value: true, label: Text('80mm')),
                    ],
                    selected: {settings.paper80},
                    onSelectionChanged: (selection) {
                      HapticFeedback.selectionClick();
                      ref
                          .read(printerControllerProvider.notifier)
                          .setPaper(selection.first);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SectionTitle(
              'الأجهزة المُقرنة',
              icon: Icons.bluetooth_searching,
              action: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    onPressed: _manualAddPrinter,
                    icon: const Icon(Icons.edit_note, size: 16),
                    label: const Text('إدخال MAC'),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      ref.invalidate(pairedPrintersProvider);
                      _refreshStatus();
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('تحديث'),
                  ),
                ],
              ),
            ),

            devicesAsync.when(
              loading: () => const SizedBox(height: 120, child: LoadingView()),
              error: (e, _) => ErrorView(message: e.toString()),
              data: (devices) => devices.isEmpty
                  ? EmptyState(
                      message: 'اختر من القائمة في الاسفل ',
                      icon: Icons.bluetooth_searching,
                      action: OutlinedButton.icon(
                        onPressed: _manualAddPrinter,
                        icon: const Icon(Icons.add_link, size: 18),
                        label: const Text('إدخال عنوان الطابعة (MAC) يدوياً'),
                      ),
                    )
                  : RadioGroup<String>(
                      groupValue: settings.mac,
                      onChanged: (mac) {
                        if (mac == null) return;
                        for (final d in devices) {
                          if (d.mac == mac) {
                            ref
                                .read(printerControllerProvider.notifier)
                                .selectDevice(d);
                            break;
                          }
                        }
                      },
                      child: IgnorePointer(
                        ignoring: _busy,
                        child: UnifiedList(
                          children: [
                            for (final d in devices)
                              RadioListTile<String>(
                                value: d.mac,
                                title: Text(
                                  d.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Text(d.mac),
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy || !settings.isConfigured
                        ? null
                        : () => _withBusy(() async {
                            final ok = await ref
                                .read(printerControllerProvider.notifier)
                                .connect();
                            if (!context.mounted) return;
                            ok
                                ? AppFeedback.success(
                                    context,
                                    'تم الاتصال بالطابعة',
                                  )
                                : AppFeedback.error(
                                    context,
                                    'تعذّر الاتصال بالطابعة',
                                  );
                          }),
                    icon: const Icon(Icons.link, size: 19),
                    label: const Text('اتصال'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _withBusy(() async {
                            await ref
                                .read(printerControllerProvider.notifier)
                                .disconnect();
                            if (context.mounted) {
                              AppFeedback.info(context, 'تم قطع الاتصال');
                            }
                          }),
                    icon: const Icon(Icons.link_off, size: 19),
                    label: const Text('قطع'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ofDanger(context),
              ),
              onPressed: _busy
                  ? null
                  : () async {
                      final ok = await AppFeedback.confirm(
                        context,
                        title: 'إزالة الطابعة',
                        message: 'هل تريد إزالة إعدادات الطابعة المحفوظة؟',
                        confirmLabel: 'إزالة',
                        destructive: true,
                      );
                      if (!ok) return;
                      await ref
                          .read(printerControllerProvider.notifier)
                          .clear();
                    },
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('إزالة الطابعة المحفوظة'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.bluetoothOn,
    required this.connected,
    required this.deviceName,
  });

  final bool? bluetoothOn;
  final bool? connected;
  final String? deviceName;

  @override
  Widget build(BuildContext context) {
    final bt = bluetoothOn == true;
    final conn = connected == true;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: AppColors.ofBorder(context)),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIconTile(icon: Icons.print_outlined, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deviceName ?? 'لا توجد طابعة محدّدة',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'تُطبع الفاتورة كصورة لدعم العربية',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              StatusChip(
                label: bt ? 'البلوتوث مُفعّل' : 'البلوتوث متوقف',
                color: bt
                    ? AppColors.ofSuccess(context)
                    : AppColors.ofDanger(context),
                icon: bt ? Icons.bluetooth : Icons.bluetooth_disabled,
                compact: true,
              ),
              const SizedBox(width: 8),
              StatusChip(
                label: conn ? 'متصل' : 'غير متصل',
                color: conn
                    ? AppColors.ofSuccess(context)
                    : AppColors.ofMuted(context),
                icon: conn ? Icons.link : Icons.link_off,
                compact: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
