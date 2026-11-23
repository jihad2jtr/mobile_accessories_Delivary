-- ============================================================
--  مسار (Masar) — الملف 01 : مخطط قاعدة البيانات (Schema)
--  Supabase / PostgreSQL
--  ترتيب التنفيذ الإلزامي:  01 → 02 → 03 → 04
--  نفّذ كل ملف كاملاً داخل  Supabase → SQL Editor
-- ============================================================

create extension if not exists pgcrypto;

-- ------------------------------------------------------------
-- دالة عامة لتحديث عمود updated_at تلقائياً
-- ------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;


-- ============================================================
-- 1) profiles : ملفات المستخدمين (admin / distributor)
--    لا تُنشأ من التطبيق مباشرة، بل عبر Trigger على auth.users
-- ============================================================
create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  full_name   text not null default '',
  phone       text,
  role        text not null default 'distributor'
              check (role in ('admin','distributor')),
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();


-- ============================================================
-- 2) vehicles : سيارات التوزيع
-- ============================================================
create table if not exists public.vehicles (
  id            uuid primary key default gen_random_uuid(),
  name          text not null,
  plate_number  text not null unique,
  model         text,
  capacity_note text,
  is_active     boolean not null default true,
  notes         text,
  created_by    uuid references public.profiles(id),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

drop trigger if exists trg_vehicles_updated_at on public.vehicles;
create trigger trg_vehicles_updated_at
before update on public.vehicles
for each row execute function public.set_updated_at();


-- ============================================================
-- 3) vehicle_assignments : إسناد سيارة إلى مندوب
--    - المندوب يمكن أن يقود أكثر من سيارة عبر الزمن (رحلات مختلفة)
--    - السيارة يمكن أن يعمل عليها أكثر من مندوب عبر الزمن
--    - لا يوجد إسنادان نشطان لنفس السيارة أو لنفس المندوب في آن واحد
-- ============================================================
create table if not exists public.vehicle_assignments (
  id             uuid primary key default gen_random_uuid(),
  vehicle_id     uuid not null references public.vehicles(id) on delete cascade,
  distributor_id uuid not null references public.profiles(id) on delete cascade,
  assigned_at    timestamptz not null default now(),
  unassigned_at  timestamptz,
  status         text not null default 'active' check (status in ('active','ended')),
  notes          text,
  created_by     uuid references public.profiles(id),
  created_at     timestamptz not null default now()
);

create unique index if not exists uq_active_assignment_per_vehicle
  on public.vehicle_assignments (vehicle_id) where status = 'active';
create unique index if not exists uq_active_assignment_per_distributor
  on public.vehicle_assignments (distributor_id) where status = 'active';
create index if not exists idx_assignments_distributor
  on public.vehicle_assignments (distributor_id, status);


