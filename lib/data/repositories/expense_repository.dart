import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/expense_models.dart';

/// مستودع بيانات المصروفات (سحب، إضافة، حذف، وإحصائيات)
class ExpenseRepository {
  ExpenseRepository(this._client);

  final SupabaseClient _client;

  static const String _selectQuery =
      '*, profiles:distributor_id(full_name), verified_by_profile:verified_by(full_name), vehicles:vehicle_id(plate_number)';

  /// قائمة المصروفات مع فلاتر اختيارية
  Future<List<Expense>> listExpenses({
    String? distributorId,
    String? category,
    DateTime? fromDate,
    DateTime? toDate,
    int limit = 250,
  }) async {
    var query = _client.from('expenses').select(_selectQuery);

    if (distributorId != null && distributorId.isNotEmpty) {
      query = query.eq('distributor_id', distributorId);
    }
    if (category != null && category.isNotEmpty && category != 'all') {
      query = query.eq('category', category);
    }
    if (fromDate != null) {
      final fromStr =
          '${fromDate.year.toString().padLeft(4, '0')}-${fromDate.month.toString().padLeft(2, '0')}-${fromDate.day.toString().padLeft(2, '0')}';
      query = query.gte('expense_date', fromStr);
    }
    if (toDate != null) {
      final toStr =
          '${toDate.year.toString().padLeft(4, '0')}-${toDate.month.toString().padLeft(2, '0')}-${toDate.day.toString().padLeft(2, '0')}';
      query = query.lte('expense_date', toStr);
    }

    final rows = await query
        .order('expense_date', ascending: false)
        .order('created_at', ascending: false)
        .limit(limit);

    return (rows as List).map((e) => Expense.fromJson(e)).toList();
  }

  /// تسجيل مصروف جديد (عبر RPC لتوليد الإشعار فوراً أو عبر Insert مباشر)
  Future<Expense> createExpense({
    required String title,
    required double amount,
    required ExpenseCategory category,
    String? distributorId,
    String? notes,
    String? vehicleId,
    String? routeId,
    DateTime? expenseDate,
  }) async {
    final date = expenseDate ?? DateTime.now();
    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    try {
      final res = await _client.rpc(
        'create_expense',
        params: {
          'p_title': title.trim(),
          'p_amount': amount,
          'p_category': category.db,
          'p_notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
          'p_vehicle_id': vehicleId,
          'p_route_id': routeId,
          'p_expense_date': dateStr,
          if (distributorId != null) 'p_distributor_id': distributorId,
        },
      );
      if (res is Map<String, dynamic>) {
        return Expense.fromJson(res);
      }
    } catch (_) {
      // إن لم تكن الـ RPC منشأة بعد، نُدرج مباشرة في الجدول كخطة بديلة آمنة
    }

    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw Exception('يجب تسجيل الدخول لتسجيل المصروف');

    final insertData = <String, dynamic>{
      'distributor_id': distributorId ?? uid,
      'title': title.trim(),
      'amount': amount,
      'category': category.db,
      'expense_date': dateStr,
    };
    if (notes != null && notes.trim().isNotEmpty) {
      insertData['notes'] = notes.trim();
    }
    if (vehicleId != null) insertData['vehicle_id'] = vehicleId;
    if (routeId != null) insertData['route_id'] = routeId;

    final row = await _client
        .from('expenses')
        .insert(insertData)
        .select(_selectQuery)
        .single();

    return Expense.fromJson(row);
  }

  /// توثيق مصروف من قبل الإدارة
  Future<void> verifyExpense(String expenseId, {String? note}) async {
    await _client.rpc(
      'admin_verify_expense',
      params: {'p_expense_id': expenseId, 'p_note': note},
    );
  }

  /// حذف قيد مصروف
  Future<void> deleteExpense(String id) async {
    await _client.from('expenses').delete().eq('id', id);
  }
}
