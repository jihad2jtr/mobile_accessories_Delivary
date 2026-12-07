import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../data/models/user_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';

/// نتيجة إنشاء حساب تلقائي لمحل.
class CreatedShopAccount {
  const CreatedShopAccount({
    required this.shop,
    required this.profile,
    required this.email,
    required this.password,
  });

  final Shop shop;
  final Profile profile;
  final String email;
  final String password;

  String get shareMessage {
    final contact = shop.contactName?.trim() ?? '';
    final greeting = contact.isNotEmpty
        ? 'أهلاً بك أستاذ $contact، معك شركة الجملاني لكافة خدمات الجوال 🤝'
        : 'أهلاً بكم، معك شركة الجملاني لكافة خدمات الجوال 🤝';

    return [
      'السلام عليكم ورحمة الله وبركاته',
      greeting,
      'يسرّنا انضمامكم إلينا، ونود إعلامكم بأنه تم إنشاء وتفعيل حساب الجملة الخاص بمتجركم (${shop.name}) على تطبيقنا، لتسهيل طلبياتكم ومتابعة أحدث العروض بكل مرونة.',
      '🔐 بيانات الدخول الخاصة بالمحل:',
      'اسم المحل: ${shop.name}',
      'البريد الإلكتروني: $email',
      'كلمة المرور: $password',
      '✨ أبرز مزايا التطبيق لعملاء الجملة:',
      'طلب الفواتير بسهولة',
      'حسومات وعروض حصرية متاحة لمستخدمي التطبيق فقط',
      'تحديثات فورية للإكسسوار',
      '',
      'الاطلاع على الأسعار: معرفة أسعار الجملة المحدثة أولاً بأول لتسهيل تسعير بضاعتك.',
      '',
      'متابعة سجل الطلبات: مراجعة فواتيرك السابقة وحالة طلبياتك الحالية بكل وضوح.',
      '',
      'نتمنى لكم عملاً موفقاً ورزقاً وفيراً، وفي حال واجهتكم أي صعوبة في تسجيل الدخول أو احتجتم لأي مساعدة، فريقنا جاهز لخدمتكم دائماً.',
      'مع تحيات فريق الجملاني لكافة خدمات الجوال 🧡',
    ].join('\n');
  }
}

/// توليد كلمة مرور رقمية واضحة من 8 أرقام سهلة القراءة والكتابة.
String _generatePassword() {
  final rng = Random.secure();
  return List.generate(8, (_) => rng.nextInt(10).toString()).join();
}

const _kLastGuestNumKey = 'last_auto_guest_number';

/// جلب الرقم التالي المتوقع لبريد `gust<N>@aljumlani.com` بدءاً من 101.
Future<int> _getInitialGuestNumber() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt(_kLastGuestNumKey) ?? 100;
    return last < 100 ? 101 : last + 1;
  } catch (_) {
    return 101;
  }
}

Future<void> _saveLastGuestNumber(int num) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kLastGuestNumKey, num);
  } catch (_) {}
}

