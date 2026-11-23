import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_env.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../state/auth_controller.dart';
import 'auth_scaffold.dart';

/// حسابات التطوير للدخول السريع — تُستخدم في وضع التصحيح (kDebugMode) فقط.
///
/// إن لم يكن الحساب موجوداً يُنشَأ تلقائياً بدور «مندوب».
/// حساب الإدارة يُرقّى بعدها بتنفيذ supabase/05_bootstrap_admin.sql.
const String _devAdminEmail = 'admin@masar.app';
const String _devAdminPassword = 'Masar@2026';
const String _devDistributorEmail = 'distributor@masar.app';
const String _devDistributorPassword = 'Masar@2026';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .signIn(email: _email.text, password: _password.text);
      final state = ref.read(authControllerProvider);
      if (state.hasError && mounted) {
        AppFeedback.fromError(context, state.error!);
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    if (_email.text.trim().isEmpty) {
      AppFeedback.info(context, 'أدخل البريد الإلكتروني أولاً');
      return;
    }
    try {
      await ref
          .read(authControllerProvider.notifier)
          .sendPasswordReset(_email.text);
      if (mounted) {
        AppFeedback.success(context, 'أُرسل رابط إعادة التعيين إلى بريدك');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  /// دخول سريع بحساب تطوير — ينشئ الحساب تلقائياً إن لم يكن موجوداً.
  Future<void> _quickLogin({
    required String email,
    required String password,
    required String fullName,
  }) async {
    _email.text = email;
    _password.text = password;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);

    final notifier = ref.read(authControllerProvider.notifier);
    try {
      await notifier.signIn(email: email, password: password);

      if (ref.read(authControllerProvider).hasError) {
        // الحساب غير موجود بعد — أنشئه (الدور الافتراضي: مندوب).
        final hasSession = await notifier.signUp(
          email: email,
          password: password,
          fullName: fullName,
        );
        if (!hasSession) {
          if (mounted) {
            AppFeedback.info(
              context,
              'أُنشئ الحساب ويحتاج تأكيد البريد. عطّل «Confirm email» من لوحة Supabase أثناء التطوير.',
            );
          }
          return;
        }
      }

      final state = ref.read(authControllerProvider);
      if (state.hasError) {
        if (mounted) AppFeedback.fromError(context, state.error!);
        return;
      }

      final profile = state.valueOrNull;
      if (mounted &&
          profile != null &&
          !profile.isAdmin &&
          email == _devAdminEmail) {
        AppFeedback.info(
          context,
          'هذا الحساب مندوب حالياً — نفّذ supabase/05_bootstrap_admin.sql لترقيته إلى إدارة.',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'تسجيل الدخول',
      subtitle: 'أهلاً بك في ${AppEnv.companyName}',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: (v) {
                final value = v?.trim() ?? '';
                if (value.isEmpty) return 'أدخل البريد الإلكتروني';
                if (!value.contains('@')) return 'بريد إلكتروني غير صحيح';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'كلمة المرور',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscure ? Icons.visibility_off : Icons.visibility,
                    color: AppColors.muted,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'أدخل كلمة المرور' : null,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: _busy ? null : _forgotPassword,
                child: const Text('نسيت كلمة المرور؟'),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: AppTheme.buttonHeight,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Text('دخول'),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'ليس لديك حساب؟',
                  style: TextStyle(color: AppColors.muted),
                ),
                TextButton(
                  onPressed: _busy ? null : () => context.push('/register'),
                  child: const Text('إنشاء حساب'),
                ),
              ],
            ),
            if (kDebugMode) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      'وضع التطوير',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _quickLogin(
                              email: _devAdminEmail,
                              password: _devAdminPassword,
                              fullName: 'مدير التطوير',
                            ),
                      icon: const Icon(
                        Icons.admin_panel_settings_outlined,
                        size: 18,
                      ),
                      label: const Text('دخول سريع: إدارة'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _quickLogin(
                              email: _devDistributorEmail,
                              password: _devDistributorPassword,
                              fullName: 'مندوب التطوير',
                            ),
                      icon: const Icon(Icons.local_shipping_outlined, size: 18),
                      label: const Text('دخول سريع: مندوب'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
