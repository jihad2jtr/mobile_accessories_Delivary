import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/app_error.dart';
import '../models/fleet_models.dart';

/// السيارات + الإسنادات + الرحلات + التتبع.
class FleetRepository {
  FleetRepository(this._client);

  final SupabaseClient _client;

  static const String _assignmentSelect =
      '*, vehicles(name, plate_number), '
      'profiles!vehicle_assignments_distributor_id_fkey(full_name)';

  static const String _routeSelect =
      '*, vehicles(name, plate_number), '
      'profiles!routes_distributor_id_fkey(full_name)';

  // ==========================================================
  //  السيارات
  // ==========================================================
  Future<List<Vehicle>> listVehicles({bool onlyActive = false}) async {
    var query = _client.from('vehicles').select();
    if (onlyActive) query = query.eq('is_active', true);
    final rows = await query.order('name');
    return rows.map((e) => Vehicle.fromJson(e)).toList();
  }

  Future<Vehicle> createVehicle(Vehicle vehicle, String ownerId) async {
    final row = await _client
        .from('vehicles')
        .insert({...vehicle.toInsert(), 'created_by': ownerId})
        .select()
        .single();
    return Vehicle.fromJson(row);
  }

  Future<Vehicle> updateVehicle(String id, Map<String, dynamic> updates) async {
    final row =
        await _client.from('vehicles').update(updates).eq('id', id).select().single();
    return Vehicle.fromJson(row);
  }

