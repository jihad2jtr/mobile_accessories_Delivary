-- ============================================================
--  مسار (Masar) — الملف 41 :
--    1) إشعارات عامة مع صور + تتبع القراءة لكل مستخدم
--    2) تخصيص خطوة الزيادة لمنتجات السيري (series_step_qty)
--    3) نظام الحسم المخصص لكل محل (عام + مخصص لكل منتج)
--    4) نظام عروض الكمية للمنتجات (product_quantity_offers)
--    5) نظام عروض إجمالي الفاتورة (invoice_threshold_offers)
--    6) تحديث دوال طلب الفاتورة واعتمادها لحساب الحسومات تلقائياً
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

-- ============================================================
--  1) الإشعارات العامة مع الصور وتتبع القراءة لكل مستخدم
-- ============================================================
alter table public.notifications
  add column if not exists image_url text;

create table if not exists public.notification_reads (
  notification_id bigint not null references public.notifications(id) on delete cascade,
  user_id         uuid not null references public.profiles(id) on delete cascade,
  read_at         timestamptz not null default now(),
  primary key (notification_id, user_id)
);

create index if not exists idx_notification_reads_user
  on public.notification_reads (user_id, notification_id);

alter table public.notification_reads enable row level security;

drop policy if exists p_notification_reads_select on public.notification_reads;
create policy p_notification_reads_select on public.notification_reads
for select to authenticated
using (user_id = (select auth.uid()) or public.is_admin());

drop policy if exists p_notification_reads_insert on public.notification_reads;
create policy p_notification_reads_insert on public.notification_reads
for insert to authenticated
with check (user_id = (select auth.uid()));

grant select, insert, delete on public.notification_reads to authenticated;

-- تحديث سياسة قراءة الإشعارات لتشمل الإشعارات العامة (recipient_id is null) حسب الدور
drop policy if exists p_notifications_select on public.notifications;
create policy p_notifications_select on public.notifications
for select to authenticated
using (
  public.is_admin()
  or recipient_id = (select auth.uid())
  or (
    recipient_id is null
    and (
      target_role = 'all'
      or target_role = public.current_profile_role()
    )
  )
);

-- دالة إرسال إشعار عام أو مخصص مع صورة (للإدارة فقط)
create or replace function public.admin_send_broadcast_notification(
  p_title        text,
  p_body         text,
  p_target_role  text default 'all',
  p_image_url    text default null,
  p_recipient_id uuid default null,
  p_data         jsonb default '{}'::jsonb
)
returns public.notifications
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row         public.notifications;
  v_target_role text := lower(coalesce(nullif(trim(p_target_role), ''), 'all'));
  v_img         text := nullif(trim(coalesce(p_image_url, '')), '');
  v_payload     jsonb := coalesce(p_data, '{}'::jsonb);
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;

  if trim(coalesce(p_title, '')) = '' then
    raise exception 'يرجى إدخال عنوان الإشعار';
  end if;

  if p_recipient_id is not null then
    select role into v_target_role
      from public.profiles
     where id = p_recipient_id;
    if v_target_role is null then
      raise exception 'المستخدم المستهدف غير موجود';
    end if;
  elsif v_target_role not in ('all', 'customer', 'distributor', 'admin') then
    raise exception 'الفئة المستهدفة غير صالحة';
  end if;

  if v_img is not null then
    v_payload := v_payload || jsonb_build_object('image_url', v_img);
  end if;
  v_payload := v_payload || jsonb_build_object(
    'kind', case when p_recipient_id is null then 'broadcast' else 'private_admin_message' end
  );

  insert into public.notifications (
    target_role,
    recipient_id,
    type,
    title,
    body,
    image_url,
    data
  ) values (
    v_target_role,
    p_recipient_id,
    case when p_recipient_id is null then 'broadcast' else 'admin_message' end,
    trim(p_title),
    nullif(trim(coalesce(p_body, '')), ''),
    v_img,
    v_payload
  )
  returning * into v_row;

  return v_row;
end;
$$;

