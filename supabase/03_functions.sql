-- ============================================================
--  مسار (Masar) — الملف 03 : دوال RPC والمشغّلات (Triggers)
--  يُنفَّذ بعد 02_rls.sql
-- ============================================================
--  كل عملية حساسة تُنفَّذ هنا داخل Transaction واحدة:
--   • استلام مخزن عام        admin_receive_central_stock
--   • تعديل المخزن العام     admin_adjust_central_stock
--   • تحميل إلى سيارة        admin_load_to_vehicle
--   • إسناد سيارة لمندوب     admin_assign_vehicle
--   • إنهاء الإسناد          admin_end_assignment
--   • فتح/إغلاق رحلة         admin_open_route / admin_close_route
--   • حفظ مسودة الفاتورة     save_invoice
--   • اعتماد الفاتورة        approve_invoice   ← ذرية بالكامل
--   • إلغاء الفاتورة         cancel_invoice
--   • الطباعة والمراجعة      mark_invoice_printed / admin_review_invoice
--   • دفع نقاط GPS           push_location_point
-- ============================================================

-- ============================================================
--  1) إنشاء الملف الشخصي تلقائياً عند تسجيل مستخدم جديد
--     الدور الافتراضي = distributor (ترقية الإدارة يدوية/عبر RPC)
-- ============================================================
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, phone, role, is_active)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data->>'full_name', ''),
             split_part(coalesce(new.email, 'مستخدم'), '@', 1)),
    nullif(new.raw_user_meta_data->>'phone', ''),
    'distributor',
    true
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();


-- ============================================================
--  2) حماية الفواتير: منع تعديل الأصناف بعد الاعتماد
-- ============================================================
create or replace function public.guard_invoice_items_write()
returns trigger
language plpgsql
as $$
declare
  v_status text;
  v_invoice_id uuid;
begin
  v_invoice_id := case when tg_op = 'DELETE' then old.invoice_id else new.invoice_id end;
  select status into v_status from public.invoices where id = v_invoice_id;
  if v_status is not null and v_status <> 'draft' then
    raise exception 'لا يمكن تعديل أصناف فاتورة بحالة «%» — التعديل مسموح للمسودات فقط', v_status;
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_guard_invoice_items on public.invoice_items;
create trigger trg_guard_invoice_items
before insert or update or delete on public.invoice_items
for each row execute function public.guard_invoice_items_write();

-- منع تعديل القيم المالية للفاتورة بعد الاعتماد
create or replace function public.guard_invoice_financial_update()
returns trigger
language plpgsql
as $$
begin
  if old.status <> 'draft' then
    if new.subtotal        is distinct from old.subtotal
       or new.discount     is distinct from old.discount
       or new.total        is distinct from old.total
       or new.paid_amount  is distinct from old.paid_amount
       or new.payment_status is distinct from old.payment_status
       or new.shop_id      is distinct from old.shop_id
       or new.distributor_id is distinct from old.distributor_id then
      raise exception 'لا يمكن تعديل القيم المالية للفاتورة بعد اعتمادها (الحالة: «%»)', old.status;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_guard_invoice_financial on public.invoices;
create trigger trg_guard_invoice_financial
before update on public.invoices
for each row execute function public.guard_invoice_financial_update();


-- ============================================================
--  3) تعديل الملف الشخصي (للمستخدم نفسه فقط)
-- ============================================================
create or replace function public.update_my_profile(
  p_full_name text,
  p_phone     text
)
returns public.profiles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.profiles;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول';
  end if;
  update public.profiles
     set full_name = coalesce(nullif(p_full_name, ''), full_name),
         phone     = p_phone
   where id = auth.uid()
   returning * into v_row;
  return v_row;
end;
$$;


-- ============================================================
--  4) إدارة المستخدمين (الإدارة فقط)
-- ============================================================
create or replace function public.admin_set_user_role(
  p_user_id uuid,
  p_role    text
)
returns public.profiles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.profiles;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;
  if p_role not in ('admin', 'distributor') then
    raise exception 'دور غير صالح: %', p_role;
  end if;
  update public.profiles set role = p_role where id = p_user_id
  returning * into v_row;
  if v_row.id is null then
    raise exception 'المستخدم غير موجود';
  end if;
  return v_row;
end;
$$;

create or replace function public.admin_set_user_active(
  p_user_id   uuid,
  p_is_active boolean
)
returns public.profiles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.profiles;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;
  update public.profiles set is_active = p_is_active where id = p_user_id
  returning * into v_row;
  if v_row.id is null then
    raise exception 'المستخدم غير موجود';
  end if;
  return v_row;
end;
$$;