  Future<void> deleteVehicle(String id) async {
    try {
      await _client.rpc('delete_vehicle', params: {'p_vehicle_id': id});
      return;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' ||
          e.message.contains('delete_vehicle') ||
          e.message.contains('function') ||
          e.code == '42883') {
        // فحص وجود بضاعة في مخزون السيارة
        final stock = await _client
            .from('vehicle_stock')
            .select('quantity')
            .eq('vehicle_id', id)
            .gt('quantity', 0)
            .limit(1);
        if (stock.isNotEmpty) {
          throw AppException(
              'لا يمكن حذف السيارة لوجود بضاعة في مخزونها. يرجى تفريغ أو تصفير المخزون أولاً.');
        }

        // فحص وجود رحلات مفتوحة
        final openRoutes = await _client
            .from('routes')
            .select('id')
            .eq('vehicle_id', id)
            .eq('status', 'open')
            .limit(1);
        if (openRoutes.isNotEmpty) {
          throw AppException(
              'لا يمكن حذف السيارة لوجود رحلة توزيع جارية مفتوحة حالياً.');
        }

        // حذف قيود المخزون الصفرية إن وجدت
        await _client.from('vehicle_stock').delete().eq('vehicle_id', id);
        await _client.from('vehicles').delete().eq('id', id);
        return;
      }
      rethrow;
    }
  }

  // ==========================================================
  //  الإسنادات
  // ==========================================================
  Future<List<VehicleAssignment>> listAssignments({
    bool? onlyActive,
    String? distributorId,
    int limit = 200,
  }) async {
    var query = _client.from('vehicle_assignments').select(_assignmentSelect);
    if (onlyActive == true) query = query.eq('status', 'active');
    if (onlyActive == false) query = query.eq('status', 'ended');
    if (distributorId != null) query = query.eq('distributor_id', distributorId);
    final rows =
        await query.order('assigned_at', ascending: false).limit(limit);
    return rows.map((e) => VehicleAssignment.fromJson(e)).toList();
  }

  Future<String> assignVehicle({
    required String vehicleId,
    required String distributorId,
    String? notes,
  }) async {
    final res = await _client.rpc('admin_assign_vehicle', params: {
      'p_vehicle_id': vehicleId,
      'p_distributor_id': distributorId,
      'p_notes': notes,
    });
    return res.toString();
  }

  Future<void> endAssignment(String assignmentId, {String? notes}) async {
    await _client.rpc('admin_end_assignment', params: {
      'p_assignment_id': assignmentId,
      'p_notes': notes,
    });
  }

  // ==========================================================
  //  الرحلات
  // ==========================================================
  Future<List<DistributionRoute>> listRoutes({
    bool? onlyOpen,
    String? distributorId,
    String? vehicleId,
    int limit = 200,
  }) async {
    var query = _client.from('routes').select(_routeSelect);
    if (onlyOpen == true) query = query.eq('status', 'open');
    if (onlyOpen == false) query = query.eq('status', 'closed');
    if (distributorId != null) query = query.eq('distributor_id', distributorId);
    if (vehicleId != null) query = query.eq('vehicle_id', vehicleId);
    final rows = await query.order('started_at', ascending: false).limit(limit);
    return rows.map((e) => DistributionRoute.fromJson(e)).toList();
  }

  Future<String> openRoute({
    required String vehicleId,
    String? name,
    int? startOdometer,
    String? notes,
  }) async {
    final res = await _client.rpc('admin_open_route', params: {
      'p_vehicle_id': vehicleId,
      'p_name': name,
      'p_start_odometer': startOdometer,
      'p_notes': notes,
    });
    return res.toString();
  }

  Future<void> closeRoute({
    required String routeId,
    int? endOdometer,
    String? notes,
  }) async {
    await _client.rpc('admin_close_route', params: {
      'p_route_id': routeId,
      'p_end_odometer': endOdometer,
      'p_notes': notes,
    });
  }

  /// بدء رحلة جديدة للمندوب الحالي على سيارته المُسندة
  Future<String> startMyRoute({
    int? startOdometer,
    String? notes,
  }) async {
    final res = await _client.rpc('distributor_start_route', params: {
      'p_start_odometer': startOdometer,
      'p_notes': notes,
    });
    return res.toString();
  }

  /// إنهاء الرحلة المفتوحة الحالية للمندوب
  Future<void> endMyRoute({
    int? endOdometer,
    String? notes,
  }) async {
    await _client.rpc('distributor_end_route', params: {
      'p_end_odometer': endOdometer,
      'p_notes': notes,
    });
  }

  // ==========================================================
  //  التتبع
  // ==========================================================
  Future<List<VehicleLiveLocation>> listLiveLocations() async {
    final rows = await _client.from('vehicle_live_locations').select(
          '*, vehicles(name, plate_number), '
          'profiles!vehicle_live_locations_distributor_id_fkey(full_name)',
        );
    return rows.map((e) => VehicleLiveLocation.fromJson(e)).toList();
  }

  Future<List<RouteLocationPoint>> listRoutePoints(
    String routeId, {
    int limit = 500,
  }) async {
    final rows = await _client
        .from('route_location_points')
        .select()
        .eq('route_id', routeId)
        .order('recorded_at')
        .limit(limit);
    return rows.map((e) => RouteLocationPoint.fromJson(e)).toList();
  }

  /// إرسال نقطة موقع (RPC) — يحدّث المسار والموقع اللحظي معاً.
  Future<void> pushLocationPoint({
    required String routeId,
    required double latitude,
    required double longitude,
    double? accuracy,
    double? speed,
    double? heading,
  }) async {
    await _client.rpc('push_location_point', params: {
      'p_route_id': routeId,
      'p_latitude': latitude,
      'p_longitude': longitude,
      'p_accuracy': accuracy,
      'p_speed': speed,
      'p_heading': heading,
    });
  }

  /// فحص اقتراب الموزع من المحلات ضمن 5 كم وإرسال إشعار للعملاء القريبين.
  Future<int> checkNearbyShops({
    required String routeId,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final res = await _client.rpc('distributor_check_nearby_shops', params: {
        'p_route_id': routeId,
        'p_lat': latitude,
        'p_lng': longitude,
      });
      return (res as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  // ==========================================================
  //  خطوط التوزيع (مثل: الخط الشرقي)
  // ==========================================================
  static const String _lineSelect = '*, vehicles(name, plate_number)';

  Future<List<DistributionLine>> listLines() async {
    final rows = await _client
        .from('distribution_lines')
        .select(_lineSelect)
        .order('name');
    return rows.map((e) => DistributionLine.fromJson(e)).toList();
  }

  Future<DistributionLine> createLine({
    required String name,
    String? description,
    String? vehicleId,
    required String createdBy,
  }) async {
    final row = await _client
        .from('distribution_lines')
        .insert({
          'name': name.trim(),
          'description':
              (description?.trim().isEmpty ?? true) ? null : description!.trim(),
          'vehicle_id': vehicleId,
          'created_by': createdBy,
        })
        .select(_lineSelect)
        .single();
    return DistributionLine.fromJson(row);
  }

  Future<DistributionLine> updateLine(
    String id,
    Map<String, dynamic> updates,
  ) async {
    final row = await _client
        .from('distribution_lines')
        .update(updates)
        .eq('id', id)
        .select(_lineSelect)
        .single();
    return DistributionLine.fromJson(row);
  }

  Future<void> deleteLine(String id) async {
    await _client.from('distribution_lines').delete().eq('id', id);
  }

  Future<DistributionLine> activateLine(String lineId, bool isActive) async {
    final row = await _client.rpc('admin_activate_line', params: {
      'p_line_id': lineId,
      'p_is_active': isActive,
    });
    final line = DistributionLine.fromJson(Map<String, dynamic>.from(row as Map));

    if (isActive) {
      try {
        final customers = await _client
            .from('profiles')
            .select('id, shops!inner(line_id)')
            .eq('role', 'customer')
            .eq('is_active', true)
            .eq('shops.line_id', lineId);

        for (final c in customers) {
          final custId = c['id'] as String?;
          if (custId == null || custId.isEmpty) continue;
          try {
            await _client.functions.invoke(
              'send-push-notification',
              body: {
                'record': {
                  'target_role': 'customer',
                  'recipient_id': custId,
                  'type': 'line_activated',
                  'title': 'توجد رحلة باتجاهكم اليوم',
                  'body':
                      'الخط «${line.name}» نشط الآن، يمكنكم تصفح مخزون السيارة وطلب الفاتورة.',
                  'data': {'line_id': lineId},
                },
              },
            );
          } catch (_) {}
        }
      } catch (_) {}
    }

    return line;
  }

  Future<DistributionLine> assignVehicleToLine(
    String lineId,
    String? vehicleId,
  ) async {
    final row = await _client.rpc('admin_assign_vehicle_to_line', params: {
      'p_line_id': lineId,
      'p_vehicle_id': vehicleId,
    });
    return DistributionLine.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<void> setLineShops(String lineId, List<String> shopIds) async {
    await _client.rpc('admin_set_line_shops', params: {
      'p_line_id': lineId,
      'p_shop_ids': shopIds,
    });
  }
}