revoke all on function public.admin_send_broadcast_notification(text, text, text, text, uuid, jsonb) from public;
grant execute on function public.admin_send_broadcast_notification(text, text, text, text, uuid, jsonb) to authenticated;

-- دالة جلب إشعارات المستخدم الحالي مع حالة القراءة الفردية للإشعارات العامة
create or replace function public.list_my_notifications(
  p_only_unread boolean default false,
  p_limit       integer default 100
)
returns table (
  id           bigint,
  target_role  text,
  recipient_id uuid,
  type         text,
  title        text,
  body         text,
  image_url    text,
  data         jsonb,
  is_read      boolean,
  created_at   timestamptz
)
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid  uuid := auth.uid();
  v_role text;
begin
  if v_uid is null then
    return;
  end if;

  select p.role into v_role from public.profiles p where p.id = v_uid;

  return query
  select
    n.id,
    n.target_role,
    n.recipient_id,
    n.type,
    n.title,
    n.body,
    coalesce(n.image_url, n.data->>'image_url') as image_url,
    n.data,
    case
      when n.recipient_id is null then (nr.user_id is not null)
      else (n.is_read or nr.user_id is not null)
    end as is_read,
    n.created_at
  from public.notifications n
  left join public.notification_reads nr
    on nr.notification_id = n.id
   and nr.user_id = v_uid
  where (
    n.recipient_id = v_uid
    or (n.recipient_id is null and (n.target_role = 'all' or n.target_role = v_role))
    or (v_role = 'admin' and n.target_role = 'admin' and n.recipient_id is null)
  )
    and (
      not p_only_unread
      or (
        case
          when n.recipient_id is null then (nr.user_id is null)
          else (not n.is_read and nr.user_id is null)
        end
      )
    )
  order by n.created_at desc
  limit greatest(coalesce(p_limit, 100), 1);
end;
$$;

revoke all on function public.list_my_notifications(boolean, integer) from public;
grant execute on function public.list_my_notifications(boolean, integer) to authenticated;

create or replace function public.get_my_unread_notifications_count()
returns integer
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  v_role  text;
  v_count integer := 0;
begin
  if v_uid is null then
    return 0;
  end if;

  select p.role into v_role from public.profiles p where p.id = v_uid;

  select count(*)::integer into v_count
  from public.notifications n
  left join public.notification_reads nr
    on nr.notification_id = n.id
   and nr.user_id = v_uid
  where (
    n.recipient_id = v_uid
    or (n.recipient_id is null and (n.target_role = 'all' or n.target_role = v_role))
    or (v_role = 'admin' and n.target_role = 'admin' and n.recipient_id is null)
  )
    and (
      case
        when n.recipient_id is null then (nr.user_id is null)
        else (not n.is_read and nr.user_id is null)
      end
    );

  return coalesce(v_count, 0);
end;
$$;

revoke all on function public.get_my_unread_notifications_count() from public;
grant execute on function public.get_my_unread_notifications_count() to authenticated;

create or replace function public.mark_my_notification_read(p_notification_id bigint)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    return;
  end if;

  insert into public.notification_reads (notification_id, user_id)
  values (p_notification_id, v_uid)
  on conflict (notification_id, user_id) do nothing;

  update public.notifications
     set is_read = true
   where id = p_notification_id
     and recipient_id = v_uid;
end;
$$;

revoke all on function public.mark_my_notification_read(bigint) from public;
grant execute on function public.mark_my_notification_read(bigint) to authenticated;

create or replace function public.mark_all_my_notifications_read()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid  uuid := auth.uid();
  v_role text;
begin
  if v_uid is null then
    return;
  end if;

  select p.role into v_role from public.profiles p where p.id = v_uid;

  insert into public.notification_reads (notification_id, user_id)
  select n.id, v_uid
    from public.notifications n
   where n.recipient_id = v_uid
      or (n.recipient_id is null and (n.target_role = 'all' or n.target_role = v_role))
      or (v_role = 'admin' and n.target_role = 'admin' and n.recipient_id is null)
  on conflict (notification_id, user_id) do nothing;

  update public.notifications
     set is_read = true
   where recipient_id = v_uid
     and is_read = false;
