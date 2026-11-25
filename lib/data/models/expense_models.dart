import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// فئات المصروفات الخاصة بالمندوبين وسيارات التوزيع
enum ExpenseCategory {
  fuel('fuel', 'وقود وبنزين', Icons.local_gas_station_rounded, AppColors.warning),
  maintenance('maintenance', 'صيانة وتصليح', Icons.build_circle_rounded, AppColors.danger),
  food('food', 'طعام ووجبات', Icons.restaurant_rounded, AppColors.success),
  wash('wash', 'غسيل ومواقف', Icons.local_car_wash_rounded, AppColors.info),
  other('other', 'نثريات وأخرى', Icons.receipt_long_rounded, AppColors.accent);

  const ExpenseCategory(this.db, this.label, this.icon, this.color);

  final String db;
  final String label;
  final IconData icon;
  final Color color;

  static ExpenseCategory fromDb(String? db) {
    return ExpenseCategory.values.firstWhere(
      (e) => e.db == db,
      orElse: () => ExpenseCategory.other,
    );
  }
}

/// نموذج قيد المصروف
class Expense {
  const Expense({
    required this.id,
    required this.distributorId,
    this.distributorName,
    this.vehicleId,
    this.vehiclePlate,
    this.routeId,
    required this.category,
    required this.title,
    required this.amount,
    this.notes,
    required this.expenseDate,
    required this.createdAt,
    this.isVerified = false,
    this.verifiedAt,
    this.verifiedBy,
    this.verifiedByName,
    this.verifyNote,
  });

  final String id;
  final String distributorId;
  final String? distributorName;
  final String? vehicleId;
  final String? vehiclePlate;
  final String? routeId;
  final ExpenseCategory category;
  final String title;
  final double amount;
  final String? notes;
  final DateTime expenseDate;
  final DateTime createdAt;
  final bool isVerified;
  final DateTime? verifiedAt;
  final String? verifiedBy;
  final String? verifiedByName;
  final String? verifyNote;

  factory Expense.fromJson(Map<String, dynamic> json) {
    final distObj = json['profiles'];
    final verifiedByObj = json['verified_by_profile'];
    final vehObj = json['vehicles'];

    return Expense(
      id: json['id'] as String,
      distributorId: json['distributor_id'] as String,
      distributorName: distObj is Map ? distObj['full_name'] as String? : null,
      vehicleId: json['vehicle_id'] as String?,
      vehiclePlate: vehObj is Map ? vehObj['plate_number'] as String? : null,
      routeId: json['route_id'] as String?,
      category: ExpenseCategory.fromDb(json['category'] as String?),
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? (json['title'] as String).trim()
          : 'مصروف',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      notes: json['notes'] as String?,
      expenseDate: json['expense_date'] != null
          ? DateTime.tryParse(json['expense_date'] as String) ?? DateTime.now()
          : DateTime.now(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      isVerified: (json['is_verified'] as bool?) ?? false,
      verifiedAt: json['verified_at'] != null
          ? DateTime.tryParse(json['verified_at'] as String)?.toLocal()
          : null,
      verifiedBy: json['verified_by'] as String?,
      verifiedByName: verifiedByObj is Map
          ? verifiedByObj['full_name'] as String?
          : null,
      verifyNote: json['verify_note'] as String?,
    );
  }

  Map<String, dynamic> toInsert() {
    final map = <String, dynamic>{
      'distributor_id': distributorId,
      'category': category.db,
      'title': title,
      'amount': amount,
      'expense_date':
          '${expenseDate.year.toString().padLeft(4, '0')}-${expenseDate.month.toString().padLeft(2, '0')}-${expenseDate.day.toString().padLeft(2, '0')}',
    };
    if (vehicleId != null) map['vehicle_id'] = vehicleId;
    if (routeId != null) map['route_id'] = routeId;
    if (notes != null && notes!.trim().isNotEmpty) {
      map['notes'] = notes!.trim();
    }
    return map;
  }
}

/// ملخص إحصائي للمصروفات
class ExpenseSummary {
  const ExpenseSummary({
    required this.totalAmount,
    required this.todayAmount,
    required this.monthAmount,
    required this.count,
    required this.byCategory,
    this.unverifiedCount = 0,
  });

  final double totalAmount;
  final double todayAmount;
  final double monthAmount;
  final int count;
  final Map<ExpenseCategory, double> byCategory;
  final int unverifiedCount;

  factory ExpenseSummary.fromList(List<Expense> list) {
    final now = DateTime.now();
    double total = 0;
    double today = 0;
    double month = 0;
    int unverified = 0;
    final Map<ExpenseCategory, double> catMap = {};

    for (final e in list) {
      total += e.amount;
      if (!e.isVerified) unverified++;
      if (e.expenseDate.year == now.year &&
          e.expenseDate.month == now.month &&
          e.expenseDate.day == now.day) {
        today += e.amount;
      }
      if (e.expenseDate.year == now.year && e.expenseDate.month == now.month) {
        month += e.amount;
      }
      catMap[e.category] = (catMap[e.category] ?? 0) + e.amount;
    }

    return ExpenseSummary(
      totalAmount: total,
      todayAmount: today,
      monthAmount: month,
      count: list.length,
      byCategory: catMap,
      unverifiedCount: unverified,
    );
  }

  static const empty = ExpenseSummary(
    totalAmount: 0,
    todayAmount: 0,
    monthAmount: 0,
    count: 0,
    byCategory: {},
  );
}