/// إنشاء حساب عميل تلقائي مربوط بالمحل ثم عرض تفاصيله مع أزرار النسخ والمشاركة عبر واتساب.
Future<void> createAutoAccountForShop(
  BuildContext context,
  WidgetRef ref,
  Shop shop,
) async {
  final authRepo = ref.read(authRepositoryProvider);

  // التحقق من وجود حساب مرتبط مسبقاً بهذا المحل لتنبيه الإدارة قبل المتابعة
  List<Profile> existingProfiles = const [];
  try {
    existingProfiles = await authRepo.listProfiles();
  } catch (_) {}

  if (!context.mounted) return;
  final linked = existingProfiles.where((p) => p.shopId == shop.id).toList();
  if (linked.isNotEmpty) {
    final proceed = await AppFeedback.confirm(
      context,
      title: 'حساب مرتبط مسبقاً',
      message:
          'المحل "${shop.name}" مرتبط مسبقاً بالحساب (${linked.first.displayName}). '
          'هل تريد إنشاء حساب إضافي جديد له؟',
      confirmLabel: 'إنشاء حساب جديد',
    );
    if (!proceed || !context.mounted) return;
  } else {
    final confirm = await AppFeedback.confirm(
      context,
      title: 'إنشاء حساب تلقائي للمحل',
      message:
          'سيتم إنشاء حساب عميل تلقائي مربوط بمحل "${shop.name}" وإضافته لقائمة المستخدمين.',
      confirmLabel: 'إنشاء الحساب',
    );
    if (!confirm || !context.mounted) return;
  }

  // إظهار مؤشر تحميل أثناء الإنشاء
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 14),
                Text('جاري إنشاء الحساب التلقائي...'),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  CreatedShopAccount? created;
  Object? lastError;

  try {
    var nextNum = await _getInitialGuestNumber();
    final password = _generatePassword();

    for (var attempt = 0; attempt < 50; attempt++) {
      final email = 'gust$nextNum@aljumlani.com';
      try {
        final profile = await authRepo.adminCreateUser(
          email: email,
          password: password,
          fullName: shop.name,
          phone: shop.phone,
          role: UserRole.customer,
          shopId: shop.id,
        );
        await _saveLastGuestNumber(nextNum);
        created = CreatedShopAccount(
          shop: shop,
          profile: profile,
          email: email,
          password: password,
        );
        break;
      } catch (e) {
        final msg = e.toString();
        if (msg.contains('مسجل مسبقاً') || msg.contains('already')) {
          nextNum++;
          lastError = e;
          continue;
        }
        rethrow;
      }
    }
    if (created == null && lastError != null) {
      throw lastError;
    }
  } catch (e) {
    lastError = e;
  }

  if (context.mounted) {
    Navigator.of(context, rootNavigator: true).pop();
  }
  if (!context.mounted) return;

  if (created == null) {
    AppFeedback.fromError(
      context,
      lastError ?? AppException('تعذر إنشاء الحساب التلقائي'),
    );
    return;
  }

  ref.invalidate(usersProvider);

  await showDialog<void>(
    context: context,
    builder: (dCtx) => _CreatedAccountDialog(account: created!),
  );
}

class _CreatedAccountDialog extends StatelessWidget {
  const _CreatedAccountDialog({required this.account});

  final CreatedShopAccount account;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: account.shareMessage));
    if (context.mounted) {
      AppFeedback.success(context, 'تم نسخ تفاصيل الحساب');
    }
  }

  Future<void> _shareWhatsapp(BuildContext context) async {
    final rawPhone = (account.shop.phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    final encoded = Uri.encodeComponent(account.shareMessage);
    final url = rawPhone.isNotEmpty
        ? 'https://wa.me/$rawPhone?text=$encoded'
        : 'https://wa.me/?text=$encoded';
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      AppFeedback.error(context, 'تعذر فتح تطبيق واتساب');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.check_circle_rounded, color: AppColors.success),
          SizedBox(width: 8),
          Expanded(child: Text('تم إنشاء الحساب بنجاح')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'تم ربط الحساب بمحل "${account.shop.name}" وإضافته إلى قائمة المستخدمين.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.ofTextSecondary(context),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.ofBg(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.ofBorder(context),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CredRow(label: 'البريد الإلكتروني', value: account.email),
                  const Divider(height: 16),
                  _CredRow(label: 'كلمة المرور', value: account.password),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.success,
              ),
              onPressed: () => _shareWhatsapp(context),
              icon: const Icon(Icons.share_rounded),
              label: const Text('مشاركة عبر واتساب'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _copy(context),
              icon: const Icon(Icons.copy_rounded),
              label: const Text('نسخ تفاصيل الحساب'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إغلاق'),
        ),
      ],
    );
  }
}

class _CredRow extends StatelessWidget {
  const _CredRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.ofTextSecondary(context),
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                value,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ofTextPrimary(context),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'نسخ $label',
          icon: const Icon(Icons.copy_rounded, size: 18),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: value));
            if (context.mounted) {
              AppFeedback.success(context, 'تم نسخ $label');
            }
          },
        ),
      ],
    );
  }
}