end;
$$;

revoke all on function public.mark_all_my_notifications_read() from public;
grant execute on function public.mark_all_my_notifications_read() to authenticated;


-- ============================================================
--  2) تخصيص خطوة السيري في المنتجات (series_step_qty)
-- ============================================================
alter table public.products
  add column if not exists series_step_qty integer not null default 10;

alter table public.products
  drop constraint if exists products_series_step_qty_check;

alter table public.products
  add constraint products_series_step_qty_check check (series_step_qty >= 1);

comment on column public.products.series_step_qty is
  'عدد القطع المضافة في كل ضغطة لمنتجات السيري (الافتراضي 10، قابل للتخصيص من الإدارة)';


-- ============================================================
--  3) نظام الحسم المخصص لكل محل (حسم عام + حسومات/أسعار منتجات مخصصة)
-- ============================================================
alter table public.shops
  add column if not exists discount_type text not null default 'none',
  add column if not exists discount_value numeric(12, 2) not null default 0,
  add column if not exists discount_note text;

alter table public.shops
  drop constraint if exists shops_discount_type_check;
alter table public.shops
  add constraint shops_discount_type_check
  check (discount_type in ('none', 'percent', 'fixed'));

alter table public.shops
  drop constraint if exists shops_discount_value_check;
alter table public.shops
  add constraint shops_discount_value_check
  check (discount_value >= 0);

create or replace function public.admin_update_shop_discount(
  p_shop_id        uuid,
  p_discount_type  text,
  p_discount_value numeric,
  p_discount_note  text default null
)
returns public.shops
language plpgsql
security definer
set search_path = public
as $$
declare
  v_type text := lower(coalesce(nullif(trim(p_discount_type), ''), 'none'));
  v_val  numeric(12, 2) := greatest(coalesce(p_discount_value, 0), 0);
  v_row  public.shops;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: تعديل حسم المحل للإدارة فقط';
  end if;

  if v_type not in ('none', 'percent', 'fixed') then
    raise exception 'نوع الحسم غير صالح';
  end if;

  if v_type = 'none' then
    v_val := 0;
  elsif v_type = 'percent' and v_val > 100 then
    raise exception 'نسبة الحسم لا يمكن أن تتجاوز 100%%';
  end if;

  update public.shops
     set discount_type  = v_type,
         discount_value = v_val,
         discount_note  = nullif(trim(coalesce(p_discount_note, '')), ''),
         updated_at     = now()
   where id = p_shop_id
   returning * into v_row;

  if v_row.id is null then
    raise exception 'المحل غير موجود';
  end if;

  return v_row;
end;
$$;

revoke all on function public.admin_update_shop_discount(uuid, text, numeric, text) from public;
grant execute on function public.admin_update_shop_discount(uuid, text, numeric, text) to authenticated;

-- حسومات/أسعار مخصصة لمنتجات معينة لكل محل
create table if not exists public.shop_product_discounts (
  id             uuid primary key default gen_random_uuid(),
  shop_id        uuid not null references public.shops(id) on delete cascade,
  product_id     uuid not null references public.products(id) on delete cascade,
  discount_type  text not null check (discount_type in ('fixed_price', 'percent', 'fixed_amount')),
  discount_value numeric(12, 2) not null check (discount_value >= 0),
  is_active      boolean not null default true,
  note           text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (shop_id, product_id)
);

drop trigger if exists trg_shop_product_discounts_updated_at on public.shop_product_discounts;
create trigger trg_shop_product_discounts_updated_at
before update on public.shop_product_discounts
for each row execute function public.set_updated_at();

create index if not exists idx_shop_product_discounts_shop
  on public.shop_product_discounts (shop_id, is_active);
create index if not exists idx_shop_product_discounts_product
  on public.shop_product_discounts (product_id);

alter table public.shop_product_discounts enable row level security;

