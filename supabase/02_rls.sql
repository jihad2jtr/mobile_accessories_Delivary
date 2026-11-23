-- ============================================================
--  مسار (Masar) — الملف 02 : أمان مستوى الصف (RLS) + دوال مساعدة
--  يُنفَّذ بعد 01_schema.sql
-- ============================================================
--  القواعد العامة:
--   • admin  : يدير كل بيانات الإدارة (قراءة + كتابة).
--   • distributor : يقرأ بياناته فقط.
--   • distributor يرى مخزون السيارة المُسندة إليه فقط.
--   • distributor يرى فواتيره فقط.
--   • distributor لا يكتب مباشرة إلى vehicle_stock / stock_movements
--     / central_stock / invoices / invoice_items — كل ذلك عبر RPC.
--   • الاعتماد والتحميل والإسناد : عبر دوال RPC فقط.
--   • لا يُستخدم service_role_key داخل تطبيق Flutter إطلاقاً.
-- ============================================================

-- ------------------------------------------------------------
-- دوال مساعدة (SECURITY DEFINER حتى لا تتأثر بـ RLS)
-- ------------------------------------------------------------
create or replace function public.current_profile_role()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((select p.role from public.profiles p where p.id = auth.uid()), 'anon');
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((select p.role = 'admin' from public.profiles p where p.id = auth.uid()), false);
$$;

-- كل السيارات المُسندة حالياً للمستخدم الحالي
create or replace function public.my_active_vehicle_ids()
returns setof uuid
language sql
stable
security definer
set search_path = public
as $$
  select a.vehicle_id
  from public.vehicle_assignments a
  where a.distributor_id = auth.uid()
    and a.status = 'active';
$$;

grant execute on function public.current_profile_role() to authenticated;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.my_active_vehicle_ids() to authenticated;


-- ============================================================
--  تفعيل RLS على كل الجداول
-- ============================================================
alter table public.profiles               enable row level security;
alter table public.vehicles               enable row level security;
alter table public.vehicle_assignments    enable row level security;
alter table public.routes                 enable row level security;
alter table public.products               enable row level security;
alter table public.central_stock          enable row level security;
alter table public.vehicle_stock          enable row level security;
alter table public.shops                  enable row level security;
alter table public.invoices               enable row level security;
alter table public.invoice_items          enable row level security;
alter table public.stock_movements        enable row level security;
alter table public.notifications          enable row level security;
alter table public.route_location_points  enable row level security;
alter table public.vehicle_live_locations enable row level security;


-- ============================================================
--  profiles
-- ============================================================
drop policy if exists p_profiles_select on public.profiles;
create policy p_profiles_select on public.profiles
for select to authenticated
using (id = auth.uid() or public.is_admin());

-- المندوب لا يستطيع تعديل ملفه مباشرة (خصوصاً الدور)
-- تعديل بياناته الشخصية يتم عبر RPC: update_my_profile
drop policy if exists p_profiles_update_admin on public.profiles;
create policy p_profiles_update_admin on public.profiles
for update to authenticated
using (public.is_admin())
with check (public.is_admin());


-- ============================================================
--  vehicles
-- ============================================================
drop policy if exists p_vehicles_select on public.vehicles;
create policy p_vehicles_select on public.vehicles
for select to authenticated
using (public.is_admin() or id in (select public.my_active_vehicle_ids()));

drop policy if exists p_vehicles_admin_all on public.vehicles;
create policy p_vehicles_admin_all on public.vehicles
for all to authenticated
using (public.is_admin())
with check (public.is_admin());


-- ============================================================
--  vehicle_assignments
-- ============================================================
drop policy if exists p_assignments_select on public.vehicle_assignments;
create policy p_assignments_select on public.vehicle_assignments
for select to authenticated
using (public.is_admin() or distributor_id = auth.uid());

drop policy if exists p_assignments_admin_all on public.vehicle_assignments;
create policy p_assignments_admin_all on public.vehicle_assignments
for all to authenticated
using (public.is_admin())
with check (public.is_admin());


-- ============================================================
--  routes
-- ============================================================
drop policy if exists p_routes_select on public.routes;
create policy p_routes_select on public.routes
for select to authenticated
using (public.is_admin() or distributor_id = auth.uid());

drop policy if exists p_routes_admin_all on public.routes;
create policy p_routes_admin_all on public.routes
for all to authenticated
using (public.is_admin())
with check (public.is_admin());


-- ============================================================
--  products  (التعريف متاح للجميع للقراءة، الكتابة للإدارة فقط)
--  ملاحظة: لا يحتوي هذا الجدول على أي كمية، فالكمية في
--          central_stock و vehicle_stock المنفصلين.
-- ============================================================
drop policy if exists p_products_select on public.products;
create policy p_products_select on public.products
for select to authenticated
using (true);

drop policy if exists p_products_admin_all on public.products;
create policy p_products_admin_all on public.products
for all to authenticated
using (public.is_admin())
with check (public.is_admin());


-- ============================================================
--  central_stock  (الإدارة فقط — المندوب لا يراها أبداً)
-- ============================================================
drop policy if exists p_central_stock_admin_all on public.central_stock;
create policy p_central_stock_admin_all on public.central_stock
for all to authenticated
using (public.is_admin())
with check (public.is_admin());


