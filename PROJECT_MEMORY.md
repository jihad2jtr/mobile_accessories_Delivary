# 🧠 ذاكرة المشروع — مسار (Masar)
> آخر تحديث: 2026-11-24  
> **يُحدَّث هذا الملف فور أي تغيير جوهري في المشروع**
/*flutter build apk --release*/
---

## 1. نظرة عامة

| الخاصية | القيمة |
|---|---|
| **اسم التطبيق** | مسار (Masar) |
| **اسم Package** | `masar` |
| **الوصف** | إدارة سيارات توزيع إكسسوارات الهواتف للشركة "الجملاني" |
| **Platform** | Flutter (Android أساساً) |
| **Backend** | Supabase (Postgres + Auth + RLS + Realtime + RPC) |
| **State Management** | flutter_riverpod ^2.6.1 |
| **Routing** | go_router ^14.6.2 |
| **الإصدار** | 1.0.0+1 |
| **Dart SDK** | ^3.10.0-290.4.beta |
| **مجلد المشروع** | `D:\project\aljumlani` |

---

## 2. بيانات Supabase

```
SUPABASE_URL = https://ruuofajypvcokcvdqfiu.supabase.co
KEY (publishable) = sb_publishable_LTXpbYiLH_VLgP60KYWu_g_pkdDTkwx
COMPANY_NAME = الجملاني لتوزيع إكسسوارات الهواتف
CURRENCY = SYP
```

> [!CAUTION]
> لا تُستخدم `service_role_key` داخل Flutter إطلاقاً — كل العمليات الحساسة عبر RPC `security definer`.

---

## 3. هيكل المجلدات

```
lib/
├── main.dart
├── app/
│   └── router.dart              ← التوجيه + حماية المسارات
├── core/
│   ├── config/app_env.dart
│   ├── constants/enums.dart     ← UserRole, InvoiceStatus, MovementType ...
│   ├── errors/app_error.dart
│   ├── theme/                   ← app_colors, app_theme, brand_logo
│   └── utils/                   ← formatters, ui_helpers
├── data/
│   ├── models/
│   │   ├── user_models.dart     ← Profile, MyContext, DashboardStats, ShopAccount
│   │   ├── catalog_models.dart  ← Product, CentralStockRow, VehicleStockRow, StockMovement
│   │   ├── fleet_models.dart    ← Vehicle, VehicleAssignment, DistributionRoute, ...
│   │   └── sales_models.dart    ← Invoice, InvoiceItem, Shop, AppNotification, ...
│   ├── repositories/
│   │   ├── auth_repository.dart     ← تسجيل دخول/خروج، profiles، setRole
│   │   ├── catalog_repository.dart  ← products, central_stock, vehicle_stock, movements
│   │   ├── fleet_repository.dart    ← vehicles, assignments, routes, live_locations
│   │   └── sales_repository.dart    ← invoices, shops, notifications, myContext
│   └── services/
│       ├── location_service.dart
│       ├── printer_service.dart     ← طابعة Bluetooth ESC/POS
│       └── receipt_builder.dart     ← بناء الإيصال كصورة (عربي)
├── features/
│   ├── admin/                   ← صفحات الإدارة فقط
│   │   ├── admin_dashboard_page.dart
│   │   ├── admin_fleet_page.dart    ← 3 تبويبات: السيارات / الإسنادات / الرحلات
│   │   ├── admin_more_page.dart
│   │   ├── admin_orders_page.dart
│   │   ├── central_stock_page.dart  ← المخزن العام (استلام + تسوية)
│   │   ├── live_map_page.dart
│   │   ├── products_page.dart       ← إدارة المنتجات (CRUD)
│   │   ├── stock_movements_page.dart
│   │   └── users_page.dart
│   ├── auth/
│   │   ├── login_page.dart          ← دخول سريع dev (kDebugMode)
│   │   └── register_page.dart
│   ├── distributor/             ← صفحات المندوب فقط
│   │   ├── distributor_home_page.dart
│   │   ├── my_invoices_page.dart
│   │   └── vehicle_stock_page.dart  ← مخزون السيارة (قراءة فقط للمندوب)
│   ├── invoices/
│   │   ├── invoice_editor_page.dart
│   │   ├── invoice_detail_page.dart
│   │   ├── invoice_preview_dialog.dart  ← معاينة الفاتورة الحرارية (58mm/80mm) كصورة حقيقية
│   │   ├── invoice_widgets.dart
│   │   └── print_flow.dart
│   ├── settings/
│   │   ├── notifications_page.dart
│   │   ├── printer_settings_page.dart
│   │   └── profile_page.dart
│   ├── shell/
│   │   └── app_shell.dart       ← الـ AppBar + BottomNav حسب الدور
│   └── shops/
│       ├── shops_page.dart
│       └── shop_detail_page.dart
├── state/
│   ├── auth_controller.dart     ← AsyncNotifier<Profile?>
│   ├── core_providers.dart      ← supabaseClient + 4 repositories + 2 services
│   ├── data_providers.dart      ← كل FutureProviders
│   ├── printer_controller.dart
│   └── tracking_controller.dart
└── widgets/
    └── app_widgets.dart         ← مكتبة widgets مشتركة
```

---

## 4. نظام المصادقة والتوجيه

### الأدوار
```dart
enum UserRole { admin('admin'), distributor('distributor') }
bool get isAdmin => role == UserRole.admin;
```

### منطق التوجيه (router.dart)
```
غير مسجّل → /login
مسجّل + admin → /dashboard (صفحات الأدمن)
مسجّل + distributor → /home (صفحات المندوب)
```

### تبويبات الأدمن (AppShell)
| المسار | الاسم |
|---|---|
| `/dashboard` | اللوحة |
| `/central-stock` | المخزن |
| `/orders` | الفواتير |
| `/fleet` | الأسطول |
| `/more` | المزيد |

### تبويبات المندوب (AppShell)
| المسار | الاسم |
|---|---|
| `/home` | الرئيسية |
| `/invoices` | فواتيري |
| `/stock` | مخزوني (= مخزون سيارته) |
| `/notifications` | الإشعارات |
| `/profile` | حسابي |

> [!IMPORTANT]
> **الصفحات منفصلة تماماً**: `lib/features/admin/` ≠ `lib/features/distributor/`  
> التوجيه يعمل على أساس `profile.isAdmin` المقروء من Supabase عند تسجيل الدخول.

---

## 5. قاعدة البيانات — الجداول

### الجداول الأساسية (01_schema.sql)

| الجدول | الغرض | ملاحظة |
|---|---|---|
| `profiles` | المستخدمون | `role: admin\|distributor`، يُنشأ تلقائياً بـ Trigger |
| `vehicles` | سيارات التوزيع | — |
| `vehicle_assignments` | إسناد سيارة ← مندوب | unique index: سيارة واحدة لمندوب واحد في وقت واحد |
| `routes` | رحلات التوزيع | مرتبطة بـ assignment |
| `products` | تعريف المنتجات | بدون كميات |
| `central_stock` | المخزن العام | PK = product_id (1 صف لكل منتج) |
| `vehicle_stock` | مخزون السيارة | unique(vehicle_id, product_id) |
| `shops` | المحلات | مع GPS + ديون |
| `invoices` | الفواتير | 7 حالات |
| `invoice_items` | أصناف الفاتورة | snapshot الاسم+السعر لحظة البيع |
| `stock_movements` | حركات المخزون | سجل تدقيق كامل |
| `notifications` | الإشعارات | داخلية |
| `route_location_points` | نقاط GPS للرحلة | سجل تاريخي |
| `vehicle_live_locations` | آخر موقع السيارة | لحظي |

---

## 6. دوال RPC الأساسية (03_functions.sql)

