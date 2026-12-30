import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_env.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/expense_models.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// صفحة إدارة وسجل المصروفات — للمندوب والإدارة
class ExpensesPage extends ConsumerStatefulWidget {
  const ExpensesPage({super.key});

  @override
  ConsumerState<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends ConsumerState<ExpensesPage> {
  String? _selectedCategory;
  String? _selectedDistributorId;
  String _dateRange = 'month'; // 'today', 'week', 'month', 'all'
  String _verifyFilter = 'all'; // 'all', 'unverified', 'verified'

  DateTime? get _fromDate {
    final now = DateTime.now();
    return switch (_dateRange) {
      'today' => DateTime(now.year, now.month, now.day),
      'week' => DateTime(now.year, now.month, now.day - 7),
      'month' => DateTime(now.year, now.month, 1),
      _ => null,
    };
  }

  DateTime? get _toDate {
    final now = DateTime.now();
    return switch (_dateRange) {
      'today' => DateTime(now.year, now.month, now.day, 23, 59, 59),
      'week' => DateTime(now.year, now.month, now.day, 23, 59, 59),
      'month' => DateTime(now.year, now.month + 1, 0, 23, 59, 59),
      _ => null,
    };
  }

  ExpenseFilter _buildFilter(bool isAdmin, Profile? profile) {
    return ExpenseFilter(
      distributorId: isAdmin ? _selectedDistributorId : profile?.id,
      category: _selectedCategory,
      fromDate: _fromDate,
      toDate: _toDate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final isAdmin = profile?.isAdmin ?? false;
    final filter = _buildFilter(isAdmin, profile);
    final expensesAsync = ref.watch(expensesProvider(filter));

    return AppShell(
      title: 'المصروفات',
      actions: [
        IconButton(
          tooltip: 'تحديث',
          icon: Icon(Icons.refresh),
          onPressed: () => ref.invalidate(expensesProvider),
        ),
      ],
      floatingActionButton: AppPrimaryFab(
        label: 'تسجيل مصروف',
        icon: Icons.add_card_outlined,
        onPressed: () => _showAddExpenseDialog(context),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(expensesProvider);
          await ref.read(expensesProvider(filter).future);
        },
        child: expensesAsync.when(
          loading: () => const LoadingView(message: 'جاري تحميل المصروفات...'),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(expensesProvider),
          ),
          data: (items) {
            final summary = ExpenseSummary.fromList(items);
            final visibleItems = switch (_verifyFilter) {
              'unverified' => items.where((e) => !e.isVerified).toList(),
              'verified' => items.where((e) => e.isVerified).toList(),
              _ => items,
            };

            return ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                // 1) بطاقة ملخص المصروفات
                _ExpenseSummaryCard(
                  summary: summary,
                  isAdmin: isAdmin,
                  dateRangeLabel: _dateRangeLabel,
                ),
                const SizedBox(height: 12),

                // 2) فلاتر الإدارة (المندوب والنطاق الزمني)
                if (isAdmin) ...[
                  _AdminFiltersBar(
                    selectedDistributorId: _selectedDistributorId,
                    dateRange: _dateRange,
                    onDistributorChanged: (id) {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedDistributorId = id);
                    },
                    onDateRangeChanged: (range) {
                      HapticFeedback.selectionClick();
                      setState(() => _dateRange = range);
                    },
                  ),
                  const SizedBox(height: 10),
                ],

                // 3) شريط تصنيف الفئات (وقود، صيانة، طعام...)
                _CategoryChips(
                  selectedCategory: _selectedCategory,
                  onSelected: (cat) {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedCategory = cat);
                  },
                ),
                const SizedBox(height: 8),

                // 3.5) تصفية حسب حالة التوثيق
                _VerifyFilterChips(
                  value: _verifyFilter,
                  unverifiedCount: summary.unverifiedCount,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _verifyFilter = v);
                  },
                ),
                const SizedBox(height: 14),

                // 4) قائمة المصروفات
                Row(
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 16,
                      color: AppColors.ofMuted(context),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'سجل العمليات (${visibleItems.length})',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      Fmt.moneyWithCurrency(summary.totalAmount),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                if (visibleItems.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: EmptyState(
                      icon: Icons.receipt_long_outlined,
                      message: 'لا توجد مصروفات مسجلة في هذه الفترة',
                    ),
                  )
                else
                  UnifiedList(
                    children: [
                      for (final expense in visibleItems)
                        _ExpenseTile(
                          expense: expense,
                          isAdmin: isAdmin,
                          currentUserId: profile?.id,
                          onVerify: () => _confirmVerify(expense),
                          onDelete: () => _confirmDelete(expense),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  String get _dateRangeLabel => switch (_dateRange) {
    'today' => 'اليوم',
    'week' => 'آخر 7 أيام',
    'month' => 'هذا الشهر',
    _ => 'كل الفترات',
  };

  Future<void> _showAddExpenseDialog(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
      builder: (ctx) => const _AddExpenseSheet(),
    );

    if (created == true) {
      ref.invalidate(expensesProvider);
    }
  }

  Future<void> _confirmVerify(Expense expense) async {
    final note = await promptText(
      context,
      title: 'توثيق المصروف',
      hint: 'ملاحظة التوثيق (اختياري)',
      confirmLabel: 'تم توثيق المصروف',
    );
    if (note == null) return;

    try {
      await ref
          .read(expenseRepositoryProvider)
          .verifyExpense(expense.id, note: note.isEmpty ? null : note);
      if (mounted) {
        AppFeedback.success(context, 'تم توثيق المصروف بنجاح');
        ref.invalidate(expensesProvider);
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _confirmDelete(Expense expense) async {
    final confirm = await AppFeedback.confirm(
      context,
      title: 'حذف المصروف',
      message:
          'هل تريد بالتأكيد حذف مصروف «${expense.title}» بقيمة ${Fmt.moneyWithCurrency(expense.amount)}؟',
      confirmLabel: 'حذف',
      destructive: true,
    );

    if (!confirm) return;

    try {
      await ref.read(expenseRepositoryProvider).deleteExpense(expense.id);
      if (mounted) {
        AppFeedback.success(context, 'تم حذف المصروف بنجاح');
        ref.invalidate(expensesProvider);
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }
}

/// White expense summary card with semantic metric accents.
class _ExpenseSummaryCard extends StatelessWidget {
  const _ExpenseSummaryCard({
    required this.summary,
    required this.isAdmin,
    required this.dateRangeLabel,
  });

  final ExpenseSummary summary;
  final bool isAdmin;
  final String dateRangeLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: AppColors.ofBorder(context), width: 1),
        boxShadow: AppShadows.subtle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.primary,
                size: 17,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isAdmin
                      ? 'إجمالي المصروفات ($dateRangeLabel)'
                      : 'مصروفاتي ($dateRangeLabel)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.ofTextSecondary(context),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              StatusChip(
                label: '${summary.count} حركة',
                color: AppColors.primary,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                Fmt.moneyWithCurrency(summary.totalAmount),
                style: TextStyle(
                  color: AppColors.ofTextPrimary(context),
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Divider(color: AppColors.ofBorder(context), height: 1),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _MetricItem(
                  label: 'اليوم:',
                  value: Fmt.moneyWithCurrency(summary.todayAmount),
                  color: AppColors.ofSuccess(context),
                ),
              ),
              Container(
                width: 1,
                height: 16,
                color: AppColors.ofBorder(context),
              ),
              Expanded(
                child: _MetricItem(
                  label: 'الشهر:',
                  value: Fmt.moneyWithCurrency(summary.monthAmount),
                  color: AppColors.ofInfo(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricItem extends StatelessWidget {
  const _MetricItem({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: AppColors.ofTextSecondary(context),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط فلاتر الإدارة (المندوب + النطاق الزمني)
class _AdminFiltersBar extends ConsumerWidget {
  const _AdminFiltersBar({
    required this.selectedDistributorId,
    required this.dateRange,
    required this.onDistributorChanged,
    required this.onDateRangeChanged,
  });

  final String? selectedDistributorId;
  final String dateRange;
  final ValueChanged<String?> onDistributorChanged;
  final ValueChanged<String> onDateRangeChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(distributorsProvider);

    return Column(
      children: [
        // اختيار المندوب
        usersAsync.when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
          data: (distributors) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.ofSurface(context),
                borderRadius: AppRadius.borderSm,
                border: Border.all(
                  color: AppColors.ofBorder(context),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.person_outline,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'المندوب:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        value: selectedDistributorId,
                        isExpanded: true,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ofTextPrimary(context),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('جميع المندوبين (الكل)'),
                          ),
                          for (final d in distributors)
                            DropdownMenuItem<String?>(
                              value: d.id,
                              child: Text(d.fullName),
                            ),
                        ],
                        onChanged: onDistributorChanged,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 8),

        // النطاق الزمني
        SizedBox(
          height: 34,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _DateChip(
                label: 'هذا الشهر',
                selected: dateRange == 'month',
                onTap: () => onDateRangeChanged('month'),
              ),
              const SizedBox(width: 6),
              _DateChip(
                label: 'اليوم',
                selected: dateRange == 'today',
                onTap: () => onDateRangeChanged('today'),
              ),
              const SizedBox(width: 6),
              _DateChip(
                label: 'آخر 7 أيام',
                selected: dateRange == 'week',
                onTap: () => onDateRangeChanged('week'),
              ),
              const SizedBox(width: 6),
              _DateChip(
                label: 'الكل',
                selected: dateRange == 'all',
                onTap: () => onDateRangeChanged('all'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.ofPrimarySoft(context)
              : AppColors.ofSurface(context),
          borderRadius: AppRadius.borderSm,
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.ofBorder(context),
            width: selected ? 1.1 : 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected
                ? AppColors.ofPrimaryText(context)
                : AppColors.ofTextSecondary(context),
          ),
        ),
      ),
    );
  }
}

/// شريط فئات المصروفات
class _CategoryChips extends StatelessWidget {
  const _CategoryChips({
    required this.selectedCategory,
    required this.onSelected,
  });

  final String? selectedCategory;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _CatChip(
            icon: Icons.all_inclusive,
            label: 'الكل',
            color: AppColors.ofTextPrimary(context),
            selected: selectedCategory == null || selectedCategory == 'all',
            onTap: () => onSelected(null),
          ),
          for (final cat in ExpenseCategory.values) ...[
            const SizedBox(width: 6),
            _CatChip(
              icon: cat.icon,
              label: cat.label,
              color: cat.color,
              selected: selectedCategory == cat.db,
              onTap: () => onSelected(cat.db),
            ),
          ],
        ],
      ),
    );
  }
}

class _CatChip extends StatelessWidget {
  const _CatChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: AppRadius.borderSm,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.10)
              : AppColors.ofSurface(context),
          borderRadius: AppRadius.borderSm,
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.55)
                : AppColors.ofBorder(context),
            width: selected ? 1.1 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? color : AppColors.ofMuted(context),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? color : AppColors.ofTextSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerifyFilterChips extends StatelessWidget {
  const _VerifyFilterChips({
    required this.value,
    required this.unverifiedCount,
    required this.onChanged,
  });

  final String value;
  final int unverifiedCount;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _DateChip(
            label: 'الكل',
            selected: value == 'all',
            onTap: () => onChanged('all'),
          ),
          const SizedBox(width: 6),
          _DateChip(
            label: unverifiedCount > 0
                ? 'بانتظار التوثيق ($unverifiedCount)'
                : 'بانتظار التوثيق',
            selected: value == 'unverified',
            onTap: () => onChanged('unverified'),
          ),
          const SizedBox(width: 6),
          _DateChip(
            label: 'موثّقة',
            selected: value == 'verified',
            onTap: () => onChanged('verified'),
          ),
        ],
      ),
    );
  }
}

/// بطاقة عنصر المصروف في القائمة
class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({
    required this.expense,
    required this.isAdmin,
    required this.currentUserId,
    required this.onVerify,
    required this.onDelete,
  });

  final Expense expense;
  final bool isAdmin;
  final String? currentUserId;
  final VoidCallback onVerify;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cat = expense.category;
    final canDelete =
        isAdmin ||
        (!expense.isVerified &&
            expense.distributorId == currentUserId &&
            _isSameDay(expense.expenseDate, DateTime.now()));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // أيقونة الفئة
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: cat.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: cat.color.withValues(alpha: 0.28),
                width: 0.8,
              ),
            ),
            child: Icon(cat.icon, color: cat.color, size: 20),
          ),
          const SizedBox(width: 12),