drop policy if exists p_shop_product_discounts_select on public.shop_product_discounts;
create policy p_shop_product_discounts_select on public.shop_product_discounts
for select to authenticated
using (
  public.is_admin()
  or public.current_profile_role() = 'distributor'
  or exists (
    select 1 from public.profiles p
     where p.id = (select auth.uid())
       and p.shop_id = shop_product_discounts.shop_id
  )
);

drop policy if exists p_shop_product_discounts_admin_all on public.shop_product_discounts;
create policy p_shop_product_discounts_admin_all on public.shop_product_discounts
for all to authenticated
using (public.is_admin())
with check (public.is_admin());

grant select, insert, update, delete on public.shop_product_discounts to authenticated;


-- ============================================================
--  4) نظام عروض الكمية للمنتجات (حسم على العدد)
--     مثال: وصلة سعرها 1$ ← عند طلب 100 تصبح 0.90$
-- ============================================================
create table if not exists public.product_quantity_offers (
  id             uuid primary key default gen_random_uuid(),
  product_id     uuid not null references public.products(id) on delete cascade,
  min_quantity   integer not null check (min_quantity >= 1),
  discount_type  text not null check (discount_type in ('fixed_price', 'percent', 'fixed_amount')),
  discount_value numeric(12, 2) not null check (discount_value >= 0),
  title          text,
  is_active      boolean not null default true,
  created_by     uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (product_id, min_quantity)
);

drop trigger if exists trg_product_quantity_offers_updated_at on public.product_quantity_offers;
create trigger trg_product_quantity_offers_updated_at
before update on public.product_quantity_offers
for each row execute function public.set_updated_at();

create index if not exists idx_product_qty_offers_lookup
  on public.product_quantity_offers (product_id, is_active, min_quantity);

alter table public.product_quantity_offers enable row level security;

drop policy if exists p_product_qty_offers_select on public.product_quantity_offers;
create policy p_product_qty_offers_select on public.product_quantity_offers
for select to authenticated
using (is_active = true or public.is_admin());

drop policy if exists p_product_qty_offers_admin_all on public.product_quantity_offers;
create policy p_product_qty_offers_admin_all on public.product_quantity_offers
for all to authenticated
using (public.is_admin())
with check (public.is_admin());

grant select, insert, update, delete on public.product_quantity_offers to authenticated;


-- ============================================================
--  5) نظام عروض إجمالي الفاتورة (إذا وصلت الفاتورة رقماً معيناً لها حسم)
-- ============================================================
create table if not exists public.invoice_threshold_offers (
  id                uuid primary key default gen_random_uuid(),
  title             text not null,
  min_invoice_total numeric(14, 2) not null check (min_invoice_total > 0),
  discount_type     text not null check (discount_type in ('fixed_amount', 'percent')),
  discount_value    numeric(12, 2) not null check (discount_value > 0),
  is_active         boolean not null default true,
  created_by        uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

drop trigger if exists trg_invoice_threshold_offers_updated_at on public.invoice_threshold_offers;
create trigger trg_invoice_threshold_offers_updated_at
before update on public.invoice_threshold_offers
for each row execute function public.set_updated_at();

create index if not exists idx_invoice_threshold_offers_active
  on public.invoice_threshold_offers (is_active, min_invoice_total);

alter table public.invoice_threshold_offers enable row level security;

drop policy if exists p_invoice_threshold_offers_select on public.invoice_threshold_offers;
create policy p_invoice_threshold_offers_select on public.invoice_threshold_offers
for select to authenticated
using (is_active = true or public.is_admin());

drop policy if exists p_invoice_threshold_offers_admin_all on public.invoice_threshold_offers;
create policy p_invoice_threshold_offers_admin_all on public.invoice_threshold_offers
for all to authenticated
using (public.is_admin())
with check (public.is_admin());

grant select, insert, update, delete on public.invoice_threshold_offers to authenticated;


-- ============================================================
--  6) تخزين الحسم على طلبات الفواتير + دوال التسعير التلقائي بالخادم
-- ============================================================
alter table public.invoice_requests
  add column if not exists discount_amount numeric(14, 2) not null default 0,
  add column if not exists discount_summary text;