-- ============================================================
-- 4) routes : رحلات التوزيع
-- ============================================================
create table if not exists public.routes (
  id             uuid primary key default gen_random_uuid(),
  name           text,
  vehicle_id     uuid not null references public.vehicles(id) on delete cascade,
  distributor_id uuid not null references public.profiles(id) on delete cascade,
  assignment_id  uuid references public.vehicle_assignments(id) on delete set null,
  started_at     timestamptz not null default now(),
  ended_at       timestamptz,
  status         text not null default 'open' check (status in ('open','closed')),
  start_odometer integer,
  end_odometer   integer,
  notes          text,
  created_by     uuid references public.profiles(id),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

drop trigger if exists trg_routes_updated_at on public.routes;
create trigger trg_routes_updated_at
before update on public.routes
for each row execute function public.set_updated_at();

create unique index if not exists uq_open_route_per_vehicle
  on public.routes (vehicle_id) where status = 'open';
create unique index if not exists uq_open_route_per_distributor
  on public.routes (distributor_id) where status = 'open';
create index if not exists idx_routes_distributor
  on public.routes (distributor_id, status);


-- ============================================================
-- 5) products : تعريف المنتجات (تعريف فقط، بدون أي كميات)
-- ============================================================
create table if not exists public.products (
  id            uuid primary key default gen_random_uuid(),
  name          text not null,
  sku           text unique,
  category      text,
  default_price numeric(14,2) not null default 0 check (default_price >= 0),
  min_stock     integer not null default 0 check (min_stock >= 0),
  is_active     boolean not null default true,
  notes         text,
  created_by    uuid references public.profiles(id),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

drop trigger if exists trg_products_updated_at on public.products;
create trigger trg_products_updated_at
before update on public.products
for each row execute function public.set_updated_at();


-- ============================================================
-- 6) central_stock : كمية المخزن العام (منفصلة عن التعريف)
-- ============================================================
create table if not exists public.central_stock (
  product_id uuid primary key references public.products(id) on delete cascade,
  quantity   integer not null default 0 check (quantity >= 0),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_central_stock_updated_at on public.central_stock;
create trigger trg_central_stock_updated_at
before update on public.central_stock
for each row execute function public.set_updated_at();


-- ============================================================
-- 7) vehicle_stock : كمية المنتج داخل سيارة معينة
-- ============================================================
create table if not exists public.vehicle_stock (
  id         uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null references public.vehicles(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  quantity   integer not null default 0 check (quantity >= 0),
  updated_at timestamptz not null default now(),
  unique (vehicle_id, product_id)
);

drop trigger if exists trg_vehicle_stock_updated_at on public.vehicle_stock;
create trigger trg_vehicle_stock_updated_at
before update on public.vehicle_stock
for each row execute function public.set_updated_at();

create index if not exists idx_vehicle_stock_vehicle
  on public.vehicle_stock (vehicle_id);


-- ============================================================
-- 8) shops : المحلات مع مواقع GPS والديون
-- ============================================================
create table if not exists public.shops (
  id             uuid primary key default gen_random_uuid(),
  name           text not null,
  contact_name   text,
  phone          text,
  address        text,
  area           text,
  latitude       double precision,
  longitude      double precision,
  previous_debt  numeric(14,2) not null default 0 check (previous_debt >= 0),
  debt_note      text,
  notes          text,
  created_by     uuid references public.profiles(id),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

drop trigger if exists trg_shops_updated_at on public.shops;
create trigger trg_shops_updated_at
before update on public.shops
for each row execute function public.set_updated_at();

create index if not exists idx_shops_name on public.shops (name);


-- ============================================================
-- 9) invoices : الفواتير
--    الحالات: draft / approved / printed / sent_to_admin /
--             reviewed / cancelled / partially_returned
-- ============================================================
create table if not exists public.invoices (
  id               uuid primary key default gen_random_uuid(),
  invoice_number   bigint generated by default as identity,
  route_id         uuid references public.routes(id) on delete set null,
  vehicle_id       uuid references public.vehicles(id) on delete set null,
  distributor_id   uuid not null references public.profiles(id) on delete restrict,
  shop_id          uuid not null references public.shops(id) on delete restrict,
  status           text not null default 'draft'
                   check (status in ('draft','approved','printed','sent_to_admin','reviewed','cancelled','partially_returned')),
  subtotal         numeric(14,2) not null default 0 check (subtotal >= 0),
  discount         numeric(14,2) not null default 0 check (discount >= 0),
  total            numeric(14,2) not null default 0 check (total >= 0),
  payment_status   text not null default 'unpaid' check (payment_status in ('unpaid','partial','paid')),
  paid_amount      numeric(14,2) not null default 0 check (paid_amount >= 0),
  remaining_amount numeric(14,2) generated always as (greatest(total - paid_amount, 0)) stored,
  notes            text,
  review_note      text,
  approved_at      timestamptz,
  printed_at       timestamptz,
  print_count      integer not null default 0,
  last_print_error text,
  reviewed_at      timestamptz,
  reviewed_by      uuid references public.profiles(id),
  cancelled_at     timestamptz,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  -- الإجمالي يُحسب دائماً: subtotal - discount
  constraint chk_invoice_total_consistency check (total = subtotal - discount),
  -- قواعد الدفع: unpaid=0 / partial=جزئي / paid=كامل، ولا يتجاوز الإجمالي
  constraint chk_invoice_payment check (
    paid_amount <= total
    and (
      (payment_status = 'unpaid'  and paid_amount = 0) or
      (payment_status = 'partial' and paid_amount > 0 and paid_amount < total) or
      (payment_status = 'paid'    and paid_amount = total)
    )
  )
);

drop trigger if exists trg_invoices_updated_at on public.invoices;
create trigger trg_invoices_updated_at
before update on public.invoices
for each row execute function public.set_updated_at();

create index if not exists idx_invoices_distributor
  on public.invoices (distributor_id, status);
create index if not exists idx_invoices_shop on public.invoices (shop_id);
create index if not exists idx_invoices_route on public.invoices (route_id);