| الدالة | من يستدعيها | الوظيفة |
|---|---|---|
| `get_my_context()` | المندوب | سياقه الكامل: profile+assignment+vehicle+route |
| `admin_get_dashboard_stats()` | الأدمن | إحصائيات لوحة القيادة |
| `admin_receive_central_stock(product_id, qty, note, supplier)` | الأدمن | استلام كمية للمخزن العام |
| `admin_adjust_central_stock(product_id, new_qty, note)` | الأدمن | تسوية المخزن العام |
| `admin_load_to_vehicle(vehicle_id, product_id, qty, note)` | الأدمن | **نقل من المخزن العام → مخزون السيارة (ذري)** |
| `admin_assign_vehicle(vehicle_id, distributor_id, notes)` | الأدمن | إسناد سيارة لمندوب |
| `admin_end_assignment(assignment_id)` | الأدمن | إنهاء الإسناد |
| `distributor_start_route(start_odometer, notes)` | المندوب | **بدء رحلة التوزيع** على سيارته المُسندة وتفعيل الفواتير والتتبع |
| `distributor_end_route(end_odometer, notes)` | المندوب | **إنهاء رحلة التوزيع** وإيقاف التتبع |
| `admin_close_route(route_id, end_odometer, notes)` | الأدمن | إغلاق رحلة إدارياً |
| `admin_set_user_role(user_id, role)` | الأدمن | تغيير دور المستخدم |
| `admin_set_user_active(user_id, is_active)` | الأدمن | تفعيل/تعطيل حساب |
| `update_my_profile(full_name, phone)` | الجميع | تعديل بيانات المستخدم |
| `create_invoice(...)` | المندوب | إنشاء فاتورة |
| `approve_invoice(invoice_id)` | المندوب | اعتماد الفاتورة (يخصم من vehicle_stock) |

---

## 7. الـ Providers الرئيسية

```dart
// المصادقة
authControllerProvider    → AsyncNotifier<Profile?>
currentProfileProvider    → Provider<Profile?>

// بيانات المندوب
myContextProvider          → FutureProvider<MyContext>
vehicleStockProvider(id)   → FutureProvider.family<List<VehicleStockRow>, String>
myInvoicesProvider(id)     → FutureProvider.family<List<Invoice>, String>

// بيانات الأدمن
dashboardStatsProvider     → FutureProvider<DashboardStats>
centralStockProvider       → FutureProvider<List<CentralStockRow>>
vehiclesProvider           → FutureProvider<List<Vehicle>>
assignmentsProvider        → FutureProvider<List<VehicleAssignment>>
routesProvider             → FutureProvider<List<DistributionRoute>>
allInvoicesProvider        → FutureProvider<List<Invoice>>
pendingInvoicesProvider    → FutureProvider<List<Invoice>>
stockMovementsProvider     → FutureProvider<List<StockMovement>>
productsProvider           → FutureProvider<List<Product>>
usersProvider              → FutureProvider<List<Profile>>

// مشترك
shopsProvider              → FutureProvider<List<Shop>>
notificationsProvider      → FutureProvider<List<AppNotification>>
unreadNotificationsProvider → FutureProvider<int>
```

---

## 8. RLS — ملخص الصلاحيات

| الجدول | الأدمن | المندوب |
|---|---|---|
| `profiles` | قراءة + كتابة كل | قراءة نفسه فقط |
| `products` | CRUD كامل | قراءة فقط |
| `central_stock` | CRUD كامل | ❌ لا يرى |
| `vehicle_stock` | CRUD كامل | قراءة سيارته فقط |
| `invoices` | CRUD كامل | CRUD فواتيره فقط |
| `stock_movements` | قراءة كل | ❌ لا يرى مباشرة |
| `notifications` | قراءة + إنشاء | قراءة المرسلة إليه |

> [!NOTE]
> المندوب لا يكتب مباشرة على `vehicle_stock` / `central_stock` / `invoice_items` — كل ذلك عبر RPC فقط.

---

## 9. تدفق المخزن (مهم جداً)

```
المخزن العام (central_stock)
        │
        │  admin_load_to_vehicle()  ← الأدمن يحدد السيارة + المنتج + الكمية
        ▼
مخزون السيارة (vehicle_stock)
        │
        │  approve_invoice()  ← المندوب عند اعتماد الفاتورة
        ▼
  فاتورة البيع (invoices + invoice_items)
```

**صفحة "مخزوني" للمندوب = `vehicle_stock_page.dart`** تقرأ `vehicle_stock` للسيارة المُسندة إليه.  
**صفحة "المخزن" للأدمن = `central_stock_page.dart`** تقرأ `central_stock`.  
**مخزون السيارة في صفحة الأسطول** = ⚠️ **غير مُنفَّذ بعد** (مطلوب إضافته داخل `admin_fleet_page.dart`).

---

## 10. حسابات التطوير

| البريد | كلمة المرور | الدور الحالي في DB | الدور المطلوب |
|---|---|---|---|
| `admin@masar.app` | `Masar@2026` | ⚠️ **distributor** | **admin** |
| `distributor@masar.app` | `Masar@2026` | distributor ✅ | distributor |

> [!CAUTION]
> **حساب `admin@masar.app` لم يُرقَّ بعد!** يجب تنفيذ هذا SQL على Supabase:
> ```sql
> UPDATE public.profiles p
>    SET role = 'admin', is_active = true
>   FROM auth.users u
>  WHERE u.id = p.id
>    AND u.email = 'admin@masar.app';
> ```
> حتى يتم ذلك يظهر كلا الحسابين كمندوب وتظهر نفس الصفحات للاثنين.

---

## 11. ملفات Supabase

| الملف | الوظيفة |
|---|---|
| `supabase/01_schema.sql` | تعريف كل الجداول والـ triggers |
| `supabase/02_rls.sql` | دوال المساعدة + سياسات RLS |
| `supabase/03_functions.sql` | كل دوال RPC |
| `supabase/04_realtime.sql` | تفعيل Realtime على الجداول |
| `supabase/05_bootstrap_admin.sql` | ترقية حساب لأدمن (يُشغَّل يدوياً) |

---

## 12. المكتبات الرئيسية

| المكتبة | الاستخدام |
|---|---|
| `supabase_flutter` | Backend كامل |
| `flutter_riverpod` | State Management |
| `go_router` | Routing + Guards |
| `flutter_dotenv` | .env variables |
| `geolocator` | GPS |
| `flutter_map` | خريطة OpenStreetMap (بلا API key) |
| `print_bluetooth_thermal` | طباعة Bluetooth |
| `esc_pos_utils_plus` | ESC/POS commands |
| `image` | معالجة صور الفاتورة (عربي RTL) |
| `intl` | تنسيق التواريخ والأرقام |
| `firebase_core` + `firebase_messaging` | إشعارات Firebase Cloud Messaging (FCM) والاشتراك بالقنوات |
| `flutter_local_notifications` | إظهار إشعارات النظام (Heads-Up) بالصوت والاهتزاز في الواجهة والخلفية |

---

## 13. المهام المعلقة / المطلوب إنجازها

- [x] **ترقية `admin@masar.app` إلى `admin`** في Supabase (تم التحقق بنجاح)
- [x] **إصلاح خطأ الشاشة الحمراء `_dependents.isEmpty`**: تحويل `promptText` إلى `StatefulWidget` (`_PromptTextDialog`) للتخلص من التخلص المبكر من الـ controller أثناء حركة الإغلاق + تأخير فتح الحوارات بعد القوائم المنبثقة
- [x] **إضافة صفحة مخزون السيارة للأدمن** (`admin_vehicle_stock_page.dart`) وعرضها عند النقر على أي سيارة في صفحة الأسطول (`admin_fleet_page.dart`) مع زر "تحميل من المخزن العام"
- [x] **إضافة خيار "تحميل إلى سيارة"** مباشرة من صفحة المخزن العام (`central_stock_page.dart`) لاختيار سيارة ونقل المنتجات إليها فوراً
- [ ] اختبار التوجيه بعد ترقية الحساب

## 15. سجل الإصلاحات

