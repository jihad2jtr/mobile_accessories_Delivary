import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/repositories/auth_repository.dart';
import '../data/repositories/catalog_repository.dart';
import '../data/repositories/chat_repository.dart';
import '../data/repositories/expense_repository.dart';
import '../data/repositories/fleet_repository.dart';
import '../data/repositories/sales_repository.dart';
import '../data/services/fcm_service.dart';
import '../data/services/location_service.dart';
import '../data/services/printer_service.dart';
import '../data/services/product_image_service.dart';

/// عميل Supabase (يُهيّأ في main).
final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

// ---------------- المستودعات ----------------

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(supabaseClientProvider)),
);

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogRepository(ref.watch(supabaseClientProvider)),
);

final fleetRepositoryProvider = Provider<FleetRepository>(
  (ref) => FleetRepository(ref.watch(supabaseClientProvider)),
);

final salesRepositoryProvider = Provider<SalesRepository>(
  (ref) => SalesRepository(ref.watch(supabaseClientProvider)),
);

final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => ExpenseRepository(ref.watch(supabaseClientProvider)),
);

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(ref.watch(supabaseClientProvider)),
);

// ---------------- الخدمات ----------------

final printerServiceProvider = Provider<PrinterService>(
  (ref) => const PrinterService(),
);

final locationServiceProvider = Provider<LocationService>(
  (ref) => const LocationService(),
);

final fcmServiceProvider = Provider<FcmService>((ref) {
  final service = FcmService(ref);
  ref.onDispose(service.dispose);
  return service;
});

final productImageServiceProvider = Provider<ProductImageService>(
  (ref) => ProductImageService(ref.watch(supabaseClientProvider)),
);
