import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/theme_controller.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// الملف الشخصي — تبويب للمندوب، وصفحة مستقلة للإدارة.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    if (profile == null) {
      return const Scaffold(body: EmptyState(message: 'غير مسجّل الدخول'));
    }
    final isAdmin = profile.isAdmin;

    final content = RefreshIndicator(
      onRefresh: () async {
        await ref.read(authControllerProvider.notifier).refreshProfile();
      },
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          _ProfileHeader(profile: profile),
          const SizedBox(height: 18),
          const SectionTitle('بياناتي', icon: Icons.badge_outlined),
          UnifiedList(
            footer: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _editProfile(context, ref, profile),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('تعديل البيانات'),
              ),
            ),
            children: [
              InfoRow(
                label: 'الاسم',
                value: profile.displayName,
                icon: Icons.person_outline,
              ),
              InfoRow(
                label: 'الدور',
                value: profile.role.label,
                icon: Icons.verified_user_outlined,
              ),
              InfoRow(
                label: 'الهاتف',
                value: profile.phone ?? '—',
                icon: Icons.phone_outlined,
              ),
            ],
          ),
          const SizedBox(height: 18),
          const SectionTitle('الإعدادات', icon: Icons.settings_outlined),
          UnifiedList(
            children: [
              SwitchListTile.adaptive(
                value: ref.watch(themeModeProvider) == ThemeMode.dark,
                onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
                secondary: const Icon(
                  Icons.dark_mode_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('الوضع الليلي'),
                subtitle: const Text('تبديل المظهر بين الفاتح والداكن'),
              ),
              _Row(
                icon: Icons.print_outlined,
                title: 'إعدادات الطابعة',
                subtitle: 'ربط طابعة البلوتوث الحرارية',
                onTap: () => context.push('/printer'),
              ),
              _Row(
                icon: Icons.notifications_outlined,
                title: 'الإشعارات',
                onTap: () => context.go('/notifications'),
              ),
              if (isAdmin)
                _Row(
                  icon: Icons.people_outline,
                  title: 'إدارة المستخدمين',
                  onTap: () => context.push('/users'),
                ),
            ],
          ),
          const SizedBox(height: 22),
          AppButton(
            label: 'تسجيل الخروج',
            icon: Icons.logout_rounded,
            variant: AppButtonVariant.danger,
            isFullWidth: true,
            onPressed: () => _signOut(context, ref),
          ),
        ],
      ),
    );

    if (isAdmin) {
      return PopScope(
        canPop: Navigator.of(context).canPop(),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && context.mounted) {
            context.go('/dashboard');
          }
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('حسابي'),
            leading: BackButton(
              onPressed: () {
                if (Navigator.of(context).canPop()) {
                  context.pop();
                } else {
                  context.go('/dashboard');
                }
              },
            ),
          ),
          body: content,
        ),
      );
    }
    return AppShell(title: 'حسابي', body: content);
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'تسجيل الخروج',
      message: 'هل تريد الخروج من الحساب؟',
      confirmLabel: 'خروج',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      if (context.mounted) context.go('/login');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _editProfile(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
  ) async {
    final result = await showDialog<(String, String?)>(
      context: context,
      builder: (_) => _EditProfileDialog(profile: profile),
    );
    if (result == null) return;
    try {
      await ref
          .read(authControllerProvider.notifier)
          .updateProfile(
            fullName: result.$1,
            phone: (result.$2?.trim().isEmpty ?? true) ? null : result.$2,
          );
      if (context.mounted) AppFeedback.success(context, 'تم تحديث البيانات');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final initial = profile.displayName.characters.first;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: AppColors.ofBorder(context), width: 1),
        boxShadow: AppShadows.subtle,
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              gradient: AppColors.primaryGradient,
              shape: BoxShape.circle,
            ),
            child: Text(
              initial,
              style: const TextStyle(
                color: AppColors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  style: TextStyle(
                    color: AppColors.ofTextPrimary(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                StatusChip(
                  label: profile.role.label,
                  color: profile.isAdmin
                      ? AppColors.primaryLight
                      : AppColors.successBorder,
                  icon: profile.isAdmin
                      ? Icons.shield_outlined
                      : Icons.local_shipping_outlined,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: AppIconTile(icon: icon, size: 38),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_left, color: AppColors.muted),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.profile});

  final Profile profile;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.profile.fullName,
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.profile.phone ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'تعديل البيانات',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'الاسم الكامل'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'رقم الهاتف'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء', style: TextStyle(color: AppColors.muted)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) {
              AppFeedback.info(context, 'الاسم مطلوب');
              return;
            }
            Navigator.of(context).pop((name, _phone.text));
          },
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