-- ============================================================
--  5) المخزن العام — استلام بضاعة / تعديل
-- ============================================================
create or replace function public.admin_receive_central_stock(
  p_product_id    uuid,
  p_quantity      integer,
  p_note          text default null,
  p_movement_type text default 'central_receipt'
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_prod public.products;
  v_cur  integer;
  v_new  integer;
  v_type text;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: إضافة الكميات للمخزن العام من صلاحية الإدارة فقط';
  end if;
  if p_quantity is null or p_quantity <= 0 then
    raise exception 'الكمية يجب أن تكون أكبر من صفر';
  end if;

  select * into v_prod from public.products where id = p_product_id;
  if not found then
    raise exception 'المنتج غير موجود';
  end if;

  v_type := case when p_movement_type = 'adjustment' then 'adjustment' else 'central_receipt' end;

  insert into public.central_stock (product_id, quantity)
  values (p_product_id, 0)
  on conflict (product_id) do nothing;

  select quantity into v_cur from public.central_stock
   where product_id = p_product_id for update;

  v_new := v_cur + p_quantity;

  update public.central_stock
     set quantity = v_new, updated_at = now()
   where product_id = p_product_id;

  insert into public.stock_movements
    (movement_type, product_id, product_name, quantity, central_stock_after, note, created_by)
  values
    (v_type, p_product_id, v_prod.name, p_quantity, v_new, p_note, auth.uid());

  return jsonb_build_object('ok', true, 'central_stock', v_new);
end;
$$;

create or replace function public.admin_adjust_central_stock(
  p_product_id  uuid,
  p_new_quantity integer,
  p_note        text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_prod public.products;
  v_cur  integer;
  v_diff integer;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: تعديل المخزن العام من صلاحية الإدارة فقط';
  end if;
  if p_new_quantity is null or p_new_quantity < 0 then
    raise exception 'الكمية الجديدة لا يمكن أن تكون سالبة';
  end if;

  select * into v_prod from public.products where id = p_product_id;
  if not found then
    raise exception 'المنتج غير موجود';
  end if;

  insert into public.central_stock (product_id, quantity)
  values (p_product_id, 0)
  on conflict (product_id) do nothing;

  select quantity into v_cur from public.central_stock
   where product_id = p_product_id for update;

  v_diff := p_new_quantity - v_cur;

  update public.central_stock
     set quantity = p_new_quantity, updated_at = now()
   where product_id = p_product_id;

  insert into public.stock_movements
    (movement_type, product_id, product_name, quantity, central_stock_after, note, created_by)
  values
    ('adjustment', p_product_id, v_prod.name, v_diff, p_new_quantity, p_note, auth.uid());

  return jsonb_build_object('ok', true, 'central_stock', p_new_quantity, 'difference', v_diff);
end;
$$;


-- ============================================================
--  6) تحميل كمية من المخزن العام إلى سيارة (ذرية)
-- ============================================================
create or replace function public.admin_load_to_vehicle(
  p_vehicle_id uuid,
  p_product_id uuid,
  p_quantity   integer,
  p_note       text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_prod         public.products;
  v_central      integer;
  v_new_central  integer;
  v_new_vehicle  integer;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: تحميل المخزون إلى السيارة من صلاحية الإدارة فقط';
  end if;
  if p_quantity is null or p_quantity <= 0 then
    raise exception 'الكمية يجب أن تكون أكبر من صفر';
  end if;
  if not exists (select 1 from public.vehicles where id = p_vehicle_id) then
    raise exception 'السيارة غير موجودة';
  end if;

  select * into v_prod from public.products where id = p_product_id;
  if not found then
    raise exception 'المنتج غير موجود';
  end if;

  insert into public.central_stock (product_id, quantity)
  values (p_product_id, 0)
  on conflict (product_id) do nothing;

  -- قفل صف المخزن العام لمنع التسابق
  select quantity into v_central from public.central_stock
   where product_id = p_product_id for update;

  if v_central < p_quantity then
    raise exception 'الكمية غير متوفرة في المخزن العام (المتوفر: %، المطلوب: %)', v_central, p_quantity;
  end if;

  v_new_central := v_central - p_quantity;

  update public.central_stock
     set quantity = v_new_central, updated_at = now()
   where product_id = p_product_id;

  insert into public.vehicle_stock (vehicle_id, product_id, quantity)
  values (p_vehicle_id, p_product_id, p_quantity)
  on conflict (vehicle_id, product_id)
  do update set quantity = public.vehicle_stock.quantity + excluded.quantity,
                updated_at = now()
  returning quantity into v_new_vehicle;

  insert into public.stock_movements
    (movement_type, product_id, product_name, quantity, vehicle_id,
     central_stock_after, vehicle_stock_after, note, created_by)
  values
    ('load_to_vehicle', p_product_id, v_prod.name, -p_quantity, p_vehicle_id,
     v_new_central, v_new_vehicle, p_note, auth.uid());

  return jsonb_build_object(
    'ok', true,
    'central_stock', v_new_central,
    'vehicle_stock', v_new_vehicle
  );
end;
$$;


-- ============================================================
--  7) إسناد سيارة إلى مندوب / إنهاء الإسناد
-- ============================================================
create or replace function public.admin_assign_vehicle(
  p_vehicle_id     uuid,
  p_distributor_id uuid,
  p_notes          text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: إسناد السيارات من صلاحية الإدارة فقط';
  end if;
  if not exists (select 1 from public.vehicles where id = p_vehicle_id) then
    raise exception 'السيارة غير موجودة';
  end if;
  if not exists (select 1 from public.profiles where id = p_distributor_id) then
    raise exception 'المندوب غير موجود';
  end if;

  -- لا يُسمح بتغيير الإسناد أثناء وجود رحلة مفتوحة
  if exists (select 1 from public.routes where vehicle_id = p_vehicle_id and status = 'open') then
    raise exception 'يوجد رحلة مفتوحة على هذه السيارة، أغلقها قبل تغيير الإسناد';
  end if;
  if exists (select 1 from public.routes where distributor_id = p_distributor_id and status = 'open') then
    raise exception 'المندوب لديه رحلة مفتوحة، أغلقها قبل تغيير الإسناد';
  end if;

  -- إنهاء الإسناد النشط السابق لنفس السيارة
  update public.vehicle_assignments
     set status = 'ended', unassigned_at = now()
   where vehicle_id = p_vehicle_id and status = 'active';

  -- إنهاء الإسناد النشط السابق لنفس المندوب (سيارة واحدة نشطة في آن واحد)
  update public.vehicle_assignments
     set status = 'ended', unassigned_at = now()
   where distributor_id = p_distributor_id and status = 'active';

  insert into public.vehicle_assignments
    (vehicle_id, distributor_id, status, notes, created_by)
  values
    (p_vehicle_id, p_distributor_id, 'active', p_notes, auth.uid())
  returning id into v_id;

  return v_id;
end;
$$;

create or replace function public.admin_end_assignment(
  p_assignment_id uuid,
  p_notes         text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.vehicle_assignments;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: إنهاء الإسناد من صلاحية الإدارة فقط';
  end if;

  select * into v_row from public.vehicle_assignments
   where id = p_assignment_id for update;
  if not found then
    raise exception 'الإسناد غير موجود';
  end if;
  if v_row.status <> 'active' then
    raise exception 'هذا الإسناد منتهٍ مسبقاً';
  end if;
  if exists (select 1 from public.routes where vehicle_id = v_row.vehicle_id and status = 'open') then
    raise exception 'يوجد رحلة مفتوحة على هذه السيارة، أغلقها أولاً';
  end if;

  update public.vehicle_assignments
     set status = 'ended',
         unassigned_at = now(),
         notes = coalesce(p_notes, notes)
   where id = p_assignment_id;

  return jsonb_build_object('ok', true);
end;
$$;


-- ============================================================
--  8) فتح وإغلاق الرحلات
-- ============================================================
create or replace function public.admin_open_route(
  p_vehicle_id     uuid,
  p_name           text default null,
  p_start_odometer integer default null,
  p_notes          text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_assign public.vehicle_assignments;
  v_route_id uuid;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: فتح الرحلات من صلاحية الإدارة فقط';
  end if;

  select * into v_assign from public.vehicle_assignments
   where vehicle_id = p_vehicle_id and status = 'active';
  if not found then
    raise exception 'السيارة غير مسندة إلى أي مندوب حالياً';
  end if;

  if exists (select 1 from public.routes where vehicle_id = p_vehicle_id and status = 'open') then
    raise exception 'توجد رحلة مفتوحة بالفعل لنفس السيارة';
  end if;
  if exists (select 1 from public.routes where distributor_id = v_assign.distributor_id and status = 'open') then
    raise exception 'المندوب لديه رحلة مفتوحة بالفعل';
  end if;

  insert into public.routes
    (name, vehicle_id, distributor_id, assignment_id, status, start_odometer, notes, created_by, started_at)
  values
    (coalesce(nullif(p_name, ''), 'رحلة ' || to_char(now(), 'YYYY-MM-DD HH24:MI')),
     p_vehicle_id, v_assign.distributor_id, v_assign.id, 'open',
     p_start_odometer, p_notes, auth.uid(), now())
  returning id into v_route_id;

  insert into public.notifications (target_role, recipient_id, type, title, body, data)
  values ('distributor', v_assign.distributor_id, 'route_opened',
          'تم فتح رحلة جديدة',
          'تم فتح رحلة جديدة على السيارة المُسندة إليك',
          jsonb_build_object('route_id', v_route_id, 'vehicle_id', p_vehicle_id));

  return v_route_id;
end;
$$;

create or replace function public.admin_close_route(
  p_route_id     uuid,
  p_end_odometer integer default null,
  p_notes        text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_route public.routes;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: إغلاق الرحلات من صلاحية الإدارة فقط';
  end if;

  select * into v_route from public.routes where id = p_route_id for update;
  if not found then
    raise exception 'الرحلة غير موجودة';
  end if;
  if v_route.status <> 'open' then
    raise exception 'الرحلة مغلقة مسبقاً';
  end if;
  if exists (select 1 from public.invoices where route_id = p_route_id and status = 'draft') then
    raise exception 'توجد فواتير مسودة في هذه الرحلة، اعتمدها أو ألغها أولاً';
  end if;

  update public.routes
     set status = 'closed',
         ended_at = now(),
         end_odometer = p_end_odometer,
         notes = coalesce(p_notes, notes)
   where id = p_route_id;

  -- إنهاء التتبع اللحظي لهذه الرحلة
  update public.vehicle_live_locations
     set route_id = null
   where route_id = p_route_id;

  return jsonb_build_object('ok', true);
end;
$$;


-- ============================================================
--  8-ب) بدء وإنهاء الرحلة من قِبل المندوب
-- ============================================================
create or replace function public.distributor_start_route(
  p_start_odometer integer default null,
  p_notes          text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_assign   public.vehicle_assignments;
  v_route_id uuid;
begin
  select * into v_assign
    from public.vehicle_assignments
   where distributor_id = auth.uid() and status = 'active'
   limit 1;

  if not found then
    raise exception 'لا توجد سيارة مُسندة إليك حالياً. يرجى مراجعة الإدارة لإسناد سيارة أولاً';
  end if;

  if exists (select 1 from public.routes where distributor_id = auth.uid() and status = 'open') then
    raise exception 'لديك رحلة مفتوحة بالفعل';
  end if;

  if exists (select 1 from public.routes where vehicle_id = v_assign.vehicle_id and status = 'open') then
    raise exception 'توجد رحلة مفتوحة بالفعل لهذه السيارة';
  end if;

  insert into public.routes
    (name, vehicle_id, distributor_id, assignment_id, status, start_odometer, notes, created_by, started_at)
  values
    ('رحلة ' || to_char(now(), 'YYYY-MM-DD HH24:MI'),
     v_assign.vehicle_id, auth.uid(), v_assign.id, 'open',
     p_start_odometer, p_notes, auth.uid(), now())
  returning id into v_route_id;

  insert into public.notifications (target_role, type, title, body, data)
  values ('admin', 'route_started',
          'بدء رحلة توزيع جديدة',
          'قام المندوب ببدء رحلة توزيع جديدة على السيارة',
          jsonb_build_object('route_id', v_route_id, 'distributor_id', auth.uid(), 'vehicle_id', v_assign.vehicle_id));

  return v_route_id;
end;
$$;

create or replace function public.distributor_end_route(
  p_end_odometer integer default null,
  p_notes        text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_route public.routes;
begin
  select * into v_route
    from public.routes
   where distributor_id = auth.uid() and status = 'open'
   for update;

  if not found then
    raise exception 'لا توجد رحلة مفتوحة لإنهائها';
  end if;

  if exists (select 1 from public.invoices where route_id = v_route.id and status = 'draft') then
    raise exception 'توجد فواتير مسودة في هذه الرحلة، يرجى اعتمادها أو حذفها قبل إنهاء الرحلة';
  end if;

  update public.routes
     set status = 'closed',
         ended_at = now(),
         end_odometer = p_end_odometer,
         notes = coalesce(p_notes, notes)
   where id = v_route.id;

  -- إنهاء التتبع اللحظي لهذه الرحلة
  update public.vehicle_live_locations
     set route_id = null
   where route_id = v_route.id;

  insert into public.notifications (target_role, type, title, body, data)
  values ('admin', 'route_ended',
          'انتهاء رحلة توزيع',
          'أنهى المندوب رحلة التوزيع',
          jsonb_build_object('route_id', v_route.id, 'distributor_id', auth.uid(), 'vehicle_id', v_route.vehicle_id));

  return jsonb_build_object('ok', true, 'route_id', v_route.id);
end;
$$;


-- ============================================================
--  9) حفظ مسودة الفاتورة (إنشاء أو تعديل) — ذرية
-- ============================================================
create or replace function public.save_invoice(
  p_invoice_id     uuid,
  p_shop_id        uuid,
  p_route_id       uuid,
  p_discount       numeric,
  p_payment_status text,
  p_paid_amount    numeric,
  p_notes          text,
  p_items          jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid        uuid := auth.uid();
  v_route      public.routes;
  v_inv        public.invoices;
  v_subtotal   numeric(14,2) := 0;
  v_total      numeric(14,2) := 0;
  v_paid       numeric(14,2) := coalesce(p_paid_amount, 0);
  v_discount   numeric(14,2) := coalesce(p_discount, 0);
  v_status     text;
  v_item       jsonb;
  v_pid        uuid;
  v_qty        integer;
  v_price      numeric(14,2);
  v_prod       public.products;
  v_vehicle_qty integer;
  v_count      integer := 0;
  v_new_id     uuid;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;
  if p_shop_id is null then
    raise exception 'يجب اختيار المحل';
  end if;
  if not exists (select 1 from public.shops where id = p_shop_id) then
    raise exception 'المحل غير موجود';
  end if;

  select * into v_route from public.routes where id = p_route_id;
  if not found then
    raise exception 'الرحلة غير موجودة';
  end if;
  if v_route.status <> 'open' then
    raise exception 'لا يمكن إنشاء فاتورة على رحلة مغلقة';
  end if;
  if not public.is_admin() and v_route.distributor_id <> v_uid then
    raise exception 'هذه الرحلة لا تخصك';
  end if;

  -- إنشاء أو جلب الفاتورة
  if p_invoice_id is null then
    insert into public.invoices
      (route_id, vehicle_id, distributor_id, shop_id, status)
    values
      (p_route_id, v_route.vehicle_id, v_route.distributor_id, p_shop_id, 'draft')
    returning * into v_inv;
  else
    select * into v_inv from public.invoices where id = p_invoice_id for update;
    if not found then
      raise exception 'الفاتورة غير موجودة';
    end if;
    if v_inv.status <> 'draft' then
      raise exception 'لا يمكن تعديل فاتورة بحالة «%» — التعديل متاح للمسودات فقط', v_inv.status;
    end if;
    if not public.is_admin() and v_inv.distributor_id <> v_uid then
      raise exception 'هذه الفاتورة لا تخصك';
    end if;
    if v_inv.route_id is distinct from p_route_id then
      raise exception 'لا يمكن تغيير رحلة الفاتورة بعد إنشائها';
    end if;
  end if;

  -- إعادة بناء الأصناف
  delete from public.invoice_items where invoice_id = v_inv.id;

  for v_item in select * from jsonb_array_elements(coalesce(p_items, '[]'::jsonb)) loop
    v_pid   := (v_item->>'product_id')::uuid;
    v_qty   := coalesce((v_item->>'quantity')::integer, 0);
    v_price := coalesce((v_item->>'unit_price')::numeric, 0);

    if v_pid is null then
      raise exception 'منتج غير صالح في الأصناف';
    end if;
    if v_qty <= 0 then
      raise exception 'الكمية يجب أن تكون أكبر من صفر';
    end if;
    if v_price < 0 then
      raise exception 'سعر الوحدة لا يمكن أن يكون سالباً';
    end if;

    select * into v_prod from public.products where id = v_pid;
    if not found then
      raise exception 'المنتج غير موجود';
    end if;

    -- منع بيع كمية أكبر من المتوفر في السيارة
    select quantity into v_vehicle_qty
      from public.vehicle_stock
     where vehicle_id = v_inv.vehicle_id and product_id = v_pid;
    v_vehicle_qty := coalesce(v_vehicle_qty, 0);
    if v_vehicle_qty < v_qty then
      raise exception 'الكمية المطلوبة من «%» غير متوفرة في السيارة (المتوفر: %، المطلوب: %)',
        v_prod.name, v_vehicle_qty, v_qty;
    end if;

    insert into public.invoice_items
      (invoice_id, product_id, product_name, sku, quantity, unit_price)
    values
      (v_inv.id, v_pid, v_prod.name, v_prod.sku, v_qty, v_price);

    v_subtotal := v_subtotal + round(v_qty * v_price, 2);
    v_count := v_count + 1;
  end loop;

  if v_count = 0 then
    raise exception 'أضف منتجاً واحداً على الأقل';
  end if;
  if v_discount < 0 then
    raise exception 'الخصم لا يمكن أن يكون سالباً';
  end if;
  if v_discount > v_subtotal then
    raise exception 'الخصم (%) أكبر من المجموع الفرعي (%)', v_discount, v_subtotal;
  end if;

  v_total := round(v_subtotal - v_discount, 2);

  -- اشتقاق حالة الدفع بشكل متسق مع قيود الجدول
  if v_total = 0 then
    v_status := case when p_payment_status = 'paid' then 'paid' else 'unpaid' end;
    v_paid := 0;
  elsif v_paid < 0 then
    raise exception 'المبلغ المدفوع لا يمكن أن يكون سالباً';
  elsif v_paid > v_total then
    raise exception 'المبلغ المدفوع (%) أكبر من الإجمالي (%)', v_paid, v_total;
  elsif v_paid = 0 then
    v_status := 'unpaid';
  elsif v_paid >= v_total then
    v_status := 'paid';
    v_paid := v_total;
  else
    v_status := 'partial';
  end if;

  update public.invoices
     set shop_id        = p_shop_id,
         subtotal       = v_subtotal,
         discount       = v_discount,
         total          = v_total,
         payment_status = v_status,
         paid_amount    = v_paid,
         notes          = p_notes
   where id = v_inv.id
  returning id into v_new_id;

  return v_new_id;
end;
$$;


-- ============================================================
-- 10) اعتماد الفاتورة — العملية الذرية الأهم
-- ============================================================
create or replace function public.approve_invoice(
  p_invoice_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_inv        public.invoices;
  v_item       record;
  v_stock      integer;
  v_new_stock  integer;
  v_shop_name  text;
  v_items_cnt  integer;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  -- 1) قفل الفاتورة
  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then
    raise exception 'الفاتورة غير موجودة';
  end if;

  -- 2) التحقق من الصلاحية
  if not public.is_admin() and v_inv.distributor_id <> auth.uid() then
    raise exception 'غير مصرح: هذه الفاتورة لا تخصك';
  end if;

  -- 3) التحقق من أن الحالة مسودة
  if v_inv.status <> 'draft' then
    raise exception 'لا يمكن اعتماد فاتورة بحالة «%»', v_inv.status;
  end if;

  -- 4) التحقق من وجود رحلة مفتوحة
  if v_inv.route_id is null
     or not exists (select 1 from public.routes
                     where id = v_inv.route_id and status = 'open') then
    raise exception 'الفاتورة غير مرتبطة برحلة مفتوحة';
  end if;

  -- 5) التحقق من وجود أصناف
  select count(*) into v_items_cnt from public.invoice_items where invoice_id = p_invoice_id;
  if v_items_cnt = 0 then
    raise exception 'الفاتورة لا تحتوي على أي أصناف';
  end if;

  -- 6) التحقق من أرصدة مخزون السيارة (قفل الصفوف)
  for v_item in
    select ii.product_id, ii.product_name, ii.quantity
      from public.invoice_items ii
     where ii.invoice_id = p_invoice_id
     order by ii.product_id
  loop
    select quantity into v_stock
      from public.vehicle_stock
     where vehicle_id = v_inv.vehicle_id
       and product_id = v_item.product_id
     for update;
    v_stock := coalesce(v_stock, 0);
    if v_stock < v_item.quantity then
      raise exception 'الكمية غير متوفرة للمنتج «%» (المتوفر: %، المطلوب: %)',
        v_item.product_name, v_stock, v_item.quantity;
    end if;
  end loop;

  -- 7) الخصم من مخزون السيارة + تسجيل حركات البيع
  for v_item in
    select ii.product_id, ii.product_name, ii.quantity
      from public.invoice_items ii
     where ii.invoice_id = p_invoice_id
     order by ii.product_id
  loop
    update public.vehicle_stock
       set quantity = quantity - v_item.quantity,
           updated_at = now()
     where vehicle_id = v_inv.vehicle_id
       and product_id = v_item.product_id
    returning quantity into v_new_stock;

    insert into public.stock_movements
      (movement_type, product_id, product_name, quantity, vehicle_id,
       route_id, invoice_id, vehicle_stock_after, note, created_by)
    values
      ('sale', v_item.product_id, v_item.product_name, -v_item.quantity, v_inv.vehicle_id,
       v_inv.route_id, v_inv.id, v_new_stock, 'بيع بالفاتورة', auth.uid());
  end loop;

  -- 8) تحديث حالة الفاتورة
  update public.invoices
     set status = 'approved',
         approved_at = now()
   where id = p_invoice_id;

  -- 9) إشعار الإدارة
  select name into v_shop_name from public.shops where id = v_inv.shop_id;

  insert into public.notifications (target_role, recipient_id, type, title, body, data)
  values ('admin', null, 'invoice_approved',
          'فاتورة جديدة بانتظار المراجعة',
          'تم اعتماد فاتورة للمحل «' || coalesce(v_shop_name, '-') || '» بقيمة ' || v_inv.total::text,
          jsonb_build_object(
            'invoice_id', v_inv.id,
            'invoice_number', v_inv.invoice_number,
            'shop_id', v_inv.shop_id,
            'distributor_id', v_inv.distributor_id,
            'total', v_inv.total
          ));

  return jsonb_build_object(
    'ok', true,
    'invoice_id', v_inv.id,
    'invoice_number', v_inv.invoice_number,
    'status', 'approved'
  );
