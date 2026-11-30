import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// صفحة إدارة سعر الصرف (للإدارة فقط):
/// تعديل سعر صرف الدولار يدوياً أو تحديثه تلقائياً من Liranews.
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
  ({double value, double buy, double sell, String? updatedAt})? _liveInfo;

  @override
  void dispose() {
    _rateCtrl.dispose();
    super.dispose();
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

    return Scaffold(
      appBar: AppBar(title: const Text('إدارة سعر الصرف')),
      body: rateAsync.when(
        loading: () => const LoadingView(message: 'جاري تحميل سعر الصرف'),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(usdSypRateProvider),
        ),
        data: (currentRate) {
          if (!_loaded) {
            _rateCtrl.text =
                currentRate > 0 ? Fmt.formatClean(currentRate) : '';
            _loaded = true;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // بطاقة السعر المعتمد حالياً
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.ofPrimarySoft(context),
                        borderRadius: BorderRadius.circular(14),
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

              // التحديث التلقائي من ليرة نيوز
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
                          borderRadius: BorderRadius.circular(10),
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
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.cloud_sync_outlined, size: 19),
                      label: const Text('تحديث تلقائي الآن'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // التعديل اليدوي
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'تعديل يدوي',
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
