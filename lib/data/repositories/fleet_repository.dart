import 'package:supabase_flutter/supabase_flutter.dart';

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
}
