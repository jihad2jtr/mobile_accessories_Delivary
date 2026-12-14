import '../../core/constants/enums.dart';
import '../../core/utils/formatters.dart';

/// سيارة توزيع
class Vehicle {
  const Vehicle({
    required this.id,
    required this.name,
    required this.plateNumber,
    required this.isActive,
    this.model,
    this.capacityNote,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String plateNumber;
  final String? model;
  final String? capacityNote;
  final bool isActive;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory Vehicle.fromJson(Map<String, dynamic> json) => Vehicle(
        id: json['id'] as String,
        name: (json['name'] as String?) ?? '-',
        plateNumber: (json['plate_number'] as String?) ?? '-',
        model: json['model'] as String?,
        capacityNote: json['capacity_note'] as String?,
        isActive: (json['is_active'] as bool?) ?? true,
        notes: json['notes'] as String?,
        createdAt: Fmt.parse(json['created_at']),
        updatedAt: Fmt.parse(json['updated_at']),
      );

  Map<String, dynamic> toInsert() => {
        'name': name,
        'plate_number': plateNumber,
        'model': (model?.trim().isEmpty ?? true) ? null : model!.trim(),
        'capacity_note':
            (capacityNote?.trim().isEmpty ?? true) ? null : capacityNote!.trim(),
        'is_active': isActive,
        'notes': notes,
      };
}

/// إسناد سيارة إلى مندوب
class VehicleAssignment {
  const VehicleAssignment({
    required this.id,
    required this.vehicleId,
    required this.distributorId,
    required this.status,
    this.assignedAt,
    this.unassignedAt,
    this.notes,
    this.createdAt,
    this.vehicleName,
    this.vehiclePlate,
    this.distributorName,
  });

  final String id;
  final String vehicleId;
  final String distributorId;
  final AssignmentStatus status;
  final DateTime? assignedAt;
  final DateTime? unassignedAt;
  final String? notes;
  final DateTime? createdAt;

  // حقول مُدمَجة من الاستعلامات المرتبطة (اختيارية)
  final String? vehicleName;
  final String? vehiclePlate;
  final String? distributorName;

  bool get isActive => status == AssignmentStatus.active;

  factory VehicleAssignment.fromJson(Map<String, dynamic> json) {
    final v = json['vehicles'];
    final p = json['profiles'];
    final vehicleMap =
        v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    final profileMap =
        p is Map ? Map<String, dynamic>.from(p) : <String, dynamic>{};
    return VehicleAssignment(
      id: json['id'] as String,
      vehicleId: json['vehicle_id'] as String,
      distributorId: json['distributor_id'] as String,
      status: AssignmentStatus.fromDb(json['status'] as String?),
      assignedAt: Fmt.parse(json['assigned_at']),
      unassignedAt: Fmt.parse(json['unassigned_at']),
      notes: json['notes'] as String?,
      createdAt: Fmt.parse(json['created_at']),
      vehicleName: vehicleMap['name'] as String?,
      vehiclePlate: vehicleMap['plate_number'] as String?,
      distributorName: profileMap['full_name'] as String?,
    );
  }
}

/// رحلة توزيع
class DistributionRoute {
  const DistributionRoute({
    required this.id,
    required this.vehicleId,
    required this.distributorId,
    required this.status,
    this.name,
    this.assignmentId,
    this.startedAt,
    this.endedAt,
    this.startOdometer,
    this.endOdometer,
    this.distanceKm,
    this.invoicesCount = 0,
    this.totalSales = 0,
    this.totalCollected = 0,
    this.totalExpenses = 0,
    this.notes,
    this.createdAt,
    this.vehicleName,
    this.vehiclePlate,
    this.distributorName,
  });

  final String id;
  final String? name;
  final String vehicleId;
  final String distributorId;
  final String? assignmentId;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final RouteStatus status;
  final int? startOdometer;
  final int? endOdometer;
  final int? distanceKm;
  final int invoicesCount;
  final double totalSales;
  final double totalCollected;
  final double totalExpenses;
  final String? notes;

  int? get calculatedDistanceKm =>
      distanceKm ??
      ((endOdometer != null &&
              startOdometer != null &&
              endOdometer! >= startOdometer!)
          ? (endOdometer! - startOdometer!)
          : null);
  final DateTime? createdAt;

  final String? vehicleName;
  final String? vehiclePlate;
  final String? distributorName;

  bool get isOpen => status.isOpen;

  String get displayName =>
      (name != null && name!.trim().isNotEmpty) ? name! : 'رحلة';

  Duration? get elapsed {
    if (startedAt == null) return null;
    return (endedAt ?? DateTime.now()).difference(startedAt!);
  }

  factory DistributionRoute.fromJson(Map<String, dynamic> json) {
    final v = json['vehicles'];
    final p = json['profiles'];
    final vehicleMap =
        v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    final profileMap =
        p is Map ? Map<String, dynamic>.from(p) : <String, dynamic>{};
    return DistributionRoute(
      id: json['id'] as String,
      name: json['name'] as String?,
      vehicleId: json['vehicle_id'] as String,
      distributorId: json['distributor_id'] as String,
      assignmentId: json['assignment_id'] as String?,
      startedAt: Fmt.parse(json['started_at']),
      endedAt: Fmt.parse(json['ended_at']),
      status: RouteStatus.fromDb(json['status'] as String?),
      startOdometer: Fmt.toInt(json['start_odometer']),
      endOdometer: Fmt.toInt(json['end_odometer']),
      distanceKm: Fmt.toInt(json['distance_km']),
      invoicesCount: Fmt.toInt(json['invoices_count']) ?? 0,
      totalSales: Fmt.toDouble(json['total_sales']) ?? 0,
      totalCollected: Fmt.toDouble(json['total_collected']) ?? 0,
      totalExpenses: Fmt.toDouble(json['total_expenses']) ?? 0,
      notes: json['notes'] as String?,
      createdAt: Fmt.parse(json['created_at']),
      vehicleName: vehicleMap['name'] as String?,
      vehiclePlate: vehicleMap['plate_number'] as String?,
      distributorName: profileMap['full_name'] as String?,
    );
  }
}

/// آخر موقع معروف لسيارة (لحظي)
class VehicleLiveLocation {
  const VehicleLiveLocation({
    required this.vehicleId,
    required this.latitude,
    required this.longitude,
    this.routeId,
    this.distributorId,
    this.accuracy,
    this.speed,
    this.heading,
    this.updatedAt,
    this.vehicleName,
    this.vehiclePlate,
    this.distributorName,
  });

  final String vehicleId;
  final String? routeId;
  final String? distributorId;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? speed;
  final double? heading;
  final DateTime? updatedAt;

  final String? vehicleName;
  final String? vehiclePlate;
  final String? distributorName;

  /// يعتبر المندوب/السيارة نشطاً إذا كان لديه رحلة مفتوحة أو تم تحديث موقعه خلال آخر 10 دقائق.
  bool get isActive {
    if (routeId != null && routeId!.isNotEmpty) return true;
    final t = updatedAt;
    if (t == null) return false;
    return DateTime.now().difference(t).inMinutes.abs() <= 10;
  }

  factory VehicleLiveLocation.fromJson(Map<String, dynamic> json) {
    final v = json['vehicles'];
    final p = json['profiles'];
    final vehicleMap =
        v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    final profileMap =
        p is Map ? Map<String, dynamic>.from(p) : <String, dynamic>{};
    return VehicleLiveLocation(
      vehicleId: json['vehicle_id'] as String,
      routeId: json['route_id'] as String?,
      distributorId: json['distributor_id'] as String?,
      latitude: Fmt.toDouble(json['latitude']) ?? 0,
      longitude: Fmt.toDouble(json['longitude']) ?? 0,
      accuracy: Fmt.toDouble(json['accuracy']),
      speed: Fmt.toDouble(json['speed']),
      heading: Fmt.toDouble(json['heading']),
      updatedAt: Fmt.parse(json['updated_at']),
      vehicleName: vehicleMap['name'] as String?,
      vehiclePlate: vehicleMap['plate_number'] as String?,
      distributorName: profileMap['full_name'] as String?,
    );
  }
}

/// نقطة مسار
class RouteLocationPoint {
  const RouteLocationPoint({
    required this.id,
    required this.routeId,
    required this.vehicleId,
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.speed,
    this.heading,
    this.recordedAt,
  });

  final int id;
  final String routeId;
  final String vehicleId;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? speed;
  final double? heading;
  final DateTime? recordedAt;

  factory RouteLocationPoint.fromJson(Map<String, dynamic> json) =>
      RouteLocationPoint(
        id: Fmt.toInt(json['id']) ?? 0,
        routeId: json['route_id'] as String,
        vehicleId: json['vehicle_id'] as String,
        latitude: Fmt.toDouble(json['latitude']) ?? 0,
        longitude: Fmt.toDouble(json['longitude']) ?? 0,
        accuracy: Fmt.toDouble(json['accuracy']),
        speed: Fmt.toDouble(json['speed']),
        heading: Fmt.toDouble(json['heading']),
        recordedAt: Fmt.parse(json['recorded_at']),
      );
}

/// خط التوزيع (مثل: الخط الشرقي)
class DistributionLine {
  const DistributionLine({
    required this.id,
    required this.name,
    required this.isActive,
    this.description,
    this.vehicleId,
    this.activatedAt,
    this.vehicleName,
    this.vehiclePlate,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String? description;
  final String? vehicleId;
  final bool isActive;
  final DateTime? activatedAt;
  final String? vehicleName;
  final String? vehiclePlate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasVehicle => vehicleId != null;

  factory DistributionLine.fromJson(Map<String, dynamic> json) {
    final v = json['vehicles'];
    final vehicleMap =
        v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    return DistributionLine(
      id: json['id'] as String,
      name: (json['name'] as String?) ?? '-',
      description: json['description'] as String?,
      vehicleId: json['vehicle_id'] as String?,
      isActive: (json['is_active'] as bool?) ?? false,
      activatedAt: Fmt.parse(json['activated_at']),
      vehicleName: vehicleMap['name'] as String?,
      vehiclePlate: vehicleMap['plate_number'] as String?,
      createdAt: Fmt.parse(json['created_at']),
      updatedAt: Fmt.parse(json['updated_at']),
    );
  }
}
