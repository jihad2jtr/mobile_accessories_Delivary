import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../state/core_providers.dart';
import '../../state/currency_controller.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// صفحة إدارة العملة وسعر الصرف وتقريب الليرة السورية (للإدارة فقط):
/// • اختيار العملة الافتراضية للتطبيق (دولار أو ليرة سورية)
/// • تخصيص تقريب الأسعار بالليرة السورية مع معاينة فورية
/// • تعديل سعر الصرف يدوياً أو تحديثه تلقائياً من Liranews
class ExchangeRatePage extends ConsumerStatefulWidget {
  const ExchangeRatePage({super.key});

  @override
  ConsumerState<ExchangeRatePage> createState() => _ExchangeRatePageState();
}

class _ExchangeRatePageState extends ConsumerState<ExchangeRatePage> {
  final _rateCtrl = TextEditingController();
  bool _loaded = false;
  bool _saving = false;
  bool _fetchingLive = false;
  bool _savingCurrency = false;
  bool _savingRounding = false;
  ({double value, double buy, double sell, String? updatedAt})? _liveInfo;

  @override
  void dispose() {
    _rateCtrl.dispose();
    super.dispose();
  }

  Future<void> _setDefaultCurrency(AppCurrency next) async {
    if (_savingCurrency) return;
    setState(() => _savingCurrency = true);
    try {
      await ref.read(authRepositoryProvider).adminSetDefaultCurrency(next);
      ref.invalidate(defaultCurrencyProvider);
      await ref.read(customerCurrencyProvider.notifier).syncAdminDefault(next);
      if (mounted) {
        AppFeedback.success(
          context,
          'تم تعيين العملة الافتراضية إلى ${next.label}',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _savingCurrency = false);
    }
  }

  Future<void> _setRoundingStep(String mode) async {
    if (_savingRounding) return;
    setState(() => _savingRounding = true);
    try {
      await ref.read(authRepositoryProvider).adminSetSypRoundingStep(mode);
      Fmt.sypRoundingMode = mode;
      ref.invalidate(sypRoundingStepProvider);
      if (mounted) {
        AppFeedback.success(context, 'تم حفظ إعداد تقريب الليرة السورية');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _savingRounding = false);
    }
  }

  Future<void> _saveManual() async {
    if (_saving) return;
    final val = Fmt.toDouble(_rateCtrl.text.trim());
    if (val == null || val <= 0) {
      AppFeedback.info(context, 'أدخل سعر صرف صحيح أكبر من صفر');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).adminSetUsdSypRate(val);
      ref.invalidate(usdSypRateProvider);
      if (mounted) {
        AppFeedback.success(context, 'تم حفظ سعر الصرف بنجاح');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _fetchAndSaveLive() async {
    if (_fetchingLive || _saving) return;
    setState(() => _fetchingLive = true);
    try {
      final live =
          await ref.read(authRepositoryProvider).fetchLiveUsdSypRate();
      await ref.read(authRepositoryProvider).adminSetUsdSypRate(live.value);
      ref.invalidate(usdSypRateProvider);
      if (!mounted) return;
      setState(() {
        _liveInfo = live;
        _rateCtrl.text = Fmt.formatClean(live.value);
        _fetchingLive = false;
      });
      AppFeedback.success(
        context,
        'تم التحديث التلقائي وحفظ السعر (${Fmt.formatClean(live.value)}) بنجاح',
      );
    } catch (e) {
      if (mounted) {
        setState(() => _fetchingLive = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rateAsync = ref.watch(usdSypRateProvider);
    final defaultCurrency =
        ref.watch(defaultCurrencyProvider).valueOrNull ?? AppCurrency.syp;
    final roundingMode =
        ref.watch(sypRoundingStepProvider).valueOrNull ?? Fmt.sypRoundingMode;

    return Scaffold(
      appBar: AppBar(title: const Text('العملة وسعر الصرف')),
      body: rateAsync.when(
        loading: () => const LoadingView(message: 'جاري تحميل إعدادات العملة'),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () {
            ref.invalidate(usdSypRateProvider);
            ref.invalidate(defaultCurrencyProvider);
            ref.invalidate(sypRoundingStepProvider);
          },
        ),
        data: (currentRate) {
          if (!_loaded) {
            _rateCtrl.text =
                currentRate > 0 ? Fmt.formatClean(currentRate) : '';
            _loaded = true;
          }

          final previewRate = currentRate > 0 ? currentRate : 159.0;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
            children: [
              // 1) بطاقة السعر المعتمد حالياً
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.ofPrimarySoft(context),
                        borderRadius: AppRadius.borderMd,
                      ),
                      child: const Icon(
                        Icons.currency_exchange_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'سعر الصرف المعتمد في الفواتير',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.ofTextSecondary(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            currentRate > 0
                                ? '1 دولار = ${Fmt.formatClean(currentRate)} ل.س'
                                : 'غير محدد',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2) العملة الافتراضية بيد الأدمن
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.payments_outlined,
                          size: 19,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'العملة الافتراضية للتطبيق',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                        ),
                        if (_savingCurrency)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'تُستخدم هذه العملة افتراضياً في متجر العملاء وعند إنشاء الفواتير الجديدة (مع إمكانية التبديل اليدوي).',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<AppCurrency>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: AppCurrency.syp,
                          icon: Icon(Icons.money_rounded, size: 17),
                          label: Text('ليرة سورية (ل.س)'),
                        ),
                        ButtonSegment(
                          value: AppCurrency.usd,
                          icon: Icon(Icons.attach_money_rounded, size: 17),
                          label: Text('دولار أمريكي (\$)'),
                        ),
                      ],
                      selected: {defaultCurrency},
                      onSelectionChanged: _savingCurrency
                          ? null
                          : (sel) {
                              if (sel.first != defaultCurrency) {
                                _setDefaultCurrency(sel.first);
                              }
                            },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 3) تقريب الأسعار بالليرة السورية
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.tune_rounded,
                          size: 19,
                          color: AppColors.teal,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'تقريب الأسعار بالليرة السورية',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                        ),
                        if (_savingRounding)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'اختر قيمة التقريب المناسبة لأسعار الليرة السورية، أو «تلقائي ذكي» لتقريب كل مبلغ حسب حجمه.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final opt in Fmt.sypRoundingOptions)
                          AppFilterChip(
                            label: opt.label,
                            selected: roundingMode == opt.value,
                            onSelected: _savingRounding
                                ? (_) {}
                                : (_) {
                                    if (roundingMode != opt.value) {
                                      _setRoundingStep(opt.value);
                                    }
                                  },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.ofSurfaceSubtle(context),
                        borderRadius: AppRadius.borderSm,
                        border: Border.all(color: AppColors.ofBorder(context)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'معاينة الأسعار بعد التقريب (بسعر ${Fmt.formatClean(previewRate)} ل.س):',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ofTextSecondary(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final sample in const [0.5, 1.0, 3.7, 12.5, 100.0])
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.ofSurface(context),
                                    borderRadius: AppRadius.borderXs,
                                    border: Border.all(
                                      color: AppColors.ofBorder(context),
                                    ),
                                  ),
                                  child: Text(
                                    '${Fmt.formatClean(sample)}\$ ← ${Fmt.moneySyp(sample, previewRate, roundingMode: roundingMode)}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ofTextPrimary(context),
                                      fontFeatures: AppTypography.tabularFigures,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 4) التحديث التلقائي من ليرة نيوز
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'تحديث تلقائي من الإنترنت',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'جلب سعر صرف الدولار مقابل الليرة السورية مباشرة من موقع ليرة نيوز واعتماده في قاعدة البيانات.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                    if (_liveInfo != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.successSoft,
                          borderRadius: AppRadius.borderSm,
                          border: Border.all(color: AppColors.successBorder),
                        ),
                        child: Text(
                          'السعر: ${Fmt.formatClean(_liveInfo!.value)}  |  شراء: ${Fmt.formatClean(_liveInfo!.buy)}  |  مبيع: ${Fmt.formatClean(_liveInfo!.sell)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ofSuccess(context),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed:
                          (_fetchingLive || _saving) ? null : _fetchAndSaveLive,
                      icon: _fetchingLive
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const Icon(Icons.cloud_sync_outlined, size: 19),
                      label: const Text('تحديث تلقائي الآن'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 5) التعديل اليدوي
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'تعديل يدوي لسعر الصرف',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _rateCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'سعر صرف 1 دولار بالليرة السورية',
                        hintText: 'مثال: 159',
                        prefixIcon: Icon(Icons.attach_money_rounded),
                        suffixText: 'ل.س',
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: (_saving || _fetchingLive) ? null : _saveManual,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined, size: 19),
                      label: const Text('حفظ السعر يدوياً'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