| التاريخ | الملف | المشكلة | الحل |
|---|---|---|---|
| 2026-11-18 | `ui_helpers.dart` | `promptText` يسبب خطأ `_dependents.isEmpty: is not true` عند الضغط على تأكيد بسبب `controller.dispose()` المتزامن مع حركة إغلاق الـ Dialog | تحويل `promptText` لاستخدام `_PromptTextDialog` (`StatefulWidget`) ليتم التخلص من الـ controller داخل `State.dispose` بأمان تام |
| 2026-11-18 | `central_stock_page.dart` | خطأ تعارض حركة PopupMenu مع فتح Dialog + عدم وجود إمكانية لنقل البضاعة لسيارة | إضافة تأخير 100ms لفصل حركات الإغلاق والفتح + إضافة خيار "تحميل إلى سيارة" |
| 2026-11-18 | `admin_fleet_page.dart` + `admin_vehicle_stock_page.dart` | غياب صفحة مخزن السيارة في حساب الأدمن | إنشاء `AdminVehicleStockPage` وربطها بالنقر على بطاقة أي سيارة في الأسطول مع زر نقل بضاعة من المخزن العام |
| 2026-11-18 | `admin_dashboard_page.dart` | وجود كرت المؤشرات الدائرية (سيارات مسندة، أصناف بحالة جيدة، نسبة المراجعة) | إزالة الكرت بناءً على طلب المستخدم وتبسيط لوحة الإدارة |
| 2026-11-18 | منظومة التصميم وواجهات التطبيق بالكامل | تطبيق مهارات التصميم (`emil-design-eng`, `flutter-improve-design`, `unslop`) | 1. تفعيل الملاحظات اللمسية (HapticFeedback) على التفاعلات والأزرار والتبديلات.<br>2. إضافة أرقام جدولية `FontFeature.tabularFigures()` لمنع تذبذب النصوص الرقمية والأسعار في القوائم.<br>3. تفعيل إغلاق لوحة المفاتيح بالسحب `keyboardDismissBehavior: onDrag` في جميع القوائم.<br>4. توحيد `bottomSheetTheme` بمقبض سحب متناسق وحواف ناعمة.<br>5. ترقية التموجات المادية والانتقالات `InkSparkle` و`ZoomPageTransitionsBuilder`. |
| 2026-11-18 | `android/app/upload-keystore.jks` + `key.properties` | إنشاء مفتاح التوقيع الرقمي للإنتاج وتصدير APK | 1. توليد keystore بنوع PKCS12 وخوارزمية RSA 2048-bit وصلاحية 10,000 يوم.<br>2. إعداد `key.properties` وتحديث `android/app/build.gradle.kts`.<br>3. حماية المفاتيح في `.gitignore`.<br>4. بناء وتصدير `build/app/outputs/flutter-apk/app-release.apk` والتحقق من التوقيع عبر `apksigner`. |
| 2026-11-18 | `AndroidManifest.xml` + `printer_service.dart` + `printer_settings_page.dart` | إضافة وتفعيل صلاحيات البلوتوث وتصحيح فحص Android 12+ وإضافة إدخال MAC يدوي | 1. إضافة كل صلاحيات البلوتوث لـ Android 11 و Android 12+ (`BLUETOOTH`, `BLUETOOTH_ADMIN`, `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT`, `BLUETOOTH_ADVERTISE`).<br>2. تصحيح `hasPermissions` ليفحص `PrintBluetoothThermal.isPermissionBluetoothGranted` و `bluetoothConnect` بدقة لمنع حجب الأجهزة المقترنة على أندرويد 12+.<br>3. طلب الصلاحيات تلقائياً فور فتح صفحة الطابعة.<br>4. إضافة زر وخيار إدخال عنوان الماك (MAC) يدوياً وبطاقة توجيه لعمل الاقتران برمز PIN (0000 أو 1234).<br>5. إعادة بناء وتوقيع الـ Release APK. |
| 2026-11-18 | نظام الفواتير بالكامل (`invoice_preview_dialog.dart`, `invoice_detail_page.dart`, `invoice_editor_page.dart`, `admin_orders_page.dart`, `my_invoices_page.dart`, `invoice_widgets.dart`) | إضافة معاينة الفاتورة للأدمن وزر معاينة الفاتورة قبل الطباعة للمندوب | 1. إنشاء `InvoicePreviewDialog` لرسم الفاتورة بنفس محرك الـ Canvas النقطي الحقيقي بدقة 100% مع دعم التبديل بين مقاس 58mm و 80mm والتكبير التفاعلي وزر طباعة فوري.<br>2. تزويد الأدمن بزر "معاينة الفاتورة" في شريط الإجراءات السفلي وأيقونة في AppBar وأيقونة معاينة سريعة على كل بطاقة فاتورة في قائمة طلبات وفواتير الإدارة.<br>3. تزويد المندوب بزر "معاينة قبل الطباعة" بجانب زر "طباعة الفاتورة" في صفحة تفاصيل الفاتورة، وأيقونة معاينة على كل بطاقة في "فواتيري".<br>4. في محرر الفواتير: إضافة خيار "معاينة قبل الطباعة" فور اعتماد الفاتورة قبل إرسال أمر الطباعة، وزر معاينة حية للمسودة في شريط الـ AppBar أثناء التحرير. |
| 2026-11-18 | `receipt_builder.dart` + `invoice_detail_page.dart` + `main.dart` + `invoice_preview_dialog.dart` | إزالة السيارة ورقم اللوحة من الفاتورة وتثبيت اتجاه الصفحة من اليمين إلى اليسار (RTL) | 1. إزالة حقول السيارة ورقم اللوحة من الفاتورة المطبوعة `ReceiptBuilder` ومن صفحة تفاصيل الفاتورة `InvoiceDetailPage`.<br>2. فرض اتجاه اليمين إلى اليسار `Directionality(textDirection: TextDirection.rtl)` على كامل التطبيق في `main.dart`، وتأكيده في صفحة تفاصيل الفاتورة ونافذة المعاينة.<br>3. تصحيح قياسات `TextPainter` في `ReceiptBuilder` لضبط المحاذاة وتثبيت الأعمدة من اليمين لليسار بدقة (الصنف يميناً، الكمية والسعر في المنتصف، الإجمالي يساراً). |
| 2026-11-18 | منظومة الثيم والواجهات بالكامل (`app_theme.dart`, `app_widgets.dart`, `invoice_widgets.dart`, `invoice_detail_page.dart`) | تصغير وتكثيف جميع العناصر (الكروت والأزرار والحقول) لتصميم عصري ومحكم | 1. تقليص ارتفاع الأزرار من 52px إلى 42px مع حجم خط 13.5px وحواف ناعمة 8px.<br>2. تفعيل الكثافة المرئية المكثفة `visualDensity: const VisualDensity(horizontal: -1, vertical: -1)` لتكثيف كافة عناصر التطبيق.<br>3. تقليص مسافات وهوامش الكروت وقوائم `UnifiedList` وصفوف البيانات `InfoRow` والبطاقات الإحصائية `StatTile`.<br>4. تصغير بطاقات الفواتير `InvoiceTile` والأيقونات المربعة `AppIconTile` وشريط الإجراءات السفلي لتوفير مساحة شاشة أكبر ومظهر أكثر احترافية. |
| 2026-11-18 | `fcm_service.dart` + `main.dart` + `auth_repository.dart` + `AndroidManifest.xml` + Gradle | دمج إشعارات Firebase ومزامنة تنبيهات قاعدة البيانات (Realtime Alerts) كإشعارات نظام فورية | 1. دمج Firebase Cloud Messaging مع ملف `google-services.json` وتفعيل Core Desugaring.<br>2. إنشاء `FcmService` لإدارة القنوات المخصصة (`masar_notifications`) ومعالجة التنبيهات بالصوت والاهتزاز.<br>3. ربط جدول التنبيهات في قاعدة البيانات (`public:notifications`) مباشرة عبر Supabase Realtime؛ بحيث يظهر أي تنبيه جديد كإشعار نظام منبثق (Heads-Up) فوراً على الجهاز.<br>4. مزامنة وحفظ الـ FCM Token في جدول `profiles` والاشتراك في قنوات الأدمن والمندوبين تلقائياً.<br>5. توجيه المستخدم لصفحة التنبيهات `/notifications` مباشرة عند النقر على الإشعار. |
| 2026-11-18 | `app_shell.dart` + `distributor_home_page.dart` + `ui_helpers.dart` | إعادة هيكلة شريط التنقل السفلي والقائمة الجانبية وتطوير رأس صفحة المندوب | 1. تخصيص الشريط السفلي للمندوب ليتكون من 3 أزرار فقط: اليمين "فواتيري"، الوسط زر بارز "إنشاء فاتورة"، واليسار "مخزوني".<br>2. نقل باقي الصفحات (الرئيسية، المحلات والعملاء، التنبيهات، إعدادات الطابعة، حسابي) وقسم الخروج إلى القائمة الجانبية (Drawer).<br>3. إزالة كرت الترحيب "مساء الخير" وكرت السيارة الكبير من جسم الصفحة الرئيسية.<br>4. نقل اسم المندوب ومعلومات السيارة إلى شريط العنوان العلوي (AppBar).<br>5. نقل زر "بدء الرحلة" / "إنهاء الرحلة" إلى الشريط العلوي مباشرة في مكان الإجراءات.<br>6. إضافة استجابة حسية (Haptic) وأيقونة شارة للتنبيهات على زر القائمة الجانبية. |
| 2026-11-18 | `main.dart` + `fcm_service.dart` | استثناء FirebaseException `No Firebase App '[DEFAULT]' has been created` عند بدء التطبيق | 1. استدعاء `await Firebase.initializeApp()` في دالة `main()` مباشرة بعد `ensureInitialized`.<br>2. تحويل `_fcm` في `FcmService` إلى Lazy Getter (`FirebaseMessaging get _fcm`) لتفادي الوصول إلى `FirebaseMessaging.instance` قبل اكتمال التهيئة.<br>3. حماية استدعاءات `initialize()` و `syncToken` داخل `try/catch` لمنع أي انهيار مفاجئ. |
| 2026-11-18 | `notifications_page.dart` | إضافة زر إغلاق في شريط صفحة التنبيهات | إضافة زر إغلاق (`Icons.close`) في الـ AppBar يعيد المستخدم إلى الصفحة السابقة (`pop`) أو إلى الرئيسية (`/home` للمندوب و `/dashboard` للإدارة) بأمان. |
| 2026-11-18 | `invoice_editor_page.dart` | تحسين وتسهيل عملية إضافة الأصناف إلى الفاتورة وإضافة ردود فعل تفاعلية | 1. تفعيل الاستجابة الحسية اللمسية (HapticFeedback) الفورية عند اختيار أي صنف.<br>2. إظهار عداد وعداد تفاعلي مباشر (Stepper) `[-] [qty] [+]` على بطاقة الصنف داخل نافذة الاختيار لتعديل الكميات مباشرة دون مغادرة النافذة.<br>3. تمييز الأصناف المختارة بحدود وألوان زرقاء وشارة بالكمية على الأيقونة.<br>4. إضافة شريط سفلي عائم داخل نافذة الأصناف يعرض إجمالي الأصناف المختارة والمبلغ الإجمالي مع زر "تأكيد وإضافة".<br>5. تنبيه المستخدم عند بلوغ الحد الأقصى المتوفر في السيارة بالاهتزاز ورسالة تحذيرية.<br>6. تحسين شاشة الفاتورة الفارغة بكرت وزر بارز لاختيار الأصناف مع زر دائم "إضافة صنف آخر". |
| 2026-11-18 | `app_shell.dart` | ترقية تصميم الشريط السفلي وجعل زر "إنشاء فاتورة" بارزاً للأعلى (Floating Notch) | 1. رفع زر إنشاء فاتورة ليعلو الشريط السفلي بـ 20px مع إطار خارجي متناسق بقطر 56px وتدرج ثلاثي الأبعاد وظل عائم ناعم.<br>2. إضافة تأثير حركي تفاعلي (AnimatedScale 0.92) مع اهتزاز لمسي (HapticFeedback.mediumImpact) عند الضغط.<br>3. منح الشريط السفلي حواف علوية ناعمة منحنية (Radius 22) وظلال عميقة حديثة تفصله عن محتوى الشاشة.<br>4. تخصيص مسافة أفقية متوازنة في المنتصف لمنع تداخل الأزرار مع الحفاظ على ترتيب RTL (فواتيري يميناً، مخزوني يساراً). |
| 2026-11-18 | `live_map_page.dart` + `invoice_editor_page.dart` + `shops_page.dart` + `shop_detail_page.dart` + `router.dart` + `app_shell.dart` + `distributor_home_page.dart` | إظهار المحلات المحددة على الخريطة واختيار أقرب محل تلقائياً عند إنشاء فاتورة جديدة | 1. عرض جميع المحلات المحددة جغرافياً (`hasLocation`) على الخريطة الحية `live_map_page.dart` بدبابيس خضراء زمردية واسم المحل، مع إمكانية النقر لعرض تفاصيل المحل وإنشاء فاتورة مباشرة له أو كشف الحساب.<br>2. في محرر الفواتير `invoice_editor_page.dart`: الحصول على موقع المندوب عبر GPS وحساب المسافة لكل المحلات واختيار المحل الأقرب تلقائياً مع إشعار للمندوب وشارة "الأقرب إليك" وعرض المسافة.<br>3. ترتيب قائمة المحلات في نافذة الاختيار حسب قربها الجغرافي من المندوب وعرض بعد المسافة (م / كم).<br>4. إضافة إمكانية التقاط موقع المحل الحالي (GPS) عند إنشاء محل جديد `shops_page.dart` أو تحديثه من صفحة تفاصيل المحل `shop_detail_page.dart`.<br>5. إضافة رابط الخريطة في القائمة الجانبية والإجراءات السريعة للمندوب والإدارة. |
| 2026-11-18 | `distributor_home_page.dart` | زر سحب تفاعلي (سحب يمين تفعيل / سحب يسار إيقاف) وزر دائري في الشريط العلوي + تفعيل التتبع تلقائياً وإزالة الكرت الأسود | 1. إزالة الكرت الأسود الذي كان يحتوي على زر التتبع اليدوي بالكامل.<br>2. تفعيل التتبع التلقائي اللحظي في الخلفية فور بدء أو توفر رحلة مفتوحة وإيقافه تلقائياً عند انتهائها دون الحاجة لأي زر يدوي.<br>3. إضافة زر سحب تفاعلي (Slide Action): سحب المقبض لليمين لبدء الرحلة، وسحب المقبض لليسار لإنهاء الرحلة مع تعبئة حركية واهتزاز لمسي (HapticFeedback).<br>4. تحويل زر الرحلة في الشريط العلوي (AppBar) إلى زر دائري حديث (أخضر مع أيقونة تشغيل عند التوقف، وأحمر مع نبض متحرك وأيقونة إيقاف عند التشغيل).<br>5. إضافة شريط حالة رحلة أنيق وخفيف بلون هادئ ونقطة نابضة خضراء يعرض اسم الرحلة وأن التتبع نشط تلقائياً. |
| 2026-11-19 | `app_shell.dart` + `live_map_page.dart` | توحيد لون زر إنشاء فاتورة | جعل لون زر "إنشاء فاتورة" بلون برتقالي موحد خالص (`AppColors.primary`) بدون تدرجات ألوان متعددة، وتوحيد لونه في بطاقات الخريطة الحية أيضاً ليطابق هوية التطبيق. |
| 2026-11-19 | `distributor_home_page.dart` | نقل زر السحب للشريط العلوي بحجم صغير وإزالة الزر الدائري | 1. إزالة الزر الدائري القديم من الشريط العلوي.<br>2. نقل زر السحب (Slide Action) إلى الشريط العلوي (`AppBar.actions`) بحجم صغير ومدمج (عرض 134px وارتفاع 32px) مع الحفاظ على قاعدة "سحب لليمين تفعيل / سحب لليسار إيقاف" والتأثيرات اللمسية.<br>3. إزالة زر السحب الكبير من جسم الصفحة لإعطاء مساحة أوسع لعناصر الصفحة الرئيسية. |
| 2026-11-19 | `app_shell.dart` | إعادة تصميم وتطوير القائمة الجانبية (Drawer) بالكامل لمستوى احترافي عالي | 1. رأس القائمة (`_DrawerHeader`): تصميم داكن أنيق بدرجات الكحلي الفاخر، صورة رمزية (Squircle) بالحرف الأول للمستخدم مع تدرج وظل، شارة دور المستخدم (مدير النظام أو مندوب توزيع معتمد)، وبطاقة لوحة السيارة مع شارة حالة الرحلة النشطة.<br>2. تصنيف عناصر القائمة إلى أقسام واضحة مع فواصل أنيقة: "العمليات والمبيعات"، "الأدوات والإعدادات"، و"لوحة الإدارة والمستودع" (للإدارة فقط).<br>3. ترقية عناصر القائمة (`_DrawerTile`): أيقونات داخل حاويات ناعمة متباينة، عنوان واضح مع وصف توضيحي ناعم (Subtitle)، وحالة نشطة بارزة بإطار ولون العلامة التجارية مع سهم انتقال.<br>4. تذييل القائمة (`_DrawerFooter`): زر تسجيل خروج أنيق بحدود حمراء ناعمة وبطاقة مميزة مع حوار تأكيد، وإصدار التطبيق أسفله.<br>5. منح حافة القائمة الجانبية الداخلية انحناءً عصرياً ناعماً (Radius 24px). |
| 2026-11-19 | `app_shell.dart` | زر تسجيل الخروج في القائمة الجانبية لا يعمل | كان استدعاء `Navigator.pop(context)` يتم قبل حوار التأكيد `AppFeedback.confirm`، مما يؤدي إلى إلغاء تركيب السياق (`context.mounted == false`) وبالتالي تجاوز استدعاء `signOut()`. تم تصحيح التسلسل لعرض التأكيد أولاً أثناء بقاء الـ Context ثم إغلاق القائمة واستدعاء `signOut()`، ليعيد الراوتر توجيه المستخدم تلقائياً إلى صفحة الدخول `/login`. |
| 2026-11-19 | `fcm_service.dart` + `main.dart` + `admin_dashboard_page.dart` | معالجة مشكلة عدم ظهور إشعارات إنشاء واعتماد الفواتير للإدارة | 1. توضيح أن إنشاء الفاتورة يولد إشعاراً عند "الاعتماد" (approve) وليس عند "حفظ مسودة" فقط.<br>2. تصحيح اشتراك الـ Realtime في `FcmService`: إزالة حجب إعادة الاشتراك، وتجديد الاشتراك بالقناة مع جلسة مصادقة معتمدة فور تسجيل دخول الأدمن لتجاوز حجب RLS على الاتصالات المجهولة.<br>3. طلب إذن إشعارات أندرويد 13+ الصريح (`requestNotificationsPermission`).<br>4. إضافة شارة عداد التنبيهات غير المقروءة (`Badge.count`) على أيقونة جرس التنبيهات في شريط صفحة لوحة الإدارة `AdminDashboardPage`. |
| 2026-11-19 | `printer_service.dart` + `receipt_builder.dart` + `invoice_preview_dialog.dart` | تعيين الحجم الافتراضي لورق الطباعة إلى 80mm | 1. تعديل القيمة الافتراضية في `PrinterSettings` و `SharedPreferences` لتكون `paper80 = true` (80mm / 576 نقطة).<br>2. تحديث عرض الطباعة الافتراضي في `ReceiptBuilder.buildInvoice` ليكون `width80` بدلاً من `width58`.<br>3. تعيين خيار المعاينة الافتراضي في `InvoicePreviewDialog` إلى 80mm. |
| 2026-11-19 | `receipt_builder.dart` + `invoice_detail_page.dart` | دمج عناصر رأس الفاتورة جنباً إلى جنب في نموذج الفاتورة | 1. في نموذج الطباعة والمعاينة `ReceiptBuilder`: وضع رقم الفاتورة على اليمين والتاريخ على اليسار في سطر واحد (`_ColumnsNode`)، ووضع اسم المحل على اليمين واسم المندوب على اليسار في سطر واحد.<br>2. في صفحة تفاصيل الفاتورة `_StatusHeader`: عرض رقم الفاتورة والتاريخ جنباً إلى جنب. |
| 2026-11-19 | منظومة المصروفات بالكامل (`expenses_page.dart`, `expense_models.dart`, `expense_repository.dart`, `06_expenses.sql`, `app_shell.dart`, `distributor_home_page.dart`, `admin_more_page.dart`, `admin_dashboard_page.dart`, `router.dart`) | إضافة ميزة المصروفات للمندوب والإدارة مع إشعار فوري للإدارة | 1. إنشاء جدول وسكيما المصروفات `06_expenses.sql` مع فئات (وقود، صيانة، طعام، غسيل، أخرى) وربط بالسيارة والرحلة وسياسات RLS ودالة RPC لإشعار الإدارة فور تسجيل أي مصروف.<br>2. بناء شاشة المصروفات `ExpensesPage` بملخص إحصائي (إجمالي، اليوم، الشهر)، وفلاتر فئات وتواريخ، وقائمة تفاعلية مع إمكانية الحذف.<br>3. إضافة نافذة سفلية منبثقة `_AddExpenseSheet` لتسجيل المصروف بمقترحات سريعة وأزرار مبالغ فورية وربط تلقائي لسيارة المندوب.<br>4. تزويد الإدارة بفلاتر حسب المندوب والنطاق الزمني والاطلاع على كافة مصروفات الأسطول.<br>5. ربط المصروفات في القائمة الجانبية (Drawer)، وشبكة الإجراءات السريعة للمندوب، ولوحة تحكم الإدارة وصفحة المزيد. |
| 2026-11-19 | منظومة التصميم والتفاعل الشاملة (`app_theme.dart`, `app_widgets.dart`, `distributor_home_page.dart`, `admin_dashboard_page.dart`) | تطوير عناصر التطبيق وألوانه والتصميم بالاعتماد على سكلات التصميم المتقدمة (`emil-design-eng`, `flutter-improve-design`, `unslop`, `animate`) | 1. إضافة استجابة لمسية وحركية نشطة (`AnimatedScale` 0.93 - 0.96 مع `Curves.easeOutCubic` واهتزاز `HapticFeedback.selectionClick`) لبطاقات `AppIconTile` وبطاقات المؤشرات `StatTile` لتعزيز الشعور الفوري باللمس.<br>2. ترقية الثيم العام `AppTheme`: تحسين حقول الإدخال `inputDecorationTheme` بحواف دقيقة 1.0px ولون تركيز 1.6px وتباعدات مريحة، وترقية الكروت `cardTheme` وحوارات التأكيد `dialogTheme` وقوائم السحب `bottomSheetTheme` بمقبض رمادي دقيق ناعم.<br>3. تعزيز `UnifiedList` بظلال طبيعية فائقة النعومة وتناسق الحواف.<br>4. ترقية شريط الإجراءات السفلي `BottomActionBar` بظلال علوية فاصلة تفصله عن الخلفية.<br>5. فرض وتثبيت الأرقام الجدولية `FontFeature.tabularFigures()` على كافة المؤشرات والبطاقات لمنع التذبذب.<br>6. ضبط تناسب أبعاد شبكة الإجراءات السريعة (0.78 مع تباعد 6px) لمنع أي انضغاط أو تجاوز للنصوص على مختلف قياسات الشاشات. |
| 2026-11-20 | منظومة مسح الباركود بالكاميرا والقارئات الخارجية (`app_barcode_scanner.dart`, `invoice_editor_page.dart`, `products_page.dart`, `vehicle_stock_page.dart`, `central_stock_page.dart`, `AndroidManifest.xml`, `pubspec.yaml`) | إضافة قارئ باركود ذكي وسريع بالكاميرا ودعم القارئات اللاسلكية | 1. دمج حزمة `mobile_scanner` وإضافة صلاحيات الكاميرا في `AndroidManifest.xml`.<br>2. بناء شاشة الماسح المتقدمة `AppBarcodeScannerPage` بنافذة فحص متوهجة وخط ليزر متحرك والتحكم بالفلاش وتبديل الكاميرا وخيار الإدخال اليدوي وردود فعل حسية وصوتية.<br>3. دعم وضعين للمسح: مسح فردي ومسح مستمر (Continuous Scanning) لإضافة الأصناف تباعاً أثناء إصدار الفواتير دون إغلاق الكاميرا.<br>4. في محرر الفواتير `invoice_editor_page.dart`: إضافة زر ماسح في الـ AppBar وفي رأس قسم الأصناف وفي نافذة الاختيار، مع دعم تلقائي لقارئات الباركود الخارجية (Handheld Scanners / Guns).<br>5. في صفحة المنتجات `products_page.dart`: إضافة زر مسح الباركود لملء حقل SKU تلقائياً وزر للبحث بالباركود.<br>6. في شاشات المخزون `vehicle_stock_page.dart` و `central_stock_page.dart`: إضافة زر مسح الباركود للبحث السريع عن أي صنف. |
| 2026-11-24 | منظومة التصميم وثيم الدمعة العضوية (`app_colors.dart`, `app_tokens.dart`, `app_theme.dart`, `app_shell.dart`, `teardrop_product_card.dart`, `vehicle_stock_page.dart`) | تطبيق ثيم «الدمعة العضوية والباستيل الداكن» (Organic Teardrop & Pastel Dark Slate) بالكامل | 1. تحديث الألوان في `AppColors` للبرتقالي الحيوي `#F37A20` وتدرجه، الكحلي الفحمي الداكن `#192231`، الورق العاجي الدافئ `#FBF9F5`، وألوان الباستيل الأربعة (Mint, Peach, Ice Gray, Lilac) وألوان الحالات الدلالية.<br>2. إضافة قياسات وزوايا الدمعة في `AppTokens`: انحناءات الكروت غير المتماثلة `40 14 40 14`، انحناءات الشريط `32 14`، زر الفاتورة `28 28 6 28`، وظلال الإشعاع والمنصة العائمة.<br>3. بناء الشريط السفلي العائم الحر (Floating Dock) مع تأثير الزجاج الشفاف `BackdropFilter(blur 16)`، وزر إنشاء فاتورة دمعي متوهج بارز للأعلى.<br>4. إنشاء ويدجت كرت المنتج العضوي `TeardropProductCard` بخلفيات باستيل وشارات SKU وكبسولة سفلية كحلية (#192231) مستديرة بالكامل مع السعر الأبيض وزر `+` البرتقالي.<br>5. تفعيل عرض كروت المنتجات الدمعية في شاشة مخزون السيارة `VehicleStockPage` مع زر تبديل سلس بين الكروت والقائمة.<br>6. تحسين كروت المنتجات في صفحة مخزوني `VehicleStockPage`: إزالة إشارة `+` وعرض السعر فقط بكبسولة مصغرة ناعمة، تكبير مساحة صورة المنتج إلى 108px مع مؤشر تكبير، وإضافة عارض صور تفاعلي ملء الشاشة `showProductFullScreenImage` عند النقر على صورة أي منتج مع دعم التقريب باللمس (Zoom & Pan). |
| 2026-11-24 | `app_shell.dart` | تصغير القائمة الجانبية وجعلها منسدلة + إصلاح قص زر إنشاء فاتورة وجعل الشريط السفلي عائماً بالكامل | 1. إصلاح قص زر «إنشاء فاتورة (+)`: عزل الزر العائم `_ElevatedInvoiceButton` خارج الـ `ClipRRect` للشريط الزجاجي داخل `Stack` حر بـ `height: 88` لضمان عدم اقتصاص الحافة العلوية أو وهج الظل إطلاقاً.<br>2. تصغير القائمة الجانبية (Drawer): تقليص العرض من 335px إلى 270px بحواف ناعمة (Radius 24px) لتصبح خفيفة وأنيقة وغير حاجبة للشاشة.<br>3. تحويل عناصر القائمة إلى أقسام منسدلة قابلة للطي والفتح (`_DropdownSection`) بحركة انسيابية: قسم "العمليات والمبيعات" (مفتوح افتراضياً)، قسم "الأدوات والإعدادات" (مطوي)، وقسم "الإدارة والمستودع" (للأدمن فقط).<br>4. استبدال رأس القائمة الثقيل برأس مدمج وخفيف يعرض شارة مسار، زر إغلاق مصغر، وهوية المستخدم مع مؤشر الاتصال، وإزالة كتل المؤشرات الضخمة.<br>5. استبدال العناصر ببنود مصغرة ناعمة (`_CompactDrawerTile`) وتذييل مبسط بزر خروج آمن. |
| 2026-11-24 | `app_shell.dart` | اعتراض زر الرجوع للهاتف (PopScope): العودة للرئيسية من الصفحات الفرعية وتأكيد الخروج من الرئيسية | 1. دمج `PopScope` في `AppShell` لاعتراض زر الرجوع المادي/الإيمائي للهاتف.<br>2. إغلاق القائمة الجانبية تلقائياً في حال كانت مفتوحة عند ضغط الرجوع دون مغادرة الشاشة.<br>3. عند ضغط رجوع الهاتف من أي صفحة فرعية (فواتيري، مخزوني، حسابي/الملف الشخصي، المصروفات، التنبيهات)، يتم التوجيه تلقائياً إلى الصفحة الرئيسية (`/home` للمندوب أو `/dashboard` للإدارة) بدلاً من الخروج من التطبيق.<br>4. عند ضغط رجوع الهاتف من الصفحة الرئيسية، يتم منع الخروج المباشر وعرض حوار تأكيد أنيق `AppFeedback.confirm` ("الخروج من التطبيق" / "هل تريد تأكيد إغلاق تطبيق مسار والخروج؟")؛ ولا يتم إغلاق التطبيق إلا عند اختيار "تأكيد الخروج" عبر `SystemNavigator.pop()`. |
| 2026-11-24 | الهوية البصرية وشاشات الفواتير وشاشة البداية (`splash_page.dart`, `app_shell.dart`, `distributor_home_page.dart`, `receipt_builder.dart`, `invoice_detail_page.dart`, `invoice_editor_page.dart`, `invoice_preview_dialog.dart`, `brand_logo.dart`, `app_env.dart`, `AndroidManifest.xml`, `pubspec.yaml`) | إضافة اللوغو وتحديث اسم التطبيق لـ «الجملاني للأكسسوارات»، وأنيميشن سيارة التوزيع في شاشة البداية، وإضافة رمز المنتج (SKU) والشعار للفاتورة | 1. حفظ اللوغو الرسمي المرفق في `assets/images/logo.png` وإدراجه في أصول `pubspec.yaml` وتحديث ويدجت `BrandLogo`.<br>2. تحديث الاسم الرسمي للتطبيق إلى «الجملاني للأكسسوارات» في `AndroidManifest.xml` و `.env` و `AppEnv`.<br>3. تطوير شاشة البداية `SplashPage` بحجم بارز للشعار مع أنيميشن شاحنة توزيع تسير بسلاسة من اليسار إلى اليمين على مسار طريق مضيء متوهج مع خطوط سرعة ومؤشر حالة الاتصال السحابي.<br>4. إضافة الشعار في الشريط العلوي (AppBar) لصفحة المندوب الرئيسية `DistributorHomePage` ولكل الصفحات عبر `AppShell`، وفي رأس القائمة الجانبية (Drawer).<br>5. إضافة الشعار إلى الفاتورة الحرارية والمطبوعة عبر `ReceiptBuilder` (`_ImageNode`) ومعاينتها النقطية `InvoicePreviewDialog` وبطاقة رأس تفاصيل الفاتورة `InvoiceDetailPage`.<br>6. إضافة رمز المنتج (SKU) إلى جدول الأصناف في الفاتورة المطبوعة `ReceiptBuilder` (`الصنف / الرمز` مع سطر الرمز `[رمز: SKU]`)، وفي تفاصيل الفاتورة `_ItemRow` ومحرر الفواتير `_LineEditor`. |
| 2026-11-24 | `app_shell.dart` | تحويل القائمة الجانبية إلى قائمة منسدلة أنيقة (Dropdown Menu Card) من الشريط العلوي | 1. استبدال الدرج الجانبي التقليدي بقائمة منسدلة ذكية (`AppDropdownMenuCard`) تتدلى مباشرة من زر القائمة (☰) في الشريط العلوي بنعومة وسلاسة عبر `showGeneralDialog` مع أنيميشن انزلاق هابط وتلاشي.<br>2. إزالة `drawer` المنزلق من طرف الشاشة لإنهاء ثقل القائمة الجانبية وجعل التطبيق خفيفاً وسريع التصفح.<br>3. إدراج هوية «الجملاني للأكسسوارات» مع الشعار وزر إغلاق دائري في رأس القائمة المنسدلة، وبطاقة مدمجة لهوية المستخدم والمندوب مع نقطة الاتصال النشطة.<br>4. الحفاظ على الأقسام المنسدلة الثلاثة بنظام الأكورديون القابل للطي والفتح (`_DropdownSection`): العمليات والمبيعات، الأدوات والإعدادات، ولوحة الإدارة والمستودع.<br>5. تذييل القائمة المنسدلة بزر تسجيل خروج آمن مع حوار التأكيد، ورقم إصدار التطبيق.<br>6. التحقق من توافق كافة المسارات واجتياز فحص `flutter analyze` بدون أي أخطاء أو تحذيرات. |
| 2026-11-24 | `app_shell.dart` | حل مشكلة الـ overflow في الشريط السفلي للمندوب (bottom overflowed by 6.0 pixels) عند اختيار التبويب | 1. تحديد سبب المشكلة: ظهور نقطة التحديد النشطة بحجم 4px مع هامش علوي 2px (إجمالي 6px) فقط عند `isSelected == true` مما كان يزيد ارتفاع الكولوم من 54px إلى 60px ليتجاوز ارتفاع الشريط البالغ 58px بمقدار 6.0px تماماً.<br>2. زيادة ارتفاع الشريط العائم الحر من 58px إلى 64px ليتسع للبنود والنصوص بارتياح كامل.<br>3. تثبيت مساحة نقطة التحديد دائماً واستخدام `AnimatedOpacity` بدلاً من الشرط `if (isSelected)`، بحيث لا يتغير الارتفاع الرأسي للعنصر نهائياً بين حالتي التحديد وعدم التحديد.<br>4. ضبط التباعدات الرأسية الداخلية إلى 2px وحجم الأيقونة إلى 21px مع `mainAxisSize: MainAxisSize.min`، مما أزال أي احتمال للـ overflow نهائياً. |
| 2026-11-24 | `app_shell.dart` | إصلاح خطأ `GoError: There is no GoRouterState above current context` في القائمة المنسدلة | 1. تشخيص الخطأ: عند فتح القائمة المنبثقة عبر `showGeneralDialog`، يتم إنشاء مسار حوار منفصل على الـ Root Navigator، وبالتالي لا يحتوي سياق الحوار (`dialogContext`) على `GoRouterState` التابع لصفحة الراوتر الأساسية.<br>2. الحل المعماري الآمن: تمرير المسار الحالي `currentLocation` كخاصية مباشرة لـ `AppDropdownMenuCard` من سياق الشل الأساسي، وإلغاء استدعاء `GoRouterState.of(context)` داخل الحوار نهائياً.<br>3. توحيد آلية التنقل عبر دالة رد اتصال `onNavigate`: يتم إغلاق نافذة القائمة المنسدلة أولاً عبر `Navigator.pop` ثم تنفيذ التنقل (`context.go` أو `context.push`) على سياق الشل الآمن `shellContext`، مع دعم خيار التوجيه المباشر في حال عدم توفر رد الاتصال. |
| 2026-11-24 | `products_page.dart` + `pubspec.yaml` | إضافة زر "تنزيل" صورة المنتج ودعم الاختيار من "المعرض" في زر "تغيير" في نافذة تعديل المنتج | 1. إضافة زر [تنزيل] بجانب زري [تغيير] و [إزالة] بجوار صورة المنتج في نافذة إضافة وتعديل المنتج `_ProductFormDialog`.<br>2. آلية التنزيل الذكية (`_downloadImage`): تدعم جلب الصورة سواء كانت رابط سحابي (HTTP/HTTPS عبر `HttpClient`) أو بيانات Base64 مدمجة، وحفظها في مجلد التنزيلات العام بالهاتف (`/storage/emulated/0/Download`) مع التراجع التلقائي لمجلد الصور أو المستندات، وتسمية الملف باسم المنتج والـ SKU وتاريخ التنزيل مع مؤشر تحميل تفاعلي وإشعار نجاح.<br>3. ترقية زر [تغيير]: بدلاً من الاقتصار على الكاميرا فقط، يفتح نافذة سفلية أنيقة تتيح للمستخدم الاختيار بين "التقاط بالكاميرا" أو "اختيار من المعرض". |
| 2026-11-24 | `app_product_image.dart` + `teardrop_product_card.dart` + `vehicle_stock_page.dart` + `product_image_service.dart` | دعم عرض صور PNG الشفافة بدون خلفية وحفظ شفافيتها في السحابة | 1. تحديث `AppProductThumbnail`: إضافة خاصيتي `transparent: true` و `fit: BoxFit.contain` لحذف خلفيات الحاويات الملونة المربعة والحدود الخارجية، مما يسمح لصور المنتجات الشفافة (PNG) بالظهور كعناصر حرة طافية فوق أسطح الكروت دون أي خلفيات مقطوعة أو مشوهة.<br>2. تفعيل العرض الشفاف الحر في كروت الدمعة العضوية `TeardropProductCard` وفي قائمة المخزون `_StockRow` في صفحة مخزوني `VehicleStockPage`.<br>3. في خدمة الصور `ProductImageService`: الحفاظ على قناة الشفافية (Alpha Channel) لصور PNG عبر تشفير `img.encodePng` ورفعها بصيغة `image/png` بدلاً من تحويلها قسراً إلى JPEG المشوه للشفافية. |
| 2026-11-24 | `android/res/mipmap-*` + `login_page.dart` + `auth_scaffold.dart` | تعيين الشعار الجديد كأيقونة رسمية للتطبيق ولصفحة تسجيل الدخول وتطوير تصميم صفحة الدخول بالكامل | 1. تحديث أيقونة تطبيق أندرويد الرسمية (`ic_launcher.png`) وتوليد أحجامها لكافة الدقات (mdpi 48px, hdpi 72px, xhdpi 96px, xxhdpi 144px, xxxhdpi 192px) من الصورة الرسمية عالية الدقة.<br>2. إعادة تصميم وتطوير صفحة تسجيل الدخول `LoginPage` بمظهر فاخر ودافئ (`#FBF9F5`): بطاقة شعار الجملاني البارزة بحجم 96px مع ظل ناعم، عنوان الهوية البصرية، شارة "نظام إدارة وتوزيع إكسسوارات الهواتف"، حقول إدخال حديثة مريحة بحواف ناعمة، زر تسجيل دخول متوهج بالتدرج البرتقالي مع اهتزاز لمسي، وتبويب أنيق ومبسط لحسابات التطوير (kDebugMode). |
| 2026-11-24 | Release APK Build | بناء وتصدير النسخة النهائية من التطبيق (Release APK) موقّعة وجاهزة للتثبيت | تم بناء وتصدير ملف التثبيت النهائي `app-release.apk` بحجم ~79.4 MB بنجاح وتوقيعه بمفتاح الرفع الرسمي (`upload-keystore.jks`) بعد إدراج جميع التحديثات (الشعار الجديد، الأيقونات، أنيميشن سيارة التوزيع، تعديلات القائمة والشريط السفلي، صفحة الدخول، والفواتير). |
| 2026-11-24 | `app_widgets.dart` + `vehicle_stock_page.dart` + `central_stock_page.dart` + `admin_vehicle_stock_page.dart` | تصغير وتثبيت شريط البحث والإحصائيات (عدد الأصناف، إجمالي القطع، أصناف خاصة) في أعلى شاشات المخزون | 1. إنشاء ويدجت `CompactStatChip` في `app_widgets.dart` لتقديم كبسولات إحصائية أفقية مصغرة بارتفاع ~36px مع أيقونات وأرقام بخط عريض وتباعدات دقيقة لمنع هدر المساحة الرأسية.<br>2. إضافة خاصية `isCompact: true` إلى `AppSearchField` لتصغير ارتفاع شريط البحث إلى 38px مع أيقونة مسح الباركود السريع وزر المسح.<br>3. في صفحة مخزون السيارة `VehicleStockPage`: نقل شريط البحث والإحصائيات الثلاثة («عدد الأصناف»، «إجمالي القطع»، «أصناف خاصة») خارج القائمة المتنقلة وتثبيتها في أعلى الشاشة مباشرة بحيث تبقى ظاهرة دائماً أثناء التمرير.<br>4. إضافة ميزة التصفية التفاعلية: عند النقر على كبسولة «أصناف خاصة» يتم تفعيلها وتصفية القائمة فوراً لعرض الأصناف المنخفضة/الحرجة فقط، وعند النقر مجدداً أو النقر على «عدد الأصناف» تعود القائمة لعرض كامل الأصناف.<br>5. تحسين أداء التمرير عبر `GridView.builder` / `ListView.builder` المباشر بدلاً من التحميل المسبق.<br>6. تطبيق نفس الرأس المصغر والمثبت على `CentralStockPage` و `AdminVehicleStockPage`. |
| 2026-11-24 | منظومة حذف المحلات والسيارات (`shops_page.dart`, `shop_detail_page.dart`, `admin_fleet_page.dart`, `admin_vehicle_stock_page.dart`, `sales_repository.dart`, `fleet_repository.dart`, `app_error.dart`, `08_delete_shop_and_vehicle.sql`) | إضافة إمكانية حذف محل وإمكانية حذف سيارة مع التحقق المالي والرقابي وحوارات التأكيد | 1. في مستودع المبيعات `SalesRepository`: إضافة `deleteShop` مع دعم RPC والتراجع الآمن وفحص الفواتير والديون السابقة.<br>2. في مستودع الأسطول `FleetRepository`: إضافة `deleteVehicle` مع فحص بضاعة المخزون والرحلات المفتوحة وتصفير القيود الصفرية.<br>3. في واجهة المحلات: إضافة خيار "حذف المحل" في القائمة المنبثقة لكل محل في `ShopsPage` وزر حذف مباشر في `ShopDetailPage` مع حوار تأكيد `AppFeedback.confirm` وإشعارات نجاح/خطأ واضحة.<br>4. في واجهة الأسطول: إضافة خيار "حذف السيارة" في قائمة إجراءات السيارة في `AdminFleetPage` وزر حذف في شاشة تفاصيل مخزونها `AdminVehicleStockPage` مع حوار تأكيد.<br>5. تحسين معالجة الأخطاء في `describeError` لترجمة أخطاء القيود الأجنبية (Foreign Key) إلى رسائل عربية واضحة.<br>6. إعداد ملف الهجرة وقواعد الأمان `08_delete_shop_and_vehicle.sql` مع سياسة `p_shops_delete` ودوال RPC المحمية. |
| 2026-11-24 | `app_shell.dart` | إزالة تبويب «المزيد» من الشريط السفلي للإدارة (`_AdminBottomBar`) | تم حذف تبويب صفحة «المزيد» من شريط التنقل السفلي للإدارة لتصبح التبويبات 4 تبويبات رئيسية واضحة وواسعة (اللوحة، المخزن، الفواتير، الأسطول)، مع بقاء كافة الأدوات والإعدادات متاحة وسهلة الوصول عبر القائمة المنسدلة العلوية (☰). |
| 2026-11-24 | منظومة إرجاع البضاعة من السيارة للمخزن العام (`09_return_from_vehicle.sql`, `catalog_repository.dart`, `admin_vehicle_stock_page.dart`, `central_stock_page.dart`, `vehicle_stock_page.dart`) | إضافة إرجاع بضاعة من السيارة إلى المخزن العام وحذف المنتج من السيارة فور وصول رصيده إلى 0 | 1. إعداد هجرة قاعدة البيانات `09_return_from_vehicle.sql` مع دالة RPC آمنة `admin_return_from_vehicle` تتحقق من أذونات الأدمن أو المندوب المسند، وتفحص توفر الكمية في السيارة، وتحدث رصيد المخزن العام، وتسجل حركة مخزنية رسمية بنوع `'return'`.<br>2. عند وصول رصيد المنتج في السيارة إلى 0 (أو أقل)، يتم حذفه تلقائياً من جدول `vehicle_stock` سواء في الـ RPC أو في الـ Fallback مع زناد قاعدة بيانات `trg_vehicle_stock_delete_zero` وتنظيف السجلات الصفرية السابقة.<br>3. تحديث `listVehicleStock` في `CatalogRepository` لفلترة واستبعاد أي صنف رصيده صفر قطيعاً.<br>4. في صفحة مخزون السيارة للإدارة `AdminVehicleStockPage`: إضافة زر إرجاع للمخزن على كل صنف، وزر FAB عام «إرجاع للمخزن» مع نافذة لاختيار الصنف والكمية.<br>5. في صفحة المخزن العام `CentralStockPage`: إضافة خيار «إرجاع كمية من سيارة» في القائمة المنبثقة لكل صنف لاختيار السيارة الموزعة وإرجاع الكمية إلى المخزن العام فوراً.<br>6. في صفحة مخزون السيارة للمندوب `VehicleStockPage`: إضافة زر إرجاع سريع على كل صنف وزر إرجاع في الشريط العلوي (AppBar). |

---

## 16. بيانات مفتاح التوقيع (Android Keystore)

| الخاصية | القيمة |
|---|---|
| **مسار المفتاح** | `android/app/upload-keystore.jks` |
| **الملف الإعدادي** | `android/key.properties` (محمي في `.gitignore`) |
| **Alias** | `upload` |
| **Store Password** | `aljumlani2026` |
| **Key Password** | `aljumlani2026` |
| **النوع** | PKCS12 (RSA 2048-bit) |
| **الشهادة** | `CN=Aljumlani, OU=Masar, O=Aljumlani, L=Damascus, ST=Damascus, C=SY` |
| **الصلاحية** | 10,000 يوم (~27 سنة) |
| **ملف الـ APK النهائي** | `build/app/outputs/flutter-apk/app-release.apk` |

---

## 14. قواعد مهمة للمحرر

1. **لا تُضف منطق أدمن في صفحات المندوب والعكس** — الفصل تام.
2. **كل عملية تغيير مخزون** تمر عبر RPC وليس INSERT/UPDATE مباشر.
3. **`isAdmin`** يُستخرج من `currentProfileProvider` → `profile.isAdmin`.
4. **إعادة البناء** بعد تعديل أي provider: `ref.invalidate(providerName)`.
5. **الطباعة** تعمل عبر Bluetooth فقط — لا WiFi ولا USB.
6. **الخريطة** تعمل بدون API key (OpenStreetMap/flutter_map).
7. **الفواتير** تُطبع كصورة PNG بسبب دعم العربية (receipt_builder.dart).
8. **وقت تشغيل**: `dart run` من `D:\project\aljumlani`.
9. **عدم بناء التطبيق (APK) تلقائياً عند إنهاء المهام**: يُبنى التطبيق فقط عند طلب المستخدم ذلك صراحة.