create or replace function public.compute_effective_unit_price(
  p_product_id uuid,
  p_shop_id    uuid,
  p_qty        integer
)
returns numeric
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_prod      public.products;
  v_base      numeric(14, 2);
  v_best      numeric(14, 2);
  v_qty_offer public.product_quantity_offers;
  v_shop_disc public.shop_product_discounts;
  v_candidate numeric(14, 2);
begin
  select * into v_prod from public.products where id = p_product_id;
  if v_prod.id is null then
    return 0;
  end if;

  v_base := case
    when v_prod.discount_price is not null
     and v_prod.discount_price > 0
     and v_prod.discount_price < v_prod.default_price
    then v_prod.discount_price
    else v_prod.default_price
  end;
  v_best := v_base;

  -- عرض الكمية (أعلى شريحة محققة)
  select * into v_qty_offer
    from public.product_quantity_offers
   where product_id = p_product_id
     and is_active = true
     and min_quantity <= greatest(coalesce(p_qty, 1), 1)
   order by min_quantity desc
   limit 1;

  if v_qty_offer.id is not null then
    v_candidate := case v_qty_offer.discount_type
      when 'fixed_price'  then greatest(v_qty_offer.discount_value, 0)
      when 'percent'      then round(v_base * (1 - least(v_qty_offer.discount_value, 100) / 100.0), 2)
      when 'fixed_amount' then greatest(v_base - v_qty_offer.discount_value, 0)
      else v_base
    end;
    if v_candidate < v_best then
      v_best := v_candidate;
    end if;
  end if;

  -- سعر أو حسم مخصص لهذا المحل على هذا المنتج
  if p_shop_id is not null then
    select * into v_shop_disc
      from public.shop_product_discounts
     where shop_id = p_shop_id
       and product_id = p_product_id
       and is_active = true
     limit 1;

    if v_shop_disc.id is not null then
      v_candidate := case v_shop_disc.discount_type
        when 'fixed_price'  then greatest(v_shop_disc.discount_value, 0)
        when 'percent'      then round(v_best * (1 - least(v_shop_disc.discount_value, 100) / 100.0), 2)
        when 'fixed_amount' then greatest(v_best - v_shop_disc.discount_value, 0)
        else v_best
      end;
      if v_candidate < v_best then
        v_best := v_candidate;
      end if;
    end if;
  end if;

  return greatest(round(v_best, 2), 0);
end;
$$;

revoke all on function public.compute_effective_unit_price(uuid, uuid, integer) from public;
grant execute on function public.compute_effective_unit_price(uuid, uuid, integer) to authenticated;

-- دالة مساعدة لحساب حسم إجمالي الفاتورة (عرض إجمالي الفاتورة + حسم المحل العام)
create or replace function public.compute_order_level_discount(
  p_shop_id  uuid,
  p_subtotal numeric
)
returns table (
  discount_amount  numeric,
  discount_summary text
)
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_sub         numeric(14, 2) := greatest(coalesce(p_subtotal, 0), 0);
  v_inv_offer   public.invoice_threshold_offers;
  v_shop        public.shops;
  v_inv_disc    numeric(14, 2) := 0;
  v_shop_disc   numeric(14, 2) := 0;
  v_total_disc  numeric(14, 2) := 0;
  v_parts       text[] := array[]::text[];