-- ============================================================
--  vehicle_stock
--  قراءة: الإدارة + المندوب صاحب السيارة المُسندة إليه
--  كتابة: الإدارة (والأفضل عبر RPC load_to_vehicle)
-- ============================================================
drop policy if exists p_vehicle_stock_select on public.vehicle_stock;
create policy p_vehicle_stock_select on public.vehicle_stock
for select to authenticated
using (public.is_admin() or vehicle_id in (select public.my_active_vehicle_ids()));

drop policy if exists p_vehicle_stock_admin_write on public.vehicle_stock;
create policy p_vehicle_stock_admin_write on public.vehicle_stock
for all to authenticated
using (public.is_admin())
with check (public.is_admin());


-- ============================================================
--  shops
-- ============================================================
drop policy if exists p_shops_select on public.shops;
create policy p_shops_select on public.shops
for select to authenticated
using (true);

drop policy if exists p_shops_insert on public.shops;
create policy p_shops_insert on public.shops
for insert to authenticated
with check (created_by = auth.uid());

drop policy if exists p_shops_update on public.shops;
create policy p_shops_update on public.shops
for update to authenticated
using (public.is_admin() or created_by = auth.uid())
with check (public.is_admin() or created_by = auth.uid());


-- ============================================================
--  invoices
--  لا يوجد أي سياسة INSERT أو DELETE: الإنشاء والتعديل عبر RPC فقط
--  (approve_invoice / save_invoice / mark_invoice_printed ...)
-- ============================================================
drop policy if exists p_invoices_select on public.invoices;
create policy p_invoices_select on public.invoices
for select to authenticated
using (public.is_admin() or distributor_id = auth.uid());

drop policy if exists p_invoices_update_admin on public.invoices;
create policy p_invoices_update_admin on public.invoices
for update to authenticated
using (public.is_admin())
with check (public.is_admin());


-- ============================================================
--  invoice_items
-- ============================================================
drop policy if exists p_invoice_items_select on public.invoice_items;
create policy p_invoice_items_select on public.invoice_items
for select to authenticated
using (
  exists (
    select 1 from public.invoices i
    where i.id = invoice_id
      and (public.is_admin() or i.distributor_id = auth.uid())
  )
);


-- ============================================================
--  stock_movements  (الإدارة فقط)
-- ============================================================
drop policy if exists p_stock_movements_select on public.stock_movements;
create policy p_stock_movements_select on public.stock_movements
for select to authenticated
using (public.is_admin());


-- ============================================================
--  notifications
-- ============================================================
drop policy if exists p_notifications_select on public.notifications;
create policy p_notifications_select on public.notifications
for select to authenticated
using (public.is_admin() or recipient_id = auth.uid());

drop policy if exists p_notifications_update on public.notifications;
create policy p_notifications_update on public.notifications
for update to authenticated
using (public.is_admin() or recipient_id = auth.uid())
with check (public.is_admin() or recipient_id = auth.uid());

drop policy if exists p_notifications_insert on public.notifications;
create policy p_notifications_insert on public.notifications
for insert to authenticated
with check (public.is_admin());


-- ============================================================
--  route_location_points
--  المندوب يرسل نقاطه أثناء رحلته المفتوحة فقط
-- ============================================================
drop policy if exists p_route_points_select on public.route_location_points;
create policy p_route_points_select on public.route_location_points
for select to authenticated
using (public.is_admin() or distributor_id = auth.uid());

drop policy if exists p_route_points_insert on public.route_location_points;
create policy p_route_points_insert on public.route_location_points
for insert to authenticated
with check (
  distributor_id = auth.uid()
  and exists (
    select 1 from public.routes r
    where r.id = route_id
      and r.distributor_id = auth.uid()
      and r.status = 'open'
  )
);


-- ============================================================
--  vehicle_live_locations
-- ============================================================
drop policy if exists p_live_locations_select on public.vehicle_live_locations;
create policy p_live_locations_select on public.vehicle_live_locations
for select to authenticated
using (public.is_admin() or distributor_id = auth.uid());

drop policy if exists p_live_locations_insert on public.vehicle_live_locations;
create policy p_live_locations_insert on public.vehicle_live_locations
for insert to authenticated
with check (
  distributor_id = auth.uid()
  and vehicle_id in (
    select a.vehicle_id from public.vehicle_assignments a
    where a.distributor_id = auth.uid() and a.status = 'active'
  )
);

drop policy if exists p_live_locations_update on public.vehicle_live_locations;
create policy p_live_locations_update on public.vehicle_live_locations
for update to authenticated
using (distributor_id = auth.uid())
with check (
  distributor_id = auth.uid()
  and vehicle_id in (
    select a.vehicle_id from public.vehicle_assignments a
    where a.distributor_id = auth.uid() and a.status = 'active'
  )
);

-- ============================================================
--  صلاحيات الجداول (GRANT) — مطلوبة وإلا ظهر:
--  «permission denied for table ...»
-- ============================================================
--  مهم: RLS يُفلتر الصفوف فقط، ولا يمنح صلاحية الوصول للجدول أصلاً.
--  نحن نمنح دور authenticated وحده — دور anon لا يصل إلى أي جدول.
-- ============================================================
grant usage on schema public to authenticated;

grant select, insert, update, delete
  on all tables in schema public
  to authenticated;

grant usage, select
  on all sequences in schema public
  to authenticated;

-- ============================================================
--  نهاية الملف 02
-- ============================================================
