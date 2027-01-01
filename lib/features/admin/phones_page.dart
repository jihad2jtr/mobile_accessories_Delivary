import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/phone_brand_badge.dart';

/// صفحة إدارة الجوالات (للإدارة فقط):
/// إضافة، تعديل، وحذف الجوالات (الماركة، اسم الجوال، السعر، الرام، الذاكرة).
class PhonesPage extends ConsumerStatefulWidget {
  const PhonesPage({super.key});

  @override
  ConsumerState<PhonesPage> createState() => _PhonesPageState();
}

class _PhonesPageState extends ConsumerState<PhonesPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _onlyActive = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(phonesProvider);
    ref.invalidate(activePhonesProvider);
    await ref.read(phonesProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(phonesProvider);
    final isAdmin = ref.watch(currentProfileProvider)?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الجوالات'),
        actions: [
          IconButton(
            tooltip: _onlyActive ? 'عرض الكل' : 'المتاحة فقط',
            onPressed: () => setState(() => _onlyActive = !_onlyActive),
            icon: Icon(
              _onlyActive ? Icons.filter_alt : Icons.filter_alt_outlined,
            ),
          ),
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          if (isAdmin)
            PopupMenuButton<String>(
            tooltip: 'خيارات النشرة',
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (value) {
              switch (value) {
                case 'enable_all':
                  _toggleAllPhones(context, true);
                case 'disable_all':
                  _toggleAllPhones(context, false);
                case 'import':
                  _openImportSheet(context);
                case 'export':
                  _openExportSheet(context);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'enable_all',
                child: Row(
                  children: [
                    Icon(Icons.visibility_outlined, size: 19),
                    SizedBox(width: 10),
                    Text('تفعيل ظهور كل الجوالات للعملاء'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'disable_all',
                child: Row(
                  children: [
                    Icon(Icons.visibility_off_outlined, size: 19),
                    SizedBox(width: 10),
                    Text('تعطيل ظهور كل الجوالات للعملاء'),
                  ],
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'import',
                child: Row(
                  children: [
                    Icon(Icons.download_for_offline_outlined, size: 19),
                    SizedBox(width: 10),
                    Text('استيراد نشرة JSON'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.upload_file_outlined, size: 19),
                    SizedBox(width: 10),
                    Text('تصدير نشرة JSON'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('إضافة جوال'),
            )
          : null,
      body: Column(
        children: [
          if (isAdmin)
            Builder(
            builder: (_) {
              final controls = ref.watch(orderControlsProvider).valueOrNull ??
                  (allowPhoneOrders: true, allowAccessoryOrders: true);
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    secondary: Icon(
                      controls.allowPhoneOrders
                          ? Icons.shopping_bag_outlined
                          : Icons.pause_circle_outline_rounded,
                      color: controls.allowPhoneOrders
                          ? AppColors.success
                          : AppColors.warning,
                    ),
                    title: const Text(
                      'تفعيل طلب الجوالات (بفاتورة منفصلة)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      controls.allowPhoneOrders
                          ? 'يمكن للعملاء طلب الجوالات بفاتورة مستقلة عن الإكسسوارات'
                          : 'طلب الجوالات متوقف مؤقتاً (تظهر النشرة للقراءة فقط)',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    value: controls.allowPhoneOrders,
                    onChanged: (v) async {
                      try {
                        await ref
                            .read(authRepositoryProvider)
                            .adminSetAllowPhoneOrders(v);
                        ref.invalidate(orderControlsProvider);
                        if (context.mounted) {
                          AppFeedback.success(
                            context,
                            v
                                ? 'تم تفعيل طلب الجوالات للعملاء'
                                : 'تم إيقاف طلب الجوالات مؤقتاً',
                          );
                        }
                      } catch (e) {
                        if (context.mounted) AppFeedback.fromError(context, e);
                      }
                    },
                  ),
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: AppSearchField(
              controller: _searchCtrl,
              hintText: 'ابحث بالماركة أو اسم الجوال أو الرام أو الذاكرة...',
              onChanged: (v) => setState(() => _query = v),
              suffixWidget: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: async.when(
                loading: () =>
                    const LoadingView(message: 'جاري تحميل قائمة الجوالات'),
                error: (e, _) => ErrorView(
                  message: describeError(e),
                  onRetry: _refresh,
                ),
                data: (phones) {
                  final q = _query.trim().toLowerCase();
                  final filtered = phones.where((p) {
                    if (_onlyActive && !p.isActive) return false;
                    if (q.isEmpty) return true;
                    return p.brand.toLowerCase().contains(q) ||
                        p.modelName.toLowerCase().contains(q) ||
                        p.ram.toLowerCase().contains(q) ||
                        p.storage.toLowerCase().contains(q);
                  }).toList();

                  if (filtered.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        EmptyState(
                          message: phones.isEmpty
                              ? 'لا توجد جوالات مضافة حالياً\nاضغط «إضافة جوال» لإضافة أول جوال'
                              : 'لا توجد جوالات مطابقة للبحث',
                          icon: Icons.smartphone_outlined,
                        ),
                      ],
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final phone = filtered[i];
                      return _PhoneAdminCard(
                        phone: phone,
                        onEdit: () => _openForm(context, existing: phone),
                        onDelete: () => _confirmDelete(context, phone),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openForm(BuildContext context, {PhoneItem? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _PhoneFormSheet(existing: existing),
    );
    if (saved == true) {
      ref.invalidate(phonesProvider);
      ref.invalidate(activePhonesProvider);
    }
  }

  Future<void> _confirmDelete(BuildContext context, PhoneItem phone) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'حذف الجوال',
      message: 'هل تريد حذف "${phone.brand} ${phone.modelName}"؟',
      confirmLabel: 'حذف',
      cancelLabel: 'إلغاء',
      destructive: true,
    );
    if (!ok || !context.mounted) return;

    try {
      await ref.read(catalogRepositoryProvider).deletePhone(phone.id);
      ref.invalidate(phonesProvider);
      ref.invalidate(activePhonesProvider);
      if (context.mounted) {
        AppFeedback.success(context, 'تم حذف الجوال بنجاح');
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.error(context, describeError(e));
      }
    }
  }

  Future<void> _toggleAllPhones(BuildContext context, bool enable) async {
    final ok = await AppFeedback.confirm(
      context,
      title: enable
          ? 'تفعيل ظهور كل الجوالات'
          : 'تعطيل ظهور كل الجوالات',
      message: enable
          ? 'هل تريد تفعيل ظهور جميع الجوالات للعملاء؟'
          : 'هل تريد إخفاء جميع الجوالات عن العملاء؟',
      confirmLabel: enable ? 'تفعيل الكل' : 'تعطيل الكل',
      cancelLabel: 'إلغاء',
      destructive: !enable,
    );
    if (!ok || !context.mounted) return;

    try {
      await ref.read(catalogRepositoryProvider).setAllPhonesActive(enable);
      ref.invalidate(phonesProvider);
      ref.invalidate(activePhonesProvider);
      if (context.mounted) {
        AppFeedback.success(
          context,
          enable
              ? 'تم تفعيل ظهور كل الجوالات للعملاء'
              : 'تم تعطيل ظهور كل الجوالات للعملاء',
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.error(context, describeError(e));
      }
    }
  }

  Future<void> _openExportSheet(BuildContext context) async {
    final phones = ref.read(phonesProvider).valueOrNull ?? const <PhoneItem>[];
    if (phones.isEmpty) {
      AppFeedback.info(context, 'لا توجد جوالات لتصديرها حالياً');
      return;
    }

    final jsonString = const JsonEncoder.withIndent('  ').convert(
      phones.map((p) => p.toPayload()).toList(),
    );

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'تصدير نشرة الجوالات (JSON)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(sheetCtx),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'عدد الجوالات: ${phones.length}',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.ofTextSecondary(sheetCtx),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(sheetCtx).pop();
                await _saveJsonFile(context, jsonString);
              },
              icon: const Icon(Icons.save_alt_rounded),
              label: const Text('حفظ كملف JSON'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: jsonString));
                if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                if (context.mounted) {
                  AppFeedback.success(context, 'تم نسخ نشرة الجوالات (JSON)');
                }
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('نسخ النشرة للحافظة'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveJsonFile(BuildContext context, String jsonString) async {
    try {
      final bytes = Uint8List.fromList(utf8.encode(jsonString));
      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'حفظ نشرة الجوالات JSON',
        fileName: 'phones_list.json',
        type: FileType.custom,
        allowedExtensions: const ['json'],
        bytes: bytes,
      );
      if (savedPath == null) return;

      if (!kIsWeb && savedPath.isNotEmpty) {
        final file = File(savedPath);
        if (!await file.exists() || await file.length() == 0) {
          await file.writeAsBytes(bytes, flush: true);
        }
      }
      if (context.mounted) {
        AppFeedback.success(context, 'تم تصدير ملف الجوالات بنجاح');
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.error(context, describeError(e));
      }
    }
  }

  Future<void> _openImportSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'استيراد نشرة الجوالات (JSON)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(sheetCtx),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'يدعم ملف JSON يحتوي على مصفوفة جوالات (brand, model_name, price, ram, storage).',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.ofTextSecondary(sheetCtx),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(sheetCtx).pop();
                await _pickAndImportJsonFile(context);
              },
              icon: const Icon(Icons.folder_open_rounded),
              label: const Text('اختيار ملف JSON'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.of(sheetCtx).pop();
                await _pasteAndImportJson(context);
              },
              icon: const Icon(Icons.paste_rounded),
              label: const Text('لصق نص JSON'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndImportJsonFile(BuildContext context) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final picked = result.files.single;
      String rawJson;
      if (picked.bytes != null) {
        rawJson = utf8.decode(picked.bytes!);
      } else if (!kIsWeb && picked.path != null) {
        rawJson = await File(picked.path!).readAsString();
      } else {
        if (context.mounted) {
          AppFeedback.error(context, 'تعذّر قراءة الملف المحدد');
        }
        return;
      }

      if (context.mounted) {
        await _processJsonImport(context, rawJson);
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.error(context, describeError(e));
      }
    }
  }

  Future<void> _pasteAndImportJson(BuildContext context) async {
    final ctrl = TextEditingController();
    final rawJson = await showDialog<String>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('لصق نشرة الجوالات (JSON)'),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: ctrl,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText:
                  '[{"brand": "Samsung", "model_name": "Galaxy A55", "price": 350, "ram": "8GB", "storage": "256GB"}]',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dCtx).pop(ctrl.text),
            child: const Text('متابعة'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (rawJson != null && rawJson.trim().isNotEmpty && context.mounted) {
      await _processJsonImport(context, rawJson);
    }
  }

  Future<void> _processJsonImport(BuildContext context, String rawJson) async {
    late final List<Map<String, dynamic>> parsedItems;
    try {
      parsedItems = _parsePhonesJson(rawJson);
    } catch (e) {
      if (context.mounted) {
        AppFeedback.error(context, describeError(e));
      }
      return;
    }

    if (parsedItems.isEmpty) {
      if (context.mounted) {
        AppFeedback.error(context, 'لم يتم العثور على بيانات جوالات صالحة');
      }
      return;
    }

    final mode = await showDialog<String>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('تأكيد الاستيراد'),
        content: Text(
          'تمت قراءة ${parsedItems.length} جوال بنجاح.\nاختر طريقة الاستيراد:',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('إلغاء'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dCtx).pop('replace'),
            child: const Text('استبدال القائمة'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dCtx).pop('merge'),
            child: const Text('دمج وتحديث'),
          ),
        ],
      ),
    );
    if (mode == null || !context.mounted) return;

    try {
      final res = await ref.read(catalogRepositoryProvider).bulkImportPhones(
            parsedItems,
            replaceAll: mode == 'replace',
          );
      ref.invalidate(phonesProvider);
      ref.invalidate(activePhonesProvider);
      if (context.mounted) {
        AppFeedback.success(
          context,
          'تم الاستيراد: أُضيف ${res.inserted} وحُدّث ${res.updated}',
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.error(context, describeError(e));
      }
    }
  }

  List<Map<String, dynamic>> _parsePhonesJson(String raw) {
    final decoded = jsonDecode(raw.trim());
    final List<dynamic> list;
    if (decoded is List) {
      list = decoded;
    } else if (decoded is Map) {
      final candidate = decoded['phones'] ?? decoded['items'] ?? decoded['data'];
      if (candidate is! List) {
        throw AppException('صيغة JSON غير صالحة: يجب أن تحتوي على قائمة جوالات.');
      }
      list = candidate;
    } else {
      throw AppException('صيغة JSON غير صالحة.');
    }

    final valid = <Map<String, dynamic>>[];
    for (final entry in list) {
      if (entry is! Map) continue;
      final m = Map<String, dynamic>.from(entry);
      final brand = (m['brand'] ?? m['الماركة'] ?? m['ماركة'] ?? '')
          .toString()
          .trim();
      final modelName = (m['model_name'] ??
              m['modelName'] ??
              m['name'] ??
              m['اسم الجوال'] ??
              m['الاسم'] ??
              '')
          .toString()
          .trim();
      final ram = (m['ram'] ?? m['الرام'] ?? '').toString().trim();
      final storage =
          (m['storage'] ?? m['memory'] ?? m['الذاكرة'] ?? '').toString().trim();
      final price = Fmt.toDouble(m['price'] ?? m['السعر'] ?? m['سعر الجوال']);
      final isActiveRaw = m['is_active'] ?? m['isActive'];
      final isActive = isActiveRaw is bool ? isActiveRaw : true;

      if (brand.isEmpty ||
          modelName.isEmpty ||
          ram.isEmpty ||
          storage.isEmpty ||
          price == null ||
          price < 0) {
        continue;
      }

      valid.add({
        'brand': brand,
        'model_name': modelName,
        'price': price,
        'ram': ram,
        'storage': storage,
        'is_active': isActive,
      });
    }
    return valid;
  }
}

class _PhoneAdminCard extends StatelessWidget {
  const _PhoneAdminCard({
    required this.phone,
    required this.onEdit,
    required this.onDelete,
  });

  final PhoneItem phone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onEdit,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PhoneBrandBadge(brand: phone.brand, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.navyLight.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        phone.brand,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (!phone.isActive)
                      StatusChip(
                        label: 'غير متاح',
                        color: AppColors.ofDanger(context),
                        compact: true,
                      ),
                    const Spacer(),
                    Text(
                      Fmt.moneyWithCurrency(phone.price),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofSuccess(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  phone.modelName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _SpecBadge(
                      icon: Icons.memory_rounded,
                      label: 'الرام: ${phone.ram}',
                    ),
                    _SpecBadge(
                      icon: Icons.sd_storage_outlined,
                      label: 'الذاكرة: ${phone.storage}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'حذف',
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              color: AppColors.ofDanger(context),
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecBadge extends StatelessWidget {
  const _SpecBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.ofBg(context),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.ofBorder(context), width: 0.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.ofTextSecondary(context)),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ofTextSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneFormSheet extends ConsumerStatefulWidget {
  const _PhoneFormSheet({this.existing});

  final PhoneItem? existing;

  @override
  ConsumerState<_PhoneFormSheet> createState() => _PhoneFormSheetState();
}

class _PhoneFormSheetState extends ConsumerState<_PhoneFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _brandCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _ramCtrl;
  late final TextEditingController _storageCtrl;
  late bool _isActive;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _brandCtrl = TextEditingController(text: e?.brand ?? '');
    _modelCtrl = TextEditingController(text: e?.modelName ?? '');
    _priceCtrl = TextEditingController(
      text: e != null ? Fmt.formatClean(e.price) : '',
    );
    _ramCtrl = TextEditingController(text: e?.ram ?? '');
    _storageCtrl = TextEditingController(text: e?.storage ?? '');
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _brandCtrl.dispose();
    _modelCtrl.dispose();
    _priceCtrl.dispose();
    _ramCtrl.dispose();
    _storageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final price = Fmt.toDouble(_priceCtrl.text);
    if (price == null || price < 0) {
      AppFeedback.error(context, 'يرجى إدخال سعر صحيح');
      return;
    }

    setState(() => _saving = true);
    try {
      final repo = ref.read(catalogRepositoryProvider);
      if (_isEdit) {
        await repo.updatePhone(
          id: widget.existing!.id,
          brand: _brandCtrl.text,
          modelName: _modelCtrl.text,
          price: price,
          ram: _ramCtrl.text,
          storage: _storageCtrl.text,
          isActive: _isActive,
        );
      } else {
        await repo.createPhone(
          brand: _brandCtrl.text,
          modelName: _modelCtrl.text,
          price: price,
          ram: _ramCtrl.text,
          storage: _storageCtrl.text,
          isActive: _isActive,
        );
      }
      if (mounted) {
        AppFeedback.success(
          context,
          _isEdit ? 'تم تحديث بيانات الجوال' : 'تمت إضافة الجوال بنجاح',
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.error(context, describeError(e));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 16),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.ofBorder(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                _isEdit ? 'تعديل بيانات الجوال' : 'إضافة جوال جديد',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ofTextPrimary(context),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _brandCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'ماركة الجوال *',
                  hintText: 'مثال: Samsung, Apple, Xiaomi',
                  prefixIcon: Icon(Icons.branding_watermark_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'أدخل ماركة الجوال' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _modelCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'اسم الجوال *',
                  hintText: 'مثال: Galaxy A55, iPhone 15 Pro',
                  prefixIcon: Icon(Icons.smartphone_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'أدخل اسم الجوال' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                textInputAction: TextInputAction.next,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'سعر الجوال *',
                  hintText: 'مثال: 250',
                  prefixIcon: Icon(Icons.attach_money_rounded),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'أدخل سعر الجوال';
                  final parsed = Fmt.toDouble(v);
                  if (parsed == null || parsed < 0) return 'أدخل سعراً صحيحاً';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _ramCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'الرام *',
                        hintText: 'مثال: 8GB',
                        prefixIcon: Icon(Icons.memory_rounded),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'أدخل الرام' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _storageCtrl,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'الذاكرة *',
                        hintText: 'مثال: 256GB',
                        prefixIcon: Icon(Icons.sd_storage_outlined),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'أدخل الذاكرة'
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('متاح للعرض للعملاء'),
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(_isEdit ? 'حفظ التعديلات' : 'إضافة الجوال'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