begin
  if v_sub <= 0 then
    return query select 0::numeric(14,2), null::text;
    return;
  end if;

  -- عرض إجمالي الفاتورة (أعلى شريحة محققة)
  select * into v_inv_offer
    from public.invoice_threshold_offers
   where is_active = true
     and min_invoice_total <= v_sub
   order by min_invoice_total desc
   limit 1;

  if v_inv_offer.id is not null then
    v_inv_disc := case v_inv_offer.discount_type
      when 'percent'      then round(v_sub * least(v_inv_offer.discount_value, 100) / 100.0, 2)
      when 'fixed_amount' then least(v_inv_offer.discount_value, v_sub)
      else 0
    end;
    if v_inv_disc > 0 then
      v_parts := array_append(v_parts, v_inv_offer.title || ': -' || v_inv_disc::text);
    end if;
  end if;

  -- حسم المحل العام (يطبق على المبلغ بعد عرض الفاتورة)
  if p_shop_id is not null then
    select * into v_shop from public.shops where id = p_shop_id;
    if v_shop.id is not null and v_shop.discount_type <> 'none' and v_shop.discount_value > 0 then
      v_shop_disc := case v_shop.discount_type
        when 'percent' then round(greatest(v_sub - v_inv_disc, 0) * least(v_shop.discount_value, 100) / 100.0, 2)
        when 'fixed'   then least(v_shop.discount_value, greatest(v_sub - v_inv_disc, 0))
        else 0
      end;
      if v_shop_disc > 0 then
        v_parts := array_append(
          v_parts,
          'حسم مخصص للمحل' ||
            case when v_shop.discount_type = 'percent' then ' (' || v_shop.discount_value::text || '%)' else '' end ||
            ': -' || v_shop_disc::text
        );
      end if;
    end if;
  end if;

  v_total_disc := least(round(v_inv_disc + v_shop_disc, 2), v_sub);

  return query select
    v_total_disc,
    case when array_length(v_parts, 1) > 0 then array_to_string(v_parts, ' · ') else null end;
end;
$$;

revoke all on function public.compute_order_level_discount(uuid, numeric) from public;
grant execute on function public.compute_order_level_discount(uuid, numeric) to authenticated;

