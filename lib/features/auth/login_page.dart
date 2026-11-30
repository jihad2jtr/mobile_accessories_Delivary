import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/ui_helpers.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../widgets/app_widgets.dart';

/// حسابات التطوير للدخول السريع — تُستخدم في وضع التصحيح (kDebugMode) فقط.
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
  static const _kRememberKey = 'remember_account';
  static const _kEmailKey = 'remembered_email';
  static const _kPasswordKey = 'remembered_password';

  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _rememberAccount = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadRememberedAccount();
  }

  Future<void> _loadRememberedAccount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final remember = prefs.getBool(_kRememberKey) ?? false;
      if (!remember || !mounted) return;
      final savedEmail = prefs.getString(_kEmailKey) ?? '';
      final savedPassword = prefs.getString(_kPasswordKey) ?? '';
      setState(() {
        _rememberAccount = true;
        if (savedEmail.isNotEmpty) _email.text = savedEmail;
        if (savedPassword.isNotEmpty) _password.text = savedPassword;
      });
    } catch (_) {
      // تجاهل أخطاء التخزين المحلي في الاختبارات
    }
  }

  Future<void> _persistRememberedAccount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_rememberAccount) {
        await prefs.setBool(_kRememberKey, true);
        await prefs.setString(_kEmailKey, _email.text.trim());
        await prefs.setString(_kPasswordKey, _password.text);
      } else {
        await prefs.remove(_kRememberKey);
        await prefs.remove(_kEmailKey);
        await prefs.remove(_kPasswordKey);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .signIn(email: _email.text, password: _password.text);
      final state = ref.read(authControllerProvider);
      if (state.hasError && mounted) {
        AppFeedback.fromError(context, state.error!);
      } else {
        await _persistRememberedAccount();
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

  Future<void> _requestAccountWhatsapp() async {
    HapticFeedback.selectionClick();
    final raw = await ref.read(authRepositoryProvider).getWhatsappSignupPhone();
    var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('00')) {
      digits = digits.substring(2);
    }
    if (digits.isEmpty) {
      if (mounted) {
        AppFeedback.info(context, 'لم يتم تحديد رقم واتساب الإدارة بعد');
      }
      return;
    }

    final uri = Uri.parse(
      'https://wa.me/$digits?text=${Uri.encodeComponent('مرحباً، أرغب بطلب إنشاء حساب في تطبيق الجملاني للأكسسوارات.')}',
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      AppFeedback.error(context, 'تعذر فتح تطبيق واتساب');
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
    HapticFeedback.lightImpact();
    setState(() => _busy = true);

    final notifier = ref.read(authControllerProvider.notifier);
    try {
      await notifier.signIn(email: email, password: password);

      if (ref.read(authControllerProvider).hasError) {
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
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: AppColors.ofBg(context),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            20,
            topPadding + 28,
            20,
            bottomPadding + 24,
          ),
          child: Column(
            children: [
              // 1. رأس الهوية البصرية (اللوغو الرسمي + اسم الجملاني)
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.ofSurface(context),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AppColors.primaryBorder,
                          width: 1.2,
                        ),
                        boxShadow: AppShadows.modal,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.asset(
                          'assets/images/logo.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'الجملاني للأكسسوارات',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.ofSelectedTile(context),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppColors.ofSelectedTileBorder(context),
                          width: 0.8,
                        ),
                      ),
                      child: const Text(
                        'نظام إدارة وتوزيع إكسسوارات الهواتف',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'تسجيل الدخول إلى حسابك المعتمد',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.ofTextSecondary(context),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 2. بطاقة نموذج تسجيل الدخول
              AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                shadows: AppShadows.subtle,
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
                          hintText: 'example@masar.app',
                          prefixIcon: Icon(
                            Icons.alternate_email_rounded,
                            size: 20,
                          ),
                        ),
                        validator: (v) {
                          final value = v?.trim() ?? '';
                          if (value.isEmpty) return 'أدخل البريد الإلكتروني';
                          if (!value.contains('@')) {
                            return 'بريد إلكتروني غير صحيح';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'كلمة المرور',
                          prefixIcon: const Icon(
                            Icons.lock_outline_rounded,
                            size: 20,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              color: AppColors.ofMuted(context),
                              size: 20,
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() => _obscure = !_obscure);
                            },
                          ),
                        ),
                        validator: (v) => (v == null || v.isEmpty)
                            ? 'أدخل كلمة المرور'
                            : null,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: _busy
                                ? null
                                : () => setState(
                                    () => _rememberAccount = !_rememberAccount,
                                  ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: Checkbox(
                                    value: _rememberAccount,
                                    onChanged: _busy
                                        ? null
                                        : (v) => setState(
                                            () => _rememberAccount = v ?? false,
                                          ),
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'تذكر الحساب',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ofTextSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _busy ? null : _forgotPassword,
                            child: Text(
                              'نسيت كلمة المرور؟',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ofTextSecondary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      AppButton(
                        label: 'تسجيل الدخول',
                        icon: Icons.login_rounded,
                        isLoading: _busy,
                        isFullWidth: true,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _requestAccountWhatsapp,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(
                              color: AppColors.success.withValues(alpha: 0.6),
                            ),
                            foregroundColor: AppColors.success,
                          ),
                          icon: const Icon(Icons.chat_outlined, size: 19),
                          label: const Text(
                            'طلب إنشاء حساب (واتساب)',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 3. وضع التطوير (kDebugMode)
              if (kDebugMode) ...[
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.ofSurface(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.ofBorder(context)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Divider(color: AppColors.ofBorder(context)),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.code_rounded,
                                  size: 14,
                                  color: AppColors.ofMuted(context),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'الدخول السريع (بيئة التطوير)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ofMuted(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Divider(color: AppColors.ofBorder(context)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: _busy
                                  ? null
                                  : () => _quickLogin(
                                      email: _devAdminEmail,
                                      password: _devAdminPassword,
                                      fullName: 'مدير التطوير',
                                    ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.ofSurfaceSubtle(context),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.ofBorder(context),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.admin_panel_settings_rounded,
                                      size: 15,
                                      color: AppColors.ofTextPrimary(context),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'دخول: إدارة',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ofTextPrimary(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: _busy
                                  ? null
                                  : () => _quickLogin(
                                      email: _devDistributorEmail,
                                      password: _devDistributorPassword,
                                      fullName: 'مندوب التطوير',
                                    ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.ofSelectedTile(context),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.ofSelectedTileBorder(
                                      context,
                                    ),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.local_shipping_rounded,
                                      size: 15,
                                      color: AppColors.primary,
                                    ),
                                    SizedBox(width: 5),
                                    Text(
                                      'دخول: مندوب',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // 4. تذييل حقوق النظام
              Text(
                'الجملاني للأكسسوارات • مسار v1.0',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.ofMuted(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