-- ============================================================
-- 10) invoice_items : أصناف الفاتورة (مع لقطة اسم/سعر وقت البيع)
-- ============================================================
create table if not exists public.invoice_items (
  id           uuid primary key default gen_random_uuid(),
  invoice_id   uuid not null references public.invoices(id) on delete cascade,
  product_id   uuid references public.products(id) on delete set null,
  product_name text not null,
  sku          text,
  quantity     integer not null check (quantity > 0),
  unit_price   numeric(14,2) not null check (unit_price >= 0),
  line_total   numeric(14,2) generated always as (round(quantity * unit_price, 2)) stored,
  created_at   timestamptz not null default now()
);

create index if not exists idx_invoice_items_invoice
  on public.invoice_items (invoice_id);


-- ============================================================
-- 11) stock_movements : سجل حركات المخزون (مصدر الحقيقة للتدقيق)
-- ============================================================
create table if not exists public.stock_movements (
  id                  bigint generated by default as identity primary key,
  movement_type       text not null
                      check (movement_type in ('central_receipt','adjustment','load_to_vehicle','sale','return','vehicle_adjustment')),
  product_id          uuid not null references public.products(id) on delete cascade,
  product_name        text,
  quantity            integer not null,          -- موجب = إدخال ، سالب = إخراج
  vehicle_id          uuid references public.vehicles(id) on delete set null,
  route_id            uuid references public.routes(id) on delete set null,
  invoice_id          uuid references public.invoices(id) on delete set null,
  central_stock_after integer,
  vehicle_stock_after integer,
  note                text,
  created_by          uuid references public.profiles(id),
  created_at          timestamptz not null default now()
);

create index if not exists idx_stock_movements_created
  on public.stock_movements (created_at desc);
create index if not exists idx_stock_movements_product
  on public.stock_movements (product_id, created_at desc);


-- ============================================================
-- 12) notifications : الإشعارات (داخلية + لحظية)
-- ============================================================
create table if not exists public.notifications (
  id           bigint generated by default as identity primary key,
  target_role  text not null default 'admin' check (target_role in ('admin','distributor')),
  recipient_id uuid references public.profiles(id) on delete cascade,
  type         text not null default 'info',
  title        text not null,
  body         text,
  data         jsonb not null default '{}'::jsonb,
  is_read      boolean not null default false,
  created_at   timestamptz not null default now()
);

create index if not exists idx_notifications_recipient
  on public.notifications (recipient_id, is_read, created_at desc);
create index if not exists idx_notifications_role
  on public.notifications (target_role, is_read, created_at desc);


-- ============================================================
-- 13) route_location_points : نقاط مسار الرحلة (سجل تاريخي)
-- ============================================================
create table if not exists public.route_location_points (
  id             bigint generated by default as identity primary key,
  route_id       uuid not null references public.routes(id) on delete cascade,
  vehicle_id     uuid not null references public.vehicles(id) on delete cascade,
  distributor_id uuid not null references public.profiles(id) on delete cascade,
  latitude       double precision not null,
  longitude      double precision not null,
  accuracy       double precision,
  speed          double precision,
  heading        double precision,
  recorded_at    timestamptz not null default now()
);

create index if not exists idx_route_points_route
  on public.route_location_points (route_id, recorded_at desc);


-- ============================================================
-- 14) vehicle_live_locations : آخر موقع معروف لكل سيارة (لحظي)
-- ============================================================
create table if not exists public.vehicle_live_locations (
  vehicle_id     uuid primary key references public.vehicles(id) on delete cascade,
  route_id       uuid references public.routes(id) on delete set null,
  distributor_id uuid references public.profiles(id) on delete set null,
  latitude       double precision not null,
  longitude      double precision not null,
  accuracy       double precision,
  speed          double precision,
  heading        double precision,
  updated_at     timestamptz not null default now()
);

-- ============================================================
-- 15) expenses : المصروفات (المندوبين وسيارات التوزيع)
-- ============================================================
create table if not exists public.expenses (
  id             uuid primary key default gen_random_uuid(),
  distributor_id uuid not null references public.profiles(id) on delete cascade,
  vehicle_id     uuid references public.vehicles(id) on delete set null,
  route_id       uuid references public.routes(id) on delete set null,
  category       text not null default 'other' check (category in ('fuel', 'maintenance', 'food', 'wash', 'other')),
  title          text not null,
  amount         numeric(14,2) not null check (amount > 0),
  notes          text,
  expense_date   date not null default current_date,
  created_at     timestamptz not null default now()
);

create index if not exists idx_expenses_distributor on public.expenses(distributor_id, expense_date desc);
create index if not exists idx_expenses_date on public.expenses(expense_date desc);
create index if not exists idx_expenses_vehicle on public.expenses(vehicle_id);
create index if not exists idx_expenses_route on public.expenses(route_id);

-- ============================================================
--  نهاية الملف 01
-- ============================================================