-- تحديث customer_request_invoice لاستخدام التسعير الذكي وحفظ الحسم
create or replace function public.customer_request_invoice(
  p_items jsonb,
  p_notes text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile    public.profiles;
  v_shop       public.shops;
  v_line       public.distribution_lines;
  v_has_trip   boolean := false;
  v_dist_id    uuid;
  v_request_id uuid;
  v_item       jsonb;
  v_product    public.products;
  v_qty        integer;
  v_unit_price numeric(14, 2);
  v_subtotal   numeric(14, 2) := 0;
  v_disc_amt   numeric(14, 2) := 0;
  v_disc_sum   text;
  v_count      integer := 0;
begin
  select * into v_profile from public.profiles where id = auth.uid();
  if v_profile.id is null or v_profile.role <> 'customer' then
    raise exception 'غير مصرح: هذه العملية للعملاء فقط';
  end if;
  if v_profile.block_orders then
    raise exception 'تم حظرك من إرسال الطلبات، يرجى التواصل مع الإدارة';
  end if;
  if v_profile.shop_id is null then
    raise exception 'حسابك غير مرتبط بمحل بعد — تواصل مع الإدارة';
  end if;

  select * into v_shop from public.shops where id = v_profile.shop_id;
  if v_shop.line_id is not null then
    select * into v_line from public.distribution_lines where id = v_shop.line_id;
  end if;

  if v_line.id is not null and v_line.is_active and v_line.vehicle_id is not null then
    v_has_trip := true;
    select a.distributor_id into v_dist_id
    from public.vehicle_assignments a
    where a.vehicle_id = v_line.vehicle_id
      and a.status = 'active'
    limit 1;
  end if;

  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'اختر صنفاً واحداً على الأقل';
  end if;

  insert into public.invoice_requests (
    shop_id,
    customer_id,
    line_id,
    vehicle_id,
    distributor_id,
    status,
    notes
  ) values (
    v_shop.id,
    auth.uid(),
    case when v_has_trip then v_line.id else null end,
    case when v_has_trip then v_line.vehicle_id else null end,
    case when v_has_trip then v_dist_id else null end,
    'pending',
    nullif(trim(p_notes), '')
  )
  returning id into v_request_id;

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := coalesce((v_item->>'quantity')::integer, 0);
    if v_qty <= 0 then
      raise exception 'الكمية يجب أن تكون أكبر من صفر';
    end if;

    select * into v_product from public.products where id = (v_item->>'product_id')::uuid;
    if v_product.id is null then
      raise exception 'أحد الأصناف غير موجود';
    end if;

    v_unit_price := public.compute_effective_unit_price(v_product.id, v_shop.id, v_qty);
    v_subtotal := v_subtotal + round(v_qty * v_unit_price, 2);

    insert into public.invoice_request_items (
      request_id, product_id, product_name, quantity, unit_price
    ) values (
      v_request_id, v_product.id, v_product.name, v_qty, v_unit_price
    );
    v_count := v_count + 1;
  end loop;

  select d.discount_amount, d.discount_summary
    into v_disc_amt, v_disc_sum
    from public.compute_order_level_discount(v_shop.id, v_subtotal) d;

  update public.invoice_requests
     set discount_amount  = coalesce(v_disc_amt, 0),
         discount_summary = v_disc_sum
   where id = v_request_id;

  if v_has_trip and v_dist_id is not null then
    insert into public.notifications (
      target_role, recipient_id, type, title, body, data
    ) values (
      'distributor',
      v_dist_id,
      'invoice_request',
      'طلب فاتورة جديد من ' || v_shop.name,
      'طلب العميل إنشاء فاتورة تحتوي على ' || v_count || ' أصناف',
      jsonb_build_object(
        'request_id', v_request_id,
        'shop_id', v_shop.id,
        'shop_name', v_shop.name,
        'line_id', v_line.id
      )
    );
  else
    insert into public.notifications (
      target_role, recipient_id, type, title, body, data
    ) values (
      'admin',
      null,
      'invoice_request',
      'طلب فاتورة جديد للإدارة من ' || v_shop.name,
      'طلب العميل إنشاء فاتورة من المخزون العام (' || v_count || ' أصناف)',
      jsonb_build_object(
        'request_id', v_request_id,
        'shop_id', v_shop.id,
        'shop_name', v_shop.name
      )
    );
  end if;

  return v_request_id;
end;
$$;

-- تحديث customer_update_invoice_request لاستخدام التسعير الذكي أيضاً
create or replace function public.customer_update_invoice_request(
  p_request_id uuid,
  p_items      jsonb,
  p_notes      text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req        public.invoice_requests;
  v_item       jsonb;
  v_qty        integer;
  v_product    public.products;
  v_unit_price numeric(14, 2);
  v_subtotal   numeric(14, 2) := 0;
  v_disc_amt   numeric(14, 2) := 0;
  v_disc_sum   text;
begin
  select * into v_req from public.invoice_requests where id = p_request_id;
  if v_req.id is null then
    raise exception 'الطلب غير موجود';
  end if;

  if v_req.customer_id <> auth.uid() then
    raise exception 'غير مصرح';
  end if;

  if v_req.status <> 'pending' then
    raise exception 'لا يمكن تعديل الطلب بعد قبوله أو معالجته';
  end if;

  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'يجب أن يحتوي الطلب على صنف واحد على الأقل';
  end if;

  delete from public.invoice_request_items where request_id = p_request_id;

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := coalesce((v_item->>'quantity')::integer, 0);
    if v_qty <= 0 then
      raise exception 'الكمية يجب أن تكون أكبر من صفر';
    end if;

    select * into v_product from public.products where id = (v_item->>'product_id')::uuid;
    if v_product.id is null then
      raise exception 'أحد الأصناف غير موجود';
    end if;

    v_unit_price := public.compute_effective_unit_price(v_product.id, v_req.shop_id, v_qty);
    v_subtotal := v_subtotal + round(v_qty * v_unit_price, 2);

    insert into public.invoice_request_items (
      request_id, product_id, product_name, quantity, unit_price
    ) values (
      p_request_id, v_product.id, v_product.name, v_qty, v_unit_price
    );
  end loop;

  select d.discount_amount, d.discount_summary
    into v_disc_amt, v_disc_sum
    from public.compute_order_level_discount(v_req.shop_id, v_subtotal) d;

  update public.invoice_requests
     set notes            = nullif(trim(coalesce(p_notes, '')), ''),
         discount_amount  = coalesce(v_disc_amt, 0),
         discount_summary = v_disc_sum,
         updated_at       = now()
   where id = p_request_id;
end;
$$;

-- تحديث admin_convert_invoice_request لترحيل الحسم المحسوب إلى الفاتورة المعتمدة
create or replace function public.admin_convert_invoice_request(
  p_request_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req        public.invoice_requests;
  v_item       public.invoice_request_items;
  v_cs_qty     integer;
  v_subtotal   numeric(14, 2) := 0;
  v_discount   numeric(14, 2) := 0;
  v_total      numeric(14, 2) := 0;
  v_invoice_id uuid;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;

  select * into v_req from public.invoice_requests where id = p_request_id for update;
  if v_req.id is null then
    raise exception 'الطلب غير موجود';
  end if;
  if v_req.status <> 'pending' then
    raise exception 'تمت معالجة هذا الطلب مسبقاً';
  end if;

  for v_item in
    select * from public.invoice_request_items where request_id = v_req.id
  loop
    select quantity into v_cs_qty
      from public.central_stock
     where product_id = v_item.product_id
     for update;

    if coalesce(v_cs_qty, 0) < v_item.quantity then
      raise exception 'الكمية غير كافية في المخزون العام للصنف: %', v_item.product_name;
    end if;

    v_subtotal := v_subtotal + round(v_item.quantity * v_item.unit_price, 2);
  end loop;

  v_discount := least(greatest(coalesce(v_req.discount_amount, 0), 0), v_subtotal);
  v_total := round(v_subtotal - v_discount, 2);

  insert into public.invoices (
    shop_id,
    distributor_id,
    status,
    subtotal,
    discount,
    total,
    payment_status,
    paid_amount,
    notes
  ) values (
    v_req.shop_id,
    auth.uid(),
    'draft',
    v_subtotal,
    v_discount,
    v_total,
    'unpaid',
    0,
    concat_ws(E'\n', v_req.notes, case when v_req.discount_summary is not null then 'الحسومات: ' || v_req.discount_summary else null end)
  )
  returning id into v_invoice_id;

  for v_item in
    select * from public.invoice_request_items where request_id = v_req.id
  loop
    insert into public.invoice_items (
      invoice_id, product_id, product_name, quantity, unit_price
    ) values (
      v_invoice_id,
      v_item.product_id,
      v_item.product_name,
      v_item.quantity,
      v_item.unit_price
    );

    update public.central_stock
       set quantity = quantity - v_item.quantity,
           updated_at = now()
     where product_id = v_item.product_id
    returning quantity into v_cs_qty;

    insert into public.stock_movements (
      movement_type, product_id, quantity, invoice_id, central_stock_after, note, created_by
    ) values (
      'sale', v_item.product_id, -v_item.quantity, v_invoice_id, v_cs_qty,
      'اعتماد طلب عميل من المخزون العام', auth.uid()
    );
  end loop;

  update public.invoices
     set status = 'approved',
         approved_at = now(),
         updated_at = now()
   where id = v_invoice_id;

  update public.invoice_requests
     set status = 'converted',
         invoice_id = v_invoice_id,
         updated_at = now()
   where id = v_req.id;

  insert into public.notifications (
    target_role, recipient_id, type, title, body, data
  ) values (
    'customer',
    v_req.customer_id,
    'invoice_request_converted',
    'تم اعتماد فاتورتك من الإدارة',
    'تم تجهيز الفاتورة من المخزون العام ويمكنك الآن تتبع حالتها أو طباعتها بصيغة PDF.',
    jsonb_build_object(
      'request_id', v_req.id,
      'invoice_id', v_invoice_id
    )
  );

  return v_invoice_id;
end;
$$;

grant execute on function public.admin_convert_invoice_request(uuid) to authenticated;