end;
$$;


-- ============================================================
-- 11) إلغاء الفاتورة
--     • المندوب: مسوداته فقط.
--     • الإدارة: أي فاتورة (مع إرجاع الكميات للسيارة إن كانت معتمدة).
-- ============================================================
create or replace function public.cancel_invoice(
  p_invoice_id uuid,
  p_reason     text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_inv  public.invoices;
  v_item record;
  v_new_stock integer;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then
    raise exception 'الفاتورة غير موجودة';
  end if;
  if v_inv.status = 'cancelled' then
    raise exception 'الفاتورة ملغاة مسبقاً';
  end if;

  if not public.is_admin() then
    if v_inv.distributor_id <> auth.uid() then
      raise exception 'غير مصرح: هذه الفاتورة لا تخصك';
    end if;
    if v_inv.status <> 'draft' then
      raise exception 'لا يمكن إلغاء فاتورة معتمدة — راجع الإدارة';
    end if;
  else
    -- إرجاع الكميات إلى مخزون السيارة عند إلغاء فاتورة معتمدة
    if v_inv.status <> 'draft' then
      for v_item in
        select ii.product_id, ii.product_name, ii.quantity
          from public.invoice_items ii
         where ii.invoice_id = p_invoice_id and ii.product_id is not null
      loop
        insert into public.vehicle_stock (vehicle_id, product_id, quantity)
        values (v_inv.vehicle_id, v_item.product_id, v_item.quantity)
        on conflict (vehicle_id, product_id)
        do update set quantity = public.vehicle_stock.quantity + excluded.quantity,
                      updated_at = now()
        returning quantity into v_new_stock;

        insert into public.stock_movements
          (movement_type, product_id, product_name, quantity, vehicle_id,
           route_id, invoice_id, vehicle_stock_after, note, created_by)
        values
          ('return', v_item.product_id, v_item.product_name, v_item.quantity, v_inv.vehicle_id,
           v_inv.route_id, v_inv.id, v_new_stock, 'إلغاء فاتورة وإرجاع الكميات', auth.uid());
      end loop;
    end if;
  end if;

  update public.invoices
     set status = 'cancelled',
         cancelled_at = now(),
         review_note = coalesce(p_reason, review_note)
   where id = p_invoice_id;

  insert into public.notifications (target_role, recipient_id, type, title, body, data)
  values (
    case when public.is_admin() then 'distributor' else 'admin' end,
    case when public.is_admin() then v_inv.distributor_id else null end,
    'invoice_cancelled',
    'تم إلغاء فاتورة',
    'أُلغيت الفاتورة رقم ' || coalesce(v_inv.invoice_number::text, '-'),
    jsonb_build_object('invoice_id', v_inv.id, 'reason', p_reason)
  );

  return jsonb_build_object('ok', true, 'status', 'cancelled');
end;
$$;


-- ============================================================
-- 12) الطباعة والمراجعة
-- ============================================================
create or replace function public.mark_invoice_printed(
  p_invoice_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_inv public.invoices;
  v_new_count integer;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then
    raise exception 'الفاتورة غير موجودة';
  end if;
  if not public.is_admin() and v_inv.distributor_id <> auth.uid() then
    raise exception 'غير مصرح: هذه الفاتورة لا تخصك';
  end if;
  if v_inv.status = 'draft' then
    raise exception 'لا يمكن الطباعة قبل اعتماد الفاتورة';
  end if;
  if v_inv.status = 'cancelled' then
    raise exception 'لا يمكن طباعة فاتورة ملغاة';
  end if;

  update public.invoices
     set print_count = print_count + 1,
         printed_at  = now(),
         last_print_error = null,
         status = case when status = 'approved' then 'printed' else status end
   where id = p_invoice_id
  returning print_count into v_new_count;

  return jsonb_build_object('ok', true, 'print_count', v_new_count);
end;
$$;

create or replace function public.mark_invoice_sent_to_admin(
  p_invoice_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_inv public.invoices;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول';
  end if;
  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then
    raise exception 'الفاتورة غير موجودة';
  end if;
  if not public.is_admin() and v_inv.distributor_id <> auth.uid() then
    raise exception 'غير مصرح: هذه الفاتورة لا تخصك';
  end if;

  update public.invoices
     set status = case when status in ('approved','printed') then 'sent_to_admin' else status end
   where id = p_invoice_id;

  return jsonb_build_object('ok', true);
end;
$$;

create or replace function public.log_print_error(
  p_invoice_id uuid,
  p_error      text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_inv public.invoices;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول';
  end if;
  select * into v_inv from public.invoices where id = p_invoice_id;
  if not found then
    return;
  end if;
  if not public.is_admin() and v_inv.distributor_id <> auth.uid() then
    raise exception 'غير مصرح';
  end if;
  update public.invoices set last_print_error = left(p_error, 500) where id = p_invoice_id;
end;
$$;

create or replace function public.admin_review_invoice(
  p_invoice_id uuid,
  p_note       text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_inv public.invoices;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: مراجعة الفواتير من صلاحية الإدارة فقط';
  end if;

  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then
    raise exception 'الفاتورة غير موجودة';
  end if;
  if v_inv.status in ('draft', 'cancelled') then
    raise exception 'لا يمكن مراجعة فاتورة بحالة «%»', v_inv.status;
  end if;

  update public.invoices
     set status = 'reviewed',
         reviewed_at = now(),
         reviewed_by = auth.uid(),
         review_note = coalesce(p_note, review_note)
   where id = p_invoice_id;

  return jsonb_build_object('ok', true, 'status', 'reviewed');
end;
$$;


-- ============================================================
-- 13) دفع نقطة GPS أثناء الرحلة (يُحدّث الموقع اللحظي أيضاً)
-- ============================================================
create or replace function public.push_location_point(
  p_route_id  uuid,
  p_latitude  double precision,
  p_longitude double precision,
  p_accuracy  double precision default null,
  p_speed     double precision default null,
  p_heading   double precision default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_route public.routes;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول';
  end if;
  if p_latitude is null or p_longitude is null then
    raise exception 'إحداثيات غير صالحة';
  end if;

  select * into v_route from public.routes where id = p_route_id;
  if not found then
    raise exception 'الرحلة غير موجودة';
  end if;
  if not public.is_admin() and v_route.distributor_id <> auth.uid() then
    raise exception 'هذه الرحلة لا تخصك';
  end if;
  if v_route.status <> 'open' then
    raise exception 'لا يمكن إرسال الموقع لرحلة مغلقة';
  end if;

  insert into public.route_location_points
    (route_id, vehicle_id, distributor_id, latitude, longitude, accuracy, speed, heading, recorded_at)
  values
    (p_route_id, v_route.vehicle_id, v_route.distributor_id,
     p_latitude, p_longitude, p_accuracy, p_speed, p_heading, now());

  insert into public.vehicle_live_locations
    (vehicle_id, route_id, distributor_id, latitude, longitude, accuracy, speed, heading, updated_at)
  values
    (v_route.vehicle_id, p_route_id, v_route.distributor_id,
     p_latitude, p_longitude, p_accuracy, p_speed, p_heading, now())
  on conflict (vehicle_id)
  do update set route_id       = excluded.route_id,
                distributor_id = excluded.distributor_id,
                latitude       = excluded.latitude,
                longitude      = excluded.longitude,
                accuracy       = excluded.accuracy,
                speed          = excluded.speed,
                heading        = excluded.heading,
                updated_at     = now();

  return jsonb_build_object('ok', true);
end;
$$;


-- ============================================================
-- 14) سياق المندوب الحالي (سيارة + إسناد + رحلة) — نداء واحد
-- ============================================================
create or replace function public.get_my_context()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'profile', (select to_jsonb(p) from public.profiles p where p.id = auth.uid()),
    'assignment', (
      select to_jsonb(a) from public.vehicle_assignments a
       where a.distributor_id = auth.uid() and a.status = 'active'
       limit 1
    ),
    'vehicle', (
      select to_jsonb(v) from public.vehicles v
       where v.id = (
         select a.vehicle_id from public.vehicle_assignments a
          where a.distributor_id = auth.uid() and a.status = 'active'
          limit 1
       )
    ),
    'route', (
      select to_jsonb(r) from public.routes r
       where r.distributor_id = auth.uid() and r.status = 'open'
       limit 1
    )
  );
$$;


-- ============================================================
-- 15) إحصائيات لوحة الإدارة
-- ============================================================
create or replace function public.admin_get_dashboard_stats()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select case when public.is_admin() then jsonb_build_object(
    'active_vehicles',      (select count(*) from public.vehicles where is_active),
    'assigned_vehicles',    (select count(*) from public.vehicle_assignments where status = 'active'),
    'distributors',         (select count(*) from public.profiles where role = 'distributor'),
    'open_routes',          (select count(*) from public.routes where status = 'open'),
    'draft_invoices',       (select count(*) from public.invoices where status = 'draft'),
    'new_invoices',         (select count(*) from public.invoices where status in ('approved','printed','sent_to_admin')),
    'unreviewed_invoices',  (select count(*) from public.invoices where status in ('approved','printed','sent_to_admin')),
    'reviewed_invoices',    (select count(*) from public.invoices where status = 'reviewed'),
    'products',             (select count(*) from public.products where is_active),
    'shops',                (select count(*) from public.shops),
    'low_stock_products',   (select count(*) from public.products p
                              join public.central_stock cs on cs.product_id = p.id
                             where p.is_active and cs.quantity <= p.min_stock),
    'unread_notifications', (select count(*) from public.notifications
                              where target_role = 'admin' and is_read = false),
    'today_sales_total',    (select coalesce(sum(total), 0) from public.invoices
                              where status in ('approved','printed','sent_to_admin','reviewed')
                                and created_at::date = current_date)
  ) else '{}'::jsonb end;
$$;


-- ============================================================
-- 16) حساب المحل (الديون)
-- ============================================================
create or replace function public.get_shop_account(
  p_shop_id uuid
)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'shop_id',              s.id,
    'shop_name',            s.name,
    'previous_debt',        s.previous_debt,
    'debt_note',            s.debt_note,
    'invoices_total',       coalesce((select sum(total) from public.invoices i
                                       where i.shop_id = s.id
                                         and i.status in ('approved','printed','sent_to_admin','reviewed','partially_returned')), 0),
    'paid_total',           coalesce((select sum(paid_amount) from public.invoices i
                                       where i.shop_id = s.id
                                         and i.status in ('approved','printed','sent_to_admin','reviewed','partially_returned')), 0),
    'unpaid_total',         coalesce((select sum(remaining_amount) from public.invoices i
                                       where i.shop_id = s.id
                                         and i.status in ('approved','printed','sent_to_admin','reviewed','partially_returned')), 0),
    'invoices_count',       coalesce((select count(*) from public.invoices i where i.shop_id = s.id), 0),
    'current_debt',         s.previous_debt
                            + coalesce((select sum(remaining_amount) from public.invoices i
                                         where i.shop_id = s.id
                                           and i.status in ('approved','printed','sent_to_admin','reviewed','partially_returned')), 0)
  )
  from public.shops s
  where s.id = p_shop_id;