          // تفاصيل المصروف
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        expense.title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                    ),
                    Text(
                      Fmt.moneyWithCurrency(expense.amount),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofDanger(context),
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // الشارات والبيانات
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // شارة الفئة
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: cat.color.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        cat.label,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: cat.color,
                        ),
                      ),
                    ),

                    // اسم المندوب (للإدارة)
                    if (isAdmin && expense.distributorName != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ofTextPrimary(
                            context,
                          ).withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.person_outline,
                              size: 10,
                              color: AppColors.ofMuted(context),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              expense.distributorName!,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // لوحة السيارة إن وُجدت
                    if (expense.vehiclePlate != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ofInfo(
                            context,
                          ).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.directions_car_outlined,
                              size: 10,
                              color: AppColors.ofInfo(context),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              expense.vehiclePlate!,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ofInfo(context),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // التاريخ والوقت
                    Text(
                      Fmt.date(expense.expenseDate),
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.ofMuted(context),
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    // شارة حالة التوثيق
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: expense.isVerified
                            ? AppColors.ofSuccess(
                                context,
                              ).withValues(alpha: 0.12)
                            : AppColors.ofWarning(
                                context,
                              ).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: expense.isVerified
                              ? AppColors.ofSuccess(
                                  context,
                                ).withValues(alpha: 0.30)
                              : AppColors.ofWarning(
                                  context,
                                ).withValues(alpha: 0.35),
                          width: 0.7,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            expense.isVerified
                                ? Icons.verified_outlined
                                : Icons.pending_outlined,
                            size: 10,
                            color: expense.isVerified
                                ? AppColors.ofSuccess(context)
                                : AppColors.ofWarning(context),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            expense.isVerified ? 'موثّق' : 'بانتظار التوثيق',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: expense.isVerified
                                  ? AppColors.ofSuccess(context)
                                  : AppColors.ofWarning(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // ملاحظات إن وجدت
                if (expense.notes != null &&
                    expense.notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    expense.notes!.trim(),
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.ofMuted(context).withValues(alpha: 0.9),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],

                // تفاصيل التوثيق إن كان موثّقاً
                if (expense.isVerified &&
                    ((expense.verifiedByName ?? '').isNotEmpty ||
                        (expense.verifyNote ?? '').trim().isNotEmpty)) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if ((expense.verifiedByName ?? '').isNotEmpty)
                        'وثّقه: ${expense.verifiedByName}',
                      if (expense.verifiedAt != null)
                        Fmt.dateTime(expense.verifiedAt),
                      if ((expense.verifyNote ?? '').trim().isNotEmpty)
                        expense.verifyNote!.trim(),
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.ofSuccess(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],

                // زر التوثيق للإدارة للمصروفات غير الموثقة
                if (isAdmin && !expense.isVerified) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 30,
                    child: OutlinedButton.icon(
                      onPressed: onVerify,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.ofSuccess(context),
                        side: BorderSide(
                          color: AppColors.ofSuccess(
                            context,
                          ).withValues(alpha: 0.30),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: Icon(Icons.verified_outlined, size: 15),
                      label: const Text('تم توثيق المصروف'),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // زر الحذف إن وُجدت الصلاحية
          if (canDelete) ...[
            const SizedBox(width: 6),
            IconButton(
              icon: Icon(
                Icons.delete_outline,
                size: 18,
                color: AppColors.ofMuted(context),
              ),
              tooltip: 'حذف',
              visualDensity: VisualDensity.compact,
              onPressed: onDelete,
            ),
          ],
        ],
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// نافذة سفلية منبثقة لتسجيل مصروف جديد
class _AddExpenseSheet extends ConsumerStatefulWidget {
  const _AddExpenseSheet();

  @override
  ConsumerState<_AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends ConsumerState<_AddExpenseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController(text: 'وقود / بنزين');
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  ExpenseCategory _category = ExpenseCategory.fuel;
  DateTime _expenseDate = DateTime.now();
  String? _selectedDistributorId;
  bool _busy = false;

  static const _quickAmounts = [5000, 10000, 25000, 50000, 100000];

  static const _quickSuggestions = [
    'وقود / بنزين',
    'غسيل سيارة',
    'تبديل زيت وصيانة',
    'طعام ووجبة توزيع',
    'مواقف ورسوم طريق',
    'إصلاح إطار (بنشر)',
  ];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(currentProfileProvider)?.isAdmin ?? false;
    final distributorsAsync = isAdmin ? ref.watch(distributorsProvider) : null;
    final ctxAsync = ref.watch(myContextProvider);
    final vehicle = ctxAsync.valueOrNull?.vehicle;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        MediaQuery.of(context).viewInsets.bottom + 18,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // العنوان
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.add_card_rounded,
                      color: AppColors.primary,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'تسجيل مصروف جديد',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // اختيار المندوب (إجباري للإدارة)
              if (isAdmin) ...[
                distributorsAsync!.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text(
                    'تعذر تحميل المندوبين: ${describeError(e)}',
                    style: const TextStyle(color: AppColors.danger, fontSize: 12),
                  ),
                  data: (distributors) => DropdownButtonFormField<String>(
                    initialValue: _selectedDistributorId,
                    decoration: const InputDecoration(
                      labelText: 'المندوب *',
                      hintText: 'اختر المندوب بشكل إجباري',
                      prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                    ),
                    items: [
                      for (final d in distributors)
                        DropdownMenuItem(
                          value: d.id,
                          child: Text(d.displayName),
                        ),
                    ],
                    onChanged: (v) =>
                        setState(() => _selectedDistributorId = v),
                    validator: (val) {
                      if (val == null || val.isEmpty) {
                        return 'يجب تحديد المندوب لتسجيل المصروف';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // اختيار الفئة
              Text(
                'فئة المصروف',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ofTextPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final cat in ExpenseCategory.values) ...[
                      ChoiceChip(
                        avatar: Icon(cat.icon, size: 16, color: cat.color),
                        label: Text(cat.label),
                        selected: _category == cat,
                        selectedColor: cat.color.withValues(alpha: 0.10),
                        side: BorderSide(
                          color: _category == cat
                              ? cat.color.withValues(alpha: 0.55)
                              : AppColors.ofBorder(context),
                          width: _category == cat ? 1.1 : 0.9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.borderSm,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _category == cat
                              ? cat.color
                              : AppColors.ofTextPrimary(context),
                        ),
                        onSelected: (selected) {
                          if (selected) {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _category = cat;
                              if (_titleCtrl.text.isEmpty ||
                                  _quickSuggestions.contains(_titleCtrl.text)) {
                                _titleCtrl.text = cat.label;
                              }
                            });
                          }
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // مقترحات سريعة للبيان
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final s in _quickSuggestions) ...[
                      ActionChip(
                        label: Text(s),
                        labelStyle: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.ofTextPrimary(context),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setState(() => _titleCtrl.text = s);
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // حقل البيان
              TextFormField(
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: 'بيان المصروف *',
                  hintText: 'مثال: بنزين 30 لتر / صيانة إطار',
                  prefixIcon: Icon(Icons.edit_note_outlined, size: 20),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'يرجى كتابة بيان المصروف';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // حقل المبلغ
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
                decoration: InputDecoration(
                  labelText: 'المبلغ (${AppEnv.currency}) *',
                  hintText: '0',
                  prefixIcon: Icon(Icons.payments_outlined, size: 20),
                  suffixText: AppEnv.currency,
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'يرجى كتابة المبلغ';
                  }
                  final parsed = double.tryParse(val.replaceAll(',', ''));
                  if (parsed == null || parsed <= 0) {
                    return 'يرجى إدخال مبلغ صحيح أكبر من صفر';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),

              // أزرار المبالغ السريعة
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final q in _quickAmounts)
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        final cur =
                            double.tryParse(
                              _amountCtrl.text.replaceAll(',', ''),
                            ) ??
                            0;
                        _amountCtrl.text = (cur + q).toInt().toString();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                            width: 0.7,
                          ),
                        ),
                        child: Text(
                          '+${Fmt.qty(q)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ofPrimaryText(context),
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // التاريخ + ربط السيارة
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text(
                        Fmt.date(_expenseDate),
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _expenseDate,
                          firstDate: DateTime.now().subtract(
                            const Duration(days: 30),
                          ),
                          lastDate: DateTime.now().add(const Duration(days: 1)),
                        );
                        if (picked != null) {
                          setState(() => _expenseDate = picked);
                        }
                      },
                    ),
                  ),
                  if (vehicle != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.ofInfo(
                          context,
                        ).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.ofInfo(
                            context,
                          ).withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.directions_car_outlined,
                            size: 15,
                            color: AppColors.ofInfo(context),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            vehicle.plateNumber,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ofInfo(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),

              // ملاحظات اختيارية
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'ملاحظات إضافية (اختياري)',
                  hintText: 'أي تفاصيل أخرى حول المصروف...',
                  prefixIcon: Icon(Icons.notes_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 18),

              // زر الحفظ
              FilledButton.icon(
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : Icon(Icons.check_circle_outline),
                label: Text(_busy ? 'جاري الحفظ...' : 'تأكيد وحفظ المصروف'),
                onPressed: _busy
                    ? null
                    : () => _submit(
                          vehicle?.id,
                          ctxAsync.valueOrNull?.route?.id,
                          isAdmin: isAdmin,
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit(
    String? vehicleId,
    String? routeId, {
    required bool isAdmin,
  }) async {
    if (!_formKey.currentState!.validate()) return;
    if (isAdmin &&
        (_selectedDistributorId == null || _selectedDistributorId!.isEmpty)) {
      AppFeedback.info(context, 'يجب تحديد المندوب أولاً');
      return;
    }

    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', ''));
    if (amount == null || amount <= 0) return;

    setState(() => _busy = true);
    HapticFeedback.mediumImpact();

    try {
      await ref
          .read(expenseRepositoryProvider)
          .createExpense(
            title: _titleCtrl.text.trim(),
            amount: amount,
            category: _category,
            distributorId: isAdmin ? _selectedDistributorId : null,
            notes: _notesCtrl.text.trim().isEmpty
                ? null
                : _notesCtrl.text.trim(),
            vehicleId: isAdmin ? null : vehicleId,
            routeId: isAdmin ? null : routeId,
            expenseDate: _expenseDate,
          );

      if (mounted) {
        AppFeedback.success(context, 'تم تسجيل المصروف بنجاح');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.fromError(context, e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
