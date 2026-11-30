import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/user_models.dart';
import '../../state/core_providers.dart';
import '../../widgets/app_widgets.dart';

/// صفحة تعديل رصيد المستخدم وعرض سجل حركات الرصيد (للإدارة فقط).
class UserBalancePage extends ConsumerStatefulWidget {
  const UserBalancePage({super.key, required this.user});

  final Profile user;

  @override
  ConsumerState<UserBalancePage> createState() => _UserBalancePageState();
}

class _UserBalancePageState extends ConsumerState<UserBalancePage> {
  late double _currentBalance = widget.user.customerBalance;
  late final TextEditingController _amountCtrl = TextEditingController(
    text: Fmt.formatClean(widget.user.customerBalance),
  );
  final TextEditingController _noteCtrl = TextEditingController();

  List<CustomerBalanceLog> _logs = [];
  bool _loadingLogs = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLogs() async {
    setState(() => _loadingLogs = true);
    try {
      final rows = await ref
          .read(authRepositoryProvider)
          .listUserBalanceLogs(widget.user.id);
      if (mounted) {
        setState(() {
          _logs = rows;
          _loadingLogs = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingLogs = false);
    }
  }

  void _stepAmount(double delta) {
    final current = Fmt.toDouble(_amountCtrl.text.trim()) ?? 0;
    final next = current + delta;
    setState(() {
      _amountCtrl.text = Fmt.formatClean(next);
    });
  }

  Future<void> _saveBalance([double? overrideValue]) async {
    if (_saving) return;
    final val = overrideValue ?? (Fmt.toDouble(_amountCtrl.text.trim()) ?? 0);
    setState(() => _saving = true);
    try {
      final updated = await ref
          .read(authRepositoryProvider)
          .adminSetUserBalance(
            widget.user.id,
            val,
            note: _noteCtrl.text.trim(),
          );
      if (!mounted) return;
      setState(() {
        _currentBalance = updated.customerBalance;
        _amountCtrl.text = Fmt.formatClean(updated.customerBalance);
        _noteCtrl.clear();
        _saving = false;
      });
      AppFeedback.success(context, 'تم تحديث الرصيد بنجاح');
      await _loadLogs();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDebt = _currentBalance < 0;
    final isCredit = _currentBalance > 0;
    final balanceColor = isDebt
        ? AppColors.ofDanger(context)
        : (isCredit
              ? AppColors.ofSuccess(context)
              : AppColors.ofTextSecondary(context));

    return Scaffold(
      appBar: AppBar(
        title: Text('رصيد ${widget.user.displayName}'),
        actions: [
          IconButton(
            tooltip: 'تحديث السجل',
            onPressed: _loadLogs,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadLogs,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // بطاقة الرصيد الحالي
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: balanceColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.account_balance_wallet_outlined,
                      color: balanceColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'الرصيد الحالي',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.ofTextSecondary(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isDebt
                              ? '-${Fmt.money(_currentBalance.abs())} (عليه دين)'
                              : (isCredit
                                    ? '+${Fmt.money(_currentBalance)} (له في ذمتنا)'
                                    : 'مسدد (0)'),
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900,
                            color: balanceColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // بطاقة تعديل الرصيد مع أزرار + و - بجانب المستطيل
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'تعديل الرصيد',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'القيمة الموجبة (+) رصيد للعميل في ذمتنا، والقيمة السالبة (-) دين على العميل.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      // زر الزيادة (+)
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: FilledButton(
                          onPressed: _saving ? null : () => _stepAmount(1000),
                          style: FilledButton.styleFrom(
                            padding: EdgeInsets.zero,
                            backgroundColor: AppColors.success,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Icon(Icons.add_rounded, size: 24),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // مستطيل إدخال الرصيد
                      Expanded(
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'الرصيد',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // زر التنقيص (-)
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: FilledButton(
                          onPressed: _saving ? null : () => _stepAmount(-1000),
                          style: FilledButton.styleFrom(
                            padding: EdgeInsets.zero,
                            backgroundColor: AppColors.danger,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Icon(Icons.remove_rounded, size: 24),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظة (اختياري)',
                      hintText: 'مثال: دفعة نقدية أو تصفية حساب',
                      prefixIcon: Icon(Icons.note_alt_outlined, size: 18),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _saving ? null : () => _saveBalance(0),
                          icon: const Icon(Icons.restart_alt_rounded, size: 18),
                          label: const Text('تصفير (0)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : () => _saveBalance(),
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save_outlined, size: 18),
                          label: const Text('حفظ الرصيد'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // سجل الرصيد
            const SectionTitle(
              'سجل الرصيد',
              icon: Icons.history_rounded,
            ),
            const SizedBox(height: 8),
            if (_loadingLogs)
              const Padding(
                padding: EdgeInsets.all(24),
                child: LoadingView(message: 'جاري تحميل سجل الرصيد'),
              )
            else if (_logs.isEmpty)
              const EmptyState(
                message: 'لا توجد حركات مسجلة في سجل الرصيد بعد',
                icon: Icons.receipt_long_outlined,
              )
            else
              for (final log in _logs) ...[
                _BalanceLogTile(log: log),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }
}

class _BalanceLogTile extends StatelessWidget {
  const _BalanceLogTile({required this.log});

  final CustomerBalanceLog log;

  @override
  Widget build(BuildContext context) {
    final isPos = log.amountDelta > 0;
    final isNeg = log.amountDelta < 0;
    final deltaColor = isPos
        ? AppColors.ofSuccess(context)
        : (isNeg
              ? AppColors.ofDanger(context)
              : AppColors.ofMuted(context));
    final sourceLabel = switch (log.source) {
      'invoice' => 'فاتورة',
      'reset' => 'تصفير',
      _ => 'تعديل يدوي',
    };

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: deltaColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isPos
                  ? Icons.arrow_upward_rounded
                  : (isNeg
                        ? Icons.arrow_downward_rounded
                        : Icons.horizontal_rule_rounded),
              color: deltaColor,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusChip(
                      label: sourceLabel,
                      color: log.source == 'invoice'
                          ? AppColors.info
                          : AppColors.primary,
                      compact: true,
                    ),
                    const SizedBox(width: 6),
                    if (log.createdAt != null)
                      Text(
                        Fmt.dateTime(log.createdAt),
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.ofMuted(context),
                        ),
                      ),
                  ],
                ),
                if (log.note != null && log.note!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    log.note!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  'الرصيد بعد الحركة: ${log.balanceAfter > 0 ? '+${Fmt.money(log.balanceAfter)}' : (log.balanceAfter < 0 ? '-${Fmt.money(log.balanceAfter.abs())}' : 'مسدد (0)')}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.ofTextSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isPos
                ? '+${Fmt.money(log.amountDelta)}'
                : (isNeg ? '-${Fmt.money(log.amountDelta.abs())}' : '0'),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: deltaColor,
            ),
          ),
        ],
      ),
    );
  }
}