$$;

create or replace function public.admin_update_shop_debt(
  p_shop_id      uuid,
  p_previous_debt numeric,
  p_debt_note    text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: تعديل الدين من صلاحية الإدارة فقط';
  end if;
  if p_previous_debt is null or p_previous_debt < 0 then
    raise exception 'قيمة الدين لا يمكن أن تكون سالبة';
  end if;
  update public.shops
     set previous_debt = p_previous_debt,
         debt_note = coalesce(p_debt_note, debt_note)
   where id = p_shop_id;
  return jsonb_build_object('ok', true);
end;
$$;


-- ============================================================
-- 17) صلاحيات تنفيذ الدوال
-- ============================================================
grant execute on function public.update_my_profile(text, text)                          to authenticated;
grant execute on function public.admin_set_user_role(uuid, text)                        to authenticated;
grant execute on function public.admin_set_user_active(uuid, boolean)                   to authenticated;
grant execute on function public.admin_receive_central_stock(uuid, integer, text, text) to authenticated;
grant execute on function public.admin_adjust_central_stock(uuid, integer, text)        to authenticated;
grant execute on function public.admin_load_to_vehicle(uuid, uuid, integer, text)       to authenticated;
grant execute on function public.admin_assign_vehicle(uuid, uuid, text)                 to authenticated;
grant execute on function public.admin_end_assignment(uuid, text)                       to authenticated;
grant execute on function public.admin_open_route(uuid, text, integer, text)            to authenticated;
grant execute on function public.admin_close_route(uuid, integer, text)                 to authenticated;
grant execute on function public.distributor_start_route(integer, text)                  to authenticated;
grant execute on function public.distributor_end_route(integer, text)                    to authenticated;
grant execute on function public.save_invoice(uuid, uuid, uuid, numeric, text, numeric, text, jsonb) to authenticated;
grant execute on function public.approve_invoice(uuid)                                  to authenticated;
grant execute on function public.cancel_invoice(uuid, text)                             to authenticated;
grant execute on function public.mark_invoice_printed(uuid)                             to authenticated;
grant execute on function public.mark_invoice_sent_to_admin(uuid)                       to authenticated;
grant execute on function public.log_print_error(uuid, text)                            to authenticated;
grant execute on function public.admin_review_invoice(uuid, text)                       to authenticated;
grant execute on function public.push_location_point(uuid, double precision, double precision, double precision, double precision, double precision) to authenticated;
grant execute on function public.get_my_context()                                       to authenticated;
grant execute on function public.admin_get_dashboard_stats()                            to authenticated;
grant execute on function public.get_shop_account(uuid)                                 to authenticated;
grant execute on function public.admin_update_shop_debt(uuid, numeric, text)            to authenticated;

-- ============================================================
--  نهاية الملف 03
-- ============================================================
