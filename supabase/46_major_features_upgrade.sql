-- ============================================================
--  مسار (Masar) — الملف 46 : الترقية الشاملة للميزات الجديدة
--    1) العملة الافتراضية وتقريب الليرة السورية وإيقاف طلب الجوالات/الإكسسوارات (app_settings)
--    2) جدول منشورات وعروض الإدارة (admin_posts) لصفحة الأخبار والمنشورات
--    3) فصل فواتير وطلبات الهواتف عن الإكسسوارات (invoice_type + phone_id + RPC)
--    4) نظام الصلاحيات المرنة للمندوبين (profiles.permissions + RLS + RPCs)
--    5) دمج فاتورتين لنفس المحل ذرياً (merge_invoices)
--  يُنفَّذ في Supabase → SQL Editor بعد الملف 45
-- ============================================================

-- ============================================================
--  1) إعدادات النظام الجديدة في app_settings
-- ============================================================
insert into public.app_settings (key, value)
values
  ('default_currency', 'SYP'),
  ('syp_rounding_step', 'auto'),
  ('allow_phone_orders', 'true'),
  ('allow_accessory_orders', 'true')
on conflict (key) do nothing;

-- ============================================================
--  2) قسم المنشورات والعروض من الإدارة (admin_posts)
-- ============================================================
create table if not exists public.admin_posts (
  id          uuid primary key default gen_random_uuid(),
  title       text not null,
  body        text,
  category    text not null default 'announcement'
              check (category in ('announcement', 'offer', 'new_arrival', 'price_update')),
  image_url   text,
  product_id  uuid references public.products(id) on delete set null,
  target_role text not null default 'all'
              check (target_role in ('all', 'customer', 'distributor')),
  is_pinned   boolean not null default false,
  is_active   boolean not null default true,
  created_by  uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists idx_admin_posts_feed
  on public.admin_posts (is_active, is_pinned desc, created_at desc);
create index if not exists idx_admin_posts_category
  on public.admin_posts (category);
create index if not exists idx_admin_posts_product
  on public.admin_posts (product_id) where product_id is not null;

drop trigger if exists trg_admin_posts_updated_at on public.admin_posts;
create trigger trg_admin_posts_updated_at
before update on public.admin_posts
for each row execute function public.set_updated_at();

alter table public.admin_posts enable row level security;

drop policy if exists p_admin_posts_select on public.admin_posts;
create policy p_admin_posts_select on public.admin_posts
for select to authenticated
using (
  public.is_admin()
  or (
    is_active = true
    and (
      target_role = 'all'
      or target_role = public.current_profile_role()
    )
  )
);

drop policy if exists p_admin_posts_admin_insert on public.admin_posts;
create policy p_admin_posts_admin_insert on public.admin_posts
for insert to authenticated
with check (public.is_admin());

drop policy if exists p_admin_posts_admin_update on public.admin_posts;
create policy p_admin_posts_admin_update on public.admin_posts
for update to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists p_admin_posts_admin_delete on public.admin_posts;
create policy p_admin_posts_admin_delete on public.admin_posts
for delete to authenticated
using (public.is_admin());

grant select, insert, update, delete on public.admin_posts to authenticated;

do $$
begin
  if not exists (
    select 1
      from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'public'
       and tablename = 'admin_posts'
  ) then
    alter publication supabase_realtime add table public.admin_posts;
  end if;
exception when others then
  null;
end $$;

-- ============================================================
--  3) صلاحيات المندوب المرنة (profiles.permissions)
-- ============================================================
alter table public.profiles
  add column if not exists permissions jsonb not null default '{}'::jsonb;

create or replace function public.has_distributor_permission(p_perm text)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  v_prof  public.profiles;
begin
  if v_uid is null then
    return false;
  end if;
  if public.is_admin() then
    return true;
  end if;

  select * into v_prof from public.profiles where id = v_uid;
  if v_prof.id is null or not v_prof.is_active or coalesce(v_prof.is_banned, false) then
    return false;
  end if;
  if v_prof.role <> 'distributor' then
    return false;
  end if;

  return coalesce((v_prof.permissions ->> p_perm)::boolean, false);
end;
$$;

revoke all on function public.has_distributor_permission(text) from public, anon;
grant execute on function public.has_distributor_permission(text) to authenticated;

-- دالة إدارية لتعيين صلاحيات المندوب
create or replace function public.admin_set_user_permissions(
  p_user_id     uuid,
  p_permissions jsonb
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
    raise exception 'غير مصرح: تعديل الصلاحيات للإدارة فقط';
  end if;

  update public.profiles
     set permissions = coalesce(p_permissions, '{}'::jsonb),
         updated_at  = now()
   where id = p_user_id
  returning * into v_row;

  if v_row.id is null then
    raise exception 'المستخدم غير موجود';
  end if;

  return v_row;
end;
$$;

revoke all on function public.admin_set_user_permissions(uuid, jsonb) from public, anon;
grant execute on function public.admin_set_user_permissions(uuid, jsonb) to authenticated;

-- تحديث سياسات RLS لتفعيل الصلاحيات الموسّعة للمندوبين عند منحها من الأدمن
drop policy if exists p_central_stock_select on public.central_stock;
create policy p_central_stock_select on public.central_stock
for select to authenticated
using (
  public.is_admin()
  or public.has_distributor_permission('can_view_central_stock')
);

drop policy if exists p_stock_movements_select on public.stock_movements;
create policy p_stock_movements_select on public.stock_movements
for select to authenticated
using (
  public.is_admin()
  or public.has_distributor_permission('can_view_stock_movements')
);

drop policy if exists p_chat_conversations_select on public.chat_conversations;
create policy p_chat_conversations_select on public.chat_conversations
for select to authenticated
using (
  public.is_admin()
  or customer_id = (select auth.uid())
  or assigned_distributor_id = (select auth.uid())
  or public.has_distributor_permission('can_view_all_chats')
);

drop policy if exists p_chat_messages_select on public.chat_messages;
create policy p_chat_messages_select on public.chat_messages
for select to authenticated
using (
  public.is_admin()
  or public.has_distributor_permission('can_view_all_chats')
  or exists (
    select 1 from public.chat_conversations c
     where c.id = chat_messages.conversation_id
       and (
         c.customer_id = (select auth.uid())
         or c.assigned_distributor_id = (select auth.uid())
       )
  )
);

-- تحديث حارس حقول المحلات الحساسة للسماح للمندوب المخوّل بتعديل الدين أو الحسومات
create or replace function public.trg_guard_shops_sensitive_cols()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is not null and not public.is_admin() then
    if (new.previous_debt is distinct from old.previous_debt
        or new.debt_note is distinct from old.debt_note)
       and not public.has_distributor_permission('can_manage_shop_debt') then
      raise exception 'غير مصرح: تعديل الديون للإدارة أو المندوب المخوّل فقط';
    end if;

    if (new.discount_type is distinct from old.discount_type
        or new.discount_value is distinct from old.discount_value
        or new.discount_note is distinct from old.discount_note)
       and not public.has_distributor_permission('can_manage_discounts') then
      raise exception 'غير مصرح: تعديل الحسومات للإدارة أو المندوب المخوّل فقط';
    end if;

    if new.line_id is distinct from old.line_id then
      raise exception 'غير مصرح: تعديل خط التوزيع للإدارة فقط';
    end if;
  end if;
  return new;
end;
$$;

-- تحديث دوال الشات لاحترام صلاحية can_view_all_chats للمندوب
create or replace function public.get_or_create_customer_conversation(
  p_customer_id uuid default null
)
returns public.chat_conversations
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid     uuid := auth.uid();
  v_actor   public.profiles;
  v_target  uuid;
  v_cust    public.profiles;
  v_conv    public.chat_conversations;
  v_can_all boolean := public.has_distributor_permission('can_view_all_chats');
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  if v_actor.id is null or not v_actor.is_active or coalesce(v_actor.is_banned, false) then
    raise exception 'الحساب غير مفعّل أو محظور';
  end if;

  if v_actor.role = 'customer' then
    v_target := v_uid;
  elsif v_actor.role in ('admin', 'distributor') then
    v_target := p_customer_id;
  else
    raise exception 'غير مصرح';
  end if;

  if v_target is null then
    raise exception 'يرجى تحديد العميل';
  end if;

  select * into v_cust
    from public.profiles
   where id = v_target
     and role = 'customer';
  if v_cust.id is null then
    raise exception 'العميل غير موجود';
  end if;

  select * into v_conv
    from public.chat_conversations
   where customer_id = v_target;

  if v_actor.role = 'distributor' and not v_can_all then
    if v_conv.id is null or v_conv.assigned_distributor_id is distinct from v_uid then
      raise exception 'غير مصرح لك بفتح هذه المحادثة — يجب توجيهها إليك من الإدارة أولاً';
    end if;
    return v_conv;
  end if;

  if v_conv.id is null then
    insert into public.chat_conversations (customer_id, shop_id)
    values (v_target, v_cust.shop_id)
    on conflict (customer_id) do update
      set shop_id = coalesce(excluded.shop_id, chat_conversations.shop_id)
    returning * into v_conv;
  elsif v_conv.shop_id is null and v_cust.shop_id is not null then
    update public.chat_conversations
       set shop_id = v_cust.shop_id
     where id = v_conv.id
     returning * into v_conv;
  end if;

  return v_conv;
end;
$$;

revoke all on function public.get_or_create_customer_conversation(uuid) from public, anon;
grant execute on function public.get_or_create_customer_conversation(uuid) to authenticated;

create or replace function public.send_chat_message(
  p_conversation_id     uuid,
  p_message_type        text default 'text',
  p_body                text default null,
  p_image_url           text default null,
  p_invoice_id          uuid default null,
  p_invoice_request_id  uuid default null,
  p_reply_to_message_id uuid default null
)
returns public.chat_messages
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid         uuid := auth.uid();
  v_actor       public.profiles;
  v_conv        public.chat_conversations;
  v_type        text := lower(coalesce(nullif(trim(p_message_type), ''), 'text'));
  v_body        text := nullif(trim(coalesce(p_body, '')), '');
  v_img         text := nullif(trim(coalesce(p_image_url, '')), '');
  v_snapshot    jsonb := null;
  v_inv         record;
  v_req         record;
  v_items_cnt   integer := 0;
  v_msg         public.chat_messages;
  v_preview     text;
  v_notify_role text;
  v_notify_uid  uuid;
  v_can_all     boolean := public.has_distributor_permission('can_view_all_chats');
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  if v_actor.id is null or not v_actor.is_active or coalesce(v_actor.is_banned, false) then
    raise exception 'الحساب غير مفعّل أو محظور';
  end if;

  select * into v_conv from public.chat_conversations where id = p_conversation_id for update;
  if v_conv.id is null then
    raise exception 'المحادثة غير موجودة';
  end if;

  if not (
    v_actor.role = 'admin'
    or v_conv.customer_id = v_uid
    or v_conv.assigned_distributor_id = v_uid
    or v_can_all
  ) then
    raise exception 'غير مصرح لك بالإرسال في هذه المحادثة';
  end if;

  if v_type not in ('text', 'image', 'invoice', 'invoice_request', 'system') then
    raise exception 'نوع الرسالة غير صالح';
  end if;

  if p_reply_to_message_id is not null then
    if not exists (
      select 1 from public.chat_messages m
       where m.id = p_reply_to_message_id
         and m.conversation_id = p_conversation_id
    ) then
      raise exception 'الرسالة المحددة للرد لا تنتمي لهذه المحادثة';
    end if;
  end if;

  if p_invoice_id is not null then
    select i.*, s.name as shop_name
      into v_inv
      from public.invoices i
      left join public.shops s on s.id = i.shop_id
     where i.id = p_invoice_id;
    if v_inv.id is null then
      raise exception 'الفاتورة غير موجودة';
    end if;
    if v_actor.role <> 'admin' and v_inv.shop_id is distinct from v_conv.shop_id then
      raise exception 'غير مصرح بإرفاق فاتورة لا تخص هذه المحادثة';
    end if;
    select count(*)::integer into v_items_cnt
      from public.invoice_items
     where invoice_id = p_invoice_id;

    v_snapshot := jsonb_build_object(
      'kind', 'invoice',
      'invoice_id', v_inv.id,
      'invoice_number', v_inv.invoice_number,
      'shop_name', coalesce(v_inv.shop_name, ''),
      'total', v_inv.total,
      'subtotal', v_inv.subtotal,
      'discount', v_inv.discount,
      'currency', coalesce(v_inv.currency, 'USD'),
      'status', v_inv.status,
      'payment_status', v_inv.payment_status,
      'tracking_stage', coalesce(v_inv.tracking_stage, 'confirmed'),
      'items_count', v_items_cnt,
      'created_at', v_inv.created_at
    );
    v_type := 'invoice';
  elsif p_invoice_request_id is not null then
    select r.*, s.name as shop_name,
           coalesce((select sum(ri.quantity * ri.unit_price) from public.invoice_request_items ri where ri.request_id = r.id), 0) as est_total
      into v_req
      from public.invoice_requests r
      left join public.shops s on s.id = r.shop_id
     where r.id = p_invoice_request_id;
    if v_req.id is null then
      raise exception 'الطلب غير موجود';
    end if;
    if v_actor.role <> 'admin'
       and v_req.shop_id is distinct from v_conv.shop_id
       and v_req.customer_id is distinct from v_conv.customer_id then
      raise exception 'غير مصرح بإرفاق طلب لا يخص هذه المحادثة';
    end if;
    select count(*)::integer into v_items_cnt
      from public.invoice_request_items
     where request_id = p_invoice_request_id;

    v_snapshot := jsonb_build_object(
      'kind', 'invoice_request',
      'request_id', v_req.id,
      'invoice_id', v_req.invoice_id,
      'shop_name', coalesce(v_req.shop_name, ''),
      'total', greatest(coalesce(v_req.est_total, 0) - coalesce(v_req.discount_amount, 0), 0),
      'discount', coalesce(v_req.discount_amount, 0),
      'status', v_req.status,
      'tracking_stage', coalesce(v_req.tracking_stage, 'received'),
      'items_count', v_items_cnt,
      'created_at', v_req.created_at
    );
    v_type := 'invoice_request';
  end if;

  if v_type = 'text' and v_body is null then
    raise exception 'لا يمكن إرسال رسالة فارغة';
  end if;
  if v_type = 'image' and v_img is null then
    raise exception 'يرجى اختيار صورة للإرسال';
  end if;

  insert into public.chat_messages (
    conversation_id,
    sender_id,
    sender_role,
    sender_name,
    message_type,
    body,
    image_url,
    invoice_id,
    invoice_request_id,
    invoice_snapshot,
    reply_to_message_id
  ) values (
    p_conversation_id,
    v_uid,
    v_actor.role,
    coalesce(nullif(trim(v_actor.full_name), ''), v_actor.role),
    v_type,
    v_body,
    v_img,
    p_invoice_id,
    p_invoice_request_id,
    v_snapshot,
    p_reply_to_message_id
  )
  returning * into v_msg;

  v_preview := case v_type
    when 'image'           then coalesce(v_body, 'صورة')
    when 'invoice'         then 'فاتورة #' || coalesce((v_snapshot->>'invoice_number'), '') || coalesce(' — ' || v_body, '')
    when 'invoice_request' then 'طلب فاتورة' || coalesce(' — ' || v_body, '')
    else coalesce(v_body, '')
  end;

  if v_actor.role = 'customer' then
    update public.chat_conversations
       set last_message_text  = v_preview,
           last_message_type  = v_type,
           last_message_at    = v_msg.created_at,
           admin_unread_count = admin_unread_count + 1,
           updated_at         = now()
     where id = p_conversation_id;

    v_notify_role := 'admin';
    v_notify_uid := null;
  else
    update public.chat_conversations
       set last_message_text     = v_preview,
           last_message_type     = v_type,
           last_message_at       = v_msg.created_at,
           customer_unread_count = customer_unread_count + 1,
           updated_at            = now()
     where id = p_conversation_id;

    v_notify_role := 'customer';
    v_notify_uid := v_conv.customer_id;
  end if;

  insert into public.notifications (
    target_role,
    recipient_id,
    type,
    title,
    body,
    image_url,
    data
  ) values (
    v_notify_role,
    v_notify_uid,
    'chat',
    'رسالة جديدة من ' || v_msg.sender_name,
    v_preview,
    v_img,
    jsonb_build_object(
      'conversation_id', p_conversation_id,
      'message_id', v_msg.id,
      'chat_message_type', v_type
    )
  );

  return v_msg;
end;
$$;

revoke all on function public.send_chat_message(uuid, text, text, text, uuid, uuid, uuid) from public, anon;
grant execute on function public.send_chat_message(uuid, text, text, text, uuid, uuid, uuid) to authenticated;

create or replace function public.mark_conversation_read(p_conversation_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid     uuid := auth.uid();
  v_role    text := public.current_profile_role();
  v_conv    public.chat_conversations;
  v_can_all boolean := public.has_distributor_permission('can_view_all_chats');
begin
  if v_uid is null then
    return;
  end if;

  select * into v_conv from public.chat_conversations where id = p_conversation_id;
  if v_conv.id is null then
    return;
  end if;

  if v_role = 'customer' and v_conv.customer_id = v_uid then
    update public.chat_messages
       set is_read = true, read_at = now()
     where conversation_id = p_conversation_id
       and sender_id <> v_uid
       and is_read = false;

    update public.chat_conversations
       set customer_unread_count = 0, updated_at = now()
     where id = p_conversation_id;
  elsif v_role = 'admin' or v_conv.assigned_distributor_id = v_uid or v_can_all then
    update public.chat_messages
       set is_read = true, read_at = now()
     where conversation_id = p_conversation_id
       and sender_role = 'customer'
       and is_read = false;

    update public.chat_conversations
       set admin_unread_count = 0, updated_at = now()
     where id = p_conversation_id;
  end if;
end;
$$;

revoke all on function public.mark_conversation_read(uuid) from public, anon;
grant execute on function public.mark_conversation_read(uuid) to authenticated;

create or replace function public.get_my_unread_chat_count()
returns integer
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid  uuid := auth.uid();
  v_role text;
  v_sum  integer := 0;
begin
  if v_uid is null then
    return 0;
  end if;

  v_role := public.current_profile_role();
  if v_role = 'customer' then
    select coalesce(sum(customer_unread_count), 0)::integer into v_sum
      from public.chat_conversations
     where customer_id = v_uid;
  elsif v_role = 'admin' or public.has_distributor_permission('can_view_all_chats') then
    select coalesce(sum(admin_unread_count), 0)::integer into v_sum
      from public.chat_conversations;
  elsif v_role = 'distributor' then
    select coalesce(sum(admin_unread_count), 0)::integer into v_sum
      from public.chat_conversations
     where assigned_distributor_id = v_uid;
  end if;

  return coalesce(v_sum, 0);
end;
$$;

revoke all on function public.get_my_unread_chat_count() from public, anon;
grant execute on function public.get_my_unread_chat_count() to authenticated;

-- ============================================================
--  4) فصل فواتير وطلبات الهواتف عن الإكسسوارات
-- ============================================================
alter table public.invoices
  add column if not exists invoice_type text not null default 'accessories',
  add column if not exists merged_into_invoice_id uuid references public.invoices(id) on delete set null;

alter table public.invoices
  drop constraint if exists invoices_invoice_type_check;
alter table public.invoices
  add constraint invoices_invoice_type_check
  check (invoice_type in ('accessories', 'phones'));

alter table public.invoice_requests
  add column if not exists invoice_type text not null default 'accessories';

alter table public.invoice_requests
  drop constraint if exists invoice_requests_invoice_type_check;
alter table public.invoice_requests
  add constraint invoice_requests_invoice_type_check
  check (invoice_type in ('accessories', 'phones'));

alter table public.invoice_items
  add column if not exists phone_id uuid references public.phones(id) on delete set null;

alter table public.invoice_request_items
  alter column product_id drop not null;

alter table public.invoice_request_items
  add column if not exists phone_id uuid references public.phones(id) on delete set null;

alter table public.invoice_request_items
  drop constraint if exists invoice_request_items_product_or_phone_check;
alter table public.invoice_request_items
  add constraint invoice_request_items_product_or_phone_check
  check (product_id is not null or phone_id is not null);

create index if not exists idx_invoices_type_status
  on public.invoices (invoice_type, status, created_at desc);
create index if not exists idx_invoice_requests_type_status
  on public.invoice_requests (invoice_type, status, created_at desc);
create index if not exists idx_invoice_items_phone
  on public.invoice_items (phone_id) where phone_id is not null;
create index if not exists idx_invoice_request_items_phone
  on public.invoice_request_items (phone_id) where phone_id is not null;

-- دالة مساعدة لقراءة إعداد منطقي من app_settings
create or replace function public.get_app_bool_setting(
  p_key     text,
  p_default boolean default true
)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_val text;
begin
  select lower(trim(value)) into v_val
    from public.app_settings
   where key = p_key;
  if v_val is null or v_val = '' then
    return p_default;
  end if;
  return v_val in ('true', '1', 'yes', 'on');
end;
$$;

revoke all on function public.get_app_bool_setting(text, boolean) from public, anon;
grant execute on function public.get_app_bool_setting(text, boolean) to authenticated;

-- تحديث customer_request_invoice للتحقق من تفعيل طلب الإكسسوارات ووسم نوع الطلب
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
  if not public.get_app_bool_setting('allow_accessory_orders', true) then
    raise exception 'طلب الإكسسوارات متوقف مؤقتاً من الإدارة';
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
    invoice_type,
    notes
  ) values (
    v_shop.id,
    auth.uid(),
    case when v_has_trip then v_line.id else null end,
    case when v_has_trip then v_line.vehicle_id else null end,
    case when v_has_trip then v_dist_id else null end,
    'pending',
    'accessories',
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
      'طلب فاتورة إكسسوارات جديد من ' || v_shop.name,
      'طلب العميل إنشاء فاتورة إكسسوارات تحتوي على ' || v_count || ' أصناف',
      jsonb_build_object(
        'request_id', v_request_id,
        'shop_id', v_shop.id,
        'shop_name', v_shop.name,
        'line_id', v_line.id,
        'invoice_type', 'accessories'
      )
    );
  else
    insert into public.notifications (
      target_role, recipient_id, type, title, body, data
    ) values (
      'admin',
      null,
      'invoice_request',
      'طلب فاتورة إكسسوارات جديد للإدارة من ' || v_shop.name,
      'طلب العميل إنشاء فاتورة من المخزون العام (' || v_count || ' أصناف)',
      jsonb_build_object(
        'request_id', v_request_id,
        'shop_id', v_shop.id,
        'shop_name', v_shop.name,
        'invoice_type', 'accessories'
      )
    );
  end if;

  return v_request_id;
end;
$$;

revoke all on function public.customer_request_invoice(jsonb, text) from public, anon;
grant execute on function public.customer_request_invoice(jsonb, text) to authenticated;

-- دالة جديدة: طلب فاتورة جوالات منفصلة من نشرة الجوالات
create or replace function public.customer_request_phone_invoice(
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
  v_request_id uuid;
  v_item       jsonb;
  v_phone      public.phones;
  v_qty        integer;
  v_label      text;
  v_count      integer := 0;
begin
  select * into v_profile from public.profiles where id = auth.uid();
  if v_profile.id is null or v_profile.role <> 'customer' then
    raise exception 'غير مصرح: هذه العملية للعملاء فقط';
  end if;
  if v_profile.block_orders or v_profile.block_phones then
    raise exception 'تم حظر طلب الجوالات لحسابك، يرجى التواصل مع الإدارة';
  end if;
  if not public.get_app_bool_setting('allow_phone_orders', true) then
    raise exception 'طلب الجوالات متوقف مؤقتاً من الإدارة';
  end if;
  if v_profile.shop_id is null then
    raise exception 'حسابك غير مرتبط بمحل بعد — تواصل مع الإدارة';
  end if;

  select * into v_shop from public.shops where id = v_profile.shop_id;

  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'اختر جوالاً واحداً على الأقل';
  end if;

  insert into public.invoice_requests (
    shop_id,
    customer_id,
    status,
    invoice_type,
    notes
  ) values (
    v_shop.id,
    auth.uid(),
    'pending',
    'phones',
    nullif(trim(p_notes), '')
  )
  returning id into v_request_id;

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := coalesce((v_item->>'quantity')::integer, 0);
    if v_qty <= 0 then
      raise exception 'الكمية يجب أن تكون أكبر من صفر';
    end if;

    select * into v_phone
      from public.phones
     where id = (v_item->>'phone_id')::uuid
       and is_active = true;
    if v_phone.id is null then
      raise exception 'أحد الجوالات غير متوفر حالياً';
    end if;

    v_label := trim(v_phone.brand || ' ' || v_phone.model_name)
               || ' (' || v_phone.ram || ' / ' || v_phone.storage || ')';

    insert into public.invoice_request_items (
      request_id, product_id, phone_id, product_name, quantity, unit_price
    ) values (
      v_request_id, null, v_phone.id, v_label, v_qty, round(v_phone.price::numeric, 2)
    );
    v_count := v_count + 1;
  end loop;

  insert into public.notifications (
    target_role, recipient_id, type, title, body, data
  ) values (
    'admin',
    null,
    'invoice_request',
    'طلب فاتورة جوالات جديد من ' || v_shop.name,
    'طلب العميل فاتورة جوالات منفصلة (' || v_count || ' موديلات)',
    jsonb_build_object(
      'request_id', v_request_id,
      'shop_id', v_shop.id,
      'shop_name', v_shop.name,
      'invoice_type', 'phones'
    )
  );

  return v_request_id;
end;
$$;

revoke all on function public.customer_request_phone_invoice(jsonb, text) from public, anon;
grant execute on function public.customer_request_phone_invoice(jsonb, text) to authenticated;

-- تحديث admin_convert_invoice_request لدعم فواتير الجوالات والإكسسوارات بشكل منفصل
create or replace function public.admin_convert_invoice_request(
  p_request_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req          public.invoice_requests;
  v_item         public.invoice_request_items;
  v_cs_qty       integer;
  v_subtotal     numeric(14, 2) := 0;
  v_discount     numeric(14, 2) := 0;
  v_total        numeric(14, 2) := 0;
  v_invoice_id   uuid;
  v_inv_type     text;
  v_def_currency text := 'USD';
  v_rate_setting text;
  v_rate         numeric(14, 4);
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

  v_inv_type := coalesce(v_req.invoice_type, 'accessories');

  select upper(coalesce(nullif(trim(value), ''), 'USD'))
    into v_def_currency
    from public.app_settings
   where key = 'default_currency';
  if v_def_currency not in ('USD', 'SYP') then
    v_def_currency := 'USD';
  end if;

  select value into v_rate_setting
    from public.app_settings
   where key = 'usd_syp_rate';
  if v_rate_setting is not null and trim(v_rate_setting) <> '' then
    begin
      v_rate := trim(v_rate_setting)::numeric(14, 4);
    exception when others then
      v_rate := null;
    end;
  end if;

  for v_item in
    select * from public.invoice_request_items where request_id = v_req.id
  loop
    if v_inv_type <> 'phones' and v_item.product_id is not null then
      select quantity into v_cs_qty
        from public.central_stock
       where product_id = v_item.product_id
       for update;

      if coalesce(v_cs_qty, 0) < v_item.quantity then
        raise exception 'الكمية غير كافية في المخزون العام للصنف: %', v_item.product_name;
      end if;
    end if;

    v_subtotal := v_subtotal + round(v_item.quantity * v_item.unit_price, 2);
  end loop;

  v_discount := least(greatest(coalesce(v_req.discount_amount, 0), 0), v_subtotal);
  v_total := round(v_subtotal - v_discount, 2);

  insert into public.invoices (
    shop_id,
    distributor_id,
    status,
    invoice_type,
    subtotal,
    discount,
    total,
    payment_status,
    paid_amount,
    currency,
    exchange_rate,
    notes
  ) values (
    v_req.shop_id,
    auth.uid(),
    'draft',
    v_inv_type,
    v_subtotal,
    v_discount,
    v_total,
    'unpaid',
    0,
    v_def_currency,
    v_rate,
    concat_ws(E'\n', v_req.notes, case when v_req.discount_summary is not null then 'الحسومات: ' || v_req.discount_summary else null end)
  )
  returning id into v_invoice_id;

  for v_item in
    select * from public.invoice_request_items where request_id = v_req.id
  loop
    insert into public.invoice_items (
      invoice_id, product_id, phone_id, product_name, quantity, unit_price
    ) values (
      v_invoice_id,
      v_item.product_id,
      v_item.phone_id,
      v_item.product_name,
      v_item.quantity,
      v_item.unit_price
    );

    if v_inv_type <> 'phones' and v_item.product_id is not null then
      update public.central_stock
         set quantity = quantity - v_item.quantity,
             updated_at = now()
       where product_id = v_item.product_id
      returning quantity into v_cs_qty;

      insert into public.stock_movements (
        movement_type, product_id, product_name, quantity, invoice_id, central_stock_after, note, created_by
      ) values (
        'sale', v_item.product_id, v_item.product_name, -v_item.quantity, v_invoice_id, v_cs_qty,
        'اعتماد طلب عميل من المخزون العام', auth.uid()
      );
    end if;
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
    case when v_inv_type = 'phones'
      then 'تم اعتماد فاتورة الجوالات الخاصة بك'
      else 'تم اعتماد فاتورتك من الإدارة'
    end,
    case when v_inv_type = 'phones'
      then 'تم تجهيز فاتورة الجوالات ويمكنك الآن تتبعها أو طباعتها بصيغة PDF.'
      else 'تم تجهيز الفاتورة من المخزون العام ويمكنك الآن تتبع حالتها أو طباعتها بصيغة PDF.'
    end,
    jsonb_build_object(
      'request_id', v_req.id,
      'invoice_id', v_invoice_id,
      'invoice_type', v_inv_type
    )
  );

  return v_invoice_id;
end;
$$;

revoke all on function public.admin_convert_invoice_request(uuid) from public, anon;
grant execute on function public.admin_convert_invoice_request(uuid) to authenticated;

-- ============================================================
--  5) دمج فاتورتين لنفس المحل ذرياً (merge_invoices)
-- ============================================================
create or replace function public.merge_invoices(
  p_target_invoice_id uuid,
  p_source_invoice_id uuid,
  p_note              text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid              uuid := auth.uid();
  v_is_admin         boolean := public.is_admin();
  v_can_merge        boolean := v_is_admin or public.has_distributor_permission('can_merge_invoices');
  v_target           public.invoices;
  v_source           public.invoices;
  v_target_orig_st   text;
  v_src_item         public.invoice_items;
  v_existing_item_id uuid;
  v_subtotal         numeric(14, 2) := 0;
  v_discount         numeric(14, 2) := 0;
  v_total            numeric(14, 2) := 0;
  v_paid             numeric(14, 2) := 0;
  v_pay_status       text;
  v_merge_tag        text;
  v_new_notes        text;
  v_new_admin_note   text;
  v_items_count      integer := 0;
  v_lock_id          uuid;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;
  if not v_can_merge then
    raise exception 'غير مصرح: دمج الفواتير للإدارة أو المندوب المخوّل فقط';
  end if;
  if p_target_invoice_id is null or p_source_invoice_id is null then
    raise exception 'يجب اختيار فاتورتين للدمج';
  end if;
  if p_target_invoice_id = p_source_invoice_id then
    raise exception 'لا يمكن دمج الفاتورة مع نفسها';
  end if;

  -- قفل الصفين بترتيب حتمي لمنع Deadlock
  for v_lock_id in
    select id from public.invoices
     where id in (p_target_invoice_id, p_source_invoice_id)
     order by id
     for update
  loop
    null;
  end loop;

  select * into v_target from public.invoices where id = p_target_invoice_id;
  select * into v_source from public.invoices where id = p_source_invoice_id;

  if v_target.id is null or v_source.id is null then
    raise exception 'إحدى الفاتورتين غير موجودة';
  end if;

  if not v_is_admin and (v_target.distributor_id <> v_uid or v_source.distributor_id <> v_uid) then
    raise exception 'لا يمكنك دمج فواتير لا تخصك';
  end if;

  if v_target.shop_id <> v_source.shop_id then
    raise exception 'لا يمكن دمج فاتورتين لمحلين مختلفين — يجب أن تكونا لنفس المحل';
  end if;

  if coalesce(v_target.invoice_type, 'accessories') <> coalesce(v_source.invoice_type, 'accessories') then
    raise exception 'لا يمكن دمج فاتورة جوالات مع فاتورة إكسسوارات';
  end if;

  if v_target.status in ('cancelled', 'partially_returned')
     or v_source.status in ('cancelled', 'partially_returned') then
    raise exception 'لا يمكن دمج فواتير ملغاة أو مرتجعة جزئياً';
  end if;

  if (v_target.status = 'draft') <> (v_source.status = 'draft') then
    raise exception 'يجب أن تكون الفاتورتان بنفس الحالة (كلتاهما مسودة أو كلتاهما معتمدة) قبل الدمج';
  end if;

  if coalesce(v_target.invoice_type, 'accessories') <> 'phones'
     and v_target.vehicle_id is distinct from v_source.vehicle_id then
    raise exception 'لا يمكن دمج فاتورة سيارة مع فاتورة مخزن عام أو سيارة أخرى للحفاظ على دقة المخزون';
  end if;

  v_target_orig_st := v_target.status;

  -- تحويل الهدف مؤقتاً إلى draft داخل المعاملة لإعادة تجميع الأصناف والمجاميع بأمان
  if v_target_orig_st <> 'draft' then
    update public.invoices
       set status = 'draft'
     where id = v_target.id;
  end if;

  -- نقل ودمج الأصناف من المصدر إلى الهدف
  for v_src_item in
    select * from public.invoice_items
     where invoice_id = v_source.id
     order by created_at asc
  loop
    select id into v_existing_item_id
      from public.invoice_items
     where invoice_id = v_target.id
       and product_id is not distinct from v_src_item.product_id
       and phone_id is not distinct from v_src_item.phone_id
       and product_name = v_src_item.product_name
       and unit_price = v_src_item.unit_price
     limit 1;

    if v_existing_item_id is not null then
      update public.invoice_items
         set quantity = quantity + v_src_item.quantity
       where id = v_existing_item_id;
    else
      insert into public.invoice_items (
        invoice_id, product_id, phone_id, product_name, sku, quantity, unit_price
      ) values (
        v_target.id,
        v_src_item.product_id,
        v_src_item.phone_id,
        v_src_item.product_name,
        v_src_item.sku,
        v_src_item.quantity,
        v_src_item.unit_price
      );
    end if;
  end loop;

  -- إعادة حساب المجاميع
  select coalesce(sum(line_total), 0), count(*)::integer
    into v_subtotal, v_items_count
    from public.invoice_items
   where invoice_id = v_target.id;

  v_subtotal := round(v_subtotal, 2);
  v_discount := least(round(coalesce(v_target.discount, 0) + coalesce(v_source.discount, 0), 2), v_subtotal);
  v_total    := round(v_subtotal - v_discount, 2);
  v_paid     := least(round(coalesce(v_target.paid_amount, 0) + coalesce(v_source.paid_amount, 0), 2), v_total);

  if v_total = 0 then
    v_pay_status := 'paid';
    v_paid := 0;
  elsif v_paid <= 0 then
    v_pay_status := 'unpaid';
    v_paid := 0;
  elsif v_paid >= v_total then
    v_pay_status := 'paid';
    v_paid := v_total;
  else
    v_pay_status := 'partial';
  end if;

  v_merge_tag := 'تم دمج الفاتورة #' || coalesce(v_source.invoice_number::text, left(v_source.id::text, 6))
                 || case when nullif(trim(coalesce(p_note, '')), '') is not null
                         then ' (' || trim(p_note) || ')'
                         else '' end;

  v_new_notes := concat_ws(
    E'\n',
    nullif(trim(coalesce(v_target.notes, '')), ''),
    nullif(trim(coalesce(v_source.notes, '')), ''),
    v_merge_tag
  );

  v_new_admin_note := concat_ws(
    E'\n',
    nullif(trim(coalesce(v_target.admin_note, '')), ''),
    nullif(trim(coalesce(v_source.admin_note, '')), '')
  );

  update public.invoices
     set subtotal       = v_subtotal,
         discount       = v_discount,
         total          = v_total,
         payment_status = v_pay_status,
         paid_amount    = v_paid,
         notes          = nullif(v_new_notes, ''),
         admin_note     = nullif(v_new_admin_note, ''),
         status         = v_target_orig_st,
         updated_at     = now()
   where id = v_target.id;

  -- أرشفة الفاتورة المصدر كملغاة بالدمج (بدون إرجاع مخزون لأن أصنافها أصبحت في الفاتورة الهدف)
  update public.invoices
     set status                 = 'cancelled',
         tracking_stage         = 'cancelled',
         tracking_updated_at    = now(),
         cancelled_at           = now(),
         cancelled_by           = v_uid,
         cancel_reason          = 'تم دمجها في الفاتورة #' || coalesce(v_target.invoice_number::text, left(v_target.id::text, 6)),
         merged_into_invoice_id = v_target.id,
         updated_at             = now()
   where id = v_source.id;

  -- ربط أي طلب عميل مرتبط بالفاتورة المصدر بالفاتورة الهدف
  update public.invoice_requests
     set invoice_id = v_target.id,
         updated_at = now()
   where invoice_id = v_source.id;

  return jsonb_build_object(
    'ok', true,
    'target_invoice_id', v_target.id,
    'target_invoice_number', v_target.invoice_number,
    'source_invoice_id', v_source.id,
    'source_invoice_number', v_source.invoice_number,
    'subtotal', v_subtotal,
    'discount', v_discount,
    'total', v_total,
    'paid_amount', v_paid,
    'payment_status', v_pay_status,
    'items_count', v_items_count
  );
end;
$$;

revoke all on function public.merge_invoices(uuid, uuid, text) from public, anon;
grant execute on function public.merge_invoices(uuid, uuid, text) to authenticated;

-- ============================================================
--  6) تحديثات الصلاحيات والأمان للدوال والسياسات المرتبطة
-- ============================================================

-- 6.1) سياسة RLS لجدول حسومات المحلات حسب المنتج لتدعم صلاحية can_manage_discounts
drop policy if exists p_shop_product_discounts_admin_all on public.shop_product_discounts;
create policy p_shop_product_discounts_admin_all on public.shop_product_discounts
for all to authenticated
using (
  public.is_admin()
  or public.has_distributor_permission('can_manage_discounts')
)
with check (
  public.is_admin()
  or public.has_distributor_permission('can_manage_discounts')
);

-- 6.2) تحديث دالة تعديل دين المحل لتدعم المندوب المخوّل بصلاحية can_manage_shop_debt
create or replace function public.admin_update_shop_debt(
  p_shop_id       uuid,
  p_previous_debt numeric,
  p_debt_note     text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if not (public.is_admin() or public.has_distributor_permission('can_manage_shop_debt')) then
    raise exception 'غير مصرح: تعديل الدين السابق للإدارة أو المندوب المخوّل فقط';
  end if;
  if p_previous_debt is null or p_previous_debt < 0 then
    raise exception 'الدين السابق لا يمكن أن يكون سالباً';
  end if;

  update public.shops
     set previous_debt = p_previous_debt,
         debt_note     = nullif(trim(coalesce(p_debt_note, '')), ''),
         updated_at    = now()
   where id = p_shop_id;

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.admin_update_shop_debt(uuid, numeric, text) from public, anon;
grant execute on function public.admin_update_shop_debt(uuid, numeric, text) to authenticated;

-- 6.3) تحديث دالة تعديل حسم المحل لتدعم المندوب المخوّل بصلاحية can_manage_discounts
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
  v_val  numeric(14, 2) := greatest(coalesce(p_discount_value, 0), 0);
  v_row  public.shops;
begin
  if not (public.is_admin() or public.has_distributor_permission('can_manage_discounts')) then
    raise exception 'غير مصرح: تعديل حسم المحل للإدارة أو المندوب المخوّل فقط';
  end if;
  if v_type not in ('none', 'percent', 'fixed') then
    raise exception 'نوع الحسم غير صالح';
  end if;
  if v_type = 'percent' and v_val > 100 then
    raise exception 'نسبة الحسم لا يمكن أن تتجاوز 100%%';
  end if;
  if v_type = 'none' then
    v_val := 0;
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

revoke all on function public.admin_update_shop_discount(uuid, text, numeric, text) from public, anon;
grant execute on function public.admin_update_shop_discount(uuid, text, numeric, text) to authenticated;

-- 6.4) تحديث forward_chat_message لتدعم صلاحية can_view_all_chats للمندوب
create or replace function public.forward_chat_message(
  p_message_id          uuid,
  p_target_customer_ids uuid[],
  p_extra_note          text default null
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid        uuid := auth.uid();
  v_actor      public.profiles;
  v_src        public.chat_messages;
  v_cust_id    uuid;
  v_conv       public.chat_conversations;
  v_sent_count integer := 0;
  v_body       text;
  v_preview    text;
  v_new_msg    public.chat_messages;
  v_can_all    boolean := public.has_distributor_permission('can_view_all_chats');
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  if v_actor.id is null or not v_actor.is_active or coalesce(v_actor.is_banned, false) then
    raise exception 'الحساب غير مفعّل أو محظور';
  end if;
  if v_actor.role not in ('admin', 'distributor') then
    raise exception 'غير مصرح: توجيه الرسائل للإدارة والمندوبين فقط';
  end if;

  select * into v_src from public.chat_messages where id = p_message_id;
  if v_src.id is null then
    raise exception 'الرسالة غير موجودة';
  end if;

  if v_actor.role = 'distributor' and not v_can_all then
    if not exists (
      select 1 from public.chat_conversations c
       where c.id = v_src.conversation_id
         and c.assigned_distributor_id = v_uid
    ) then
      raise exception 'غير مصرح بتوجيه رسالة من محادثة غير مسندة إليك';
    end if;
  end if;

  v_body := coalesce(nullif(trim(coalesce(p_extra_note, '')), ''), v_src.body);

  foreach v_cust_id in array coalesce(p_target_customer_ids, array[]::uuid[]) loop
    select * into v_conv from public.get_or_create_customer_conversation(v_cust_id);

    insert into public.chat_messages (
      conversation_id, sender_id, sender_role, sender_name,
      message_type, body, image_url, invoice_id, invoice_request_id,
      invoice_snapshot, forwarded_from_id
    ) values (
      v_conv.id, v_uid, v_actor.role,
      coalesce(nullif(trim(v_actor.full_name), ''), 'الإدارة'),
      v_src.message_type, v_body, v_src.image_url, v_src.invoice_id,
      v_src.invoice_request_id, v_src.invoice_snapshot, v_src.id
    )
    returning * into v_new_msg;

    v_preview := 'موجّهة: ' || case v_src.message_type
      when 'image'           then coalesce(v_body, 'صورة')
      when 'invoice'         then 'فاتورة #' || coalesce((v_src.invoice_snapshot->>'invoice_number'), '')
      when 'invoice_request' then 'طلب فاتورة'
      else coalesce(v_body, '')
    end;

    update public.chat_conversations
       set last_message_text     = v_preview,
           last_message_type     = v_src.message_type,
           last_message_at       = v_new_msg.created_at,
           customer_unread_count = customer_unread_count + 1,
           updated_at            = now()
     where id = v_conv.id;

    insert into public.notifications (
      target_role, recipient_id, type, title, body, image_url, data
    ) values (
      'customer', v_cust_id, 'chat',
      'رسالة جديدة من ' || v_new_msg.sender_name,
      v_preview, v_src.image_url,
      jsonb_build_object(
        'conversation_id', v_conv.id,
        'message_id', v_new_msg.id,
        'chat_message_type', v_src.message_type,
        'forwarded', true
      )
    );

    v_sent_count := v_sent_count + 1;
  end loop;

  return v_sent_count;
end;
$$;

revoke all on function public.forward_chat_message(uuid, uuid[], text) from public, anon;
grant execute on function public.forward_chat_message(uuid, uuid[], text) to authenticated;

-- 6.5) تحديث cancel_invoice لدعم:
--      • صلاحية can_cancel_approved_invoices للمندوب على فواتيره
--      • إلغاء فواتير الجوالات (بدون إرجاع مخزون إكسسوارات)
--      • إلغاء فواتير المخزن العام (إرجاع الكميات إلى central_stock)
--      • إلغاء فواتير السيارات (إرجاع الكميات إلى vehicle_stock)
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
  v_uid            uuid := auth.uid();
  v_is_admin       boolean := public.is_admin();
  v_can_cancel_app boolean := v_is_admin or public.has_distributor_permission('can_cancel_approved_invoices');
  v_inv            public.invoices;
  v_item           record;
  v_new_stock      integer;
  v_returned_items integer := 0;
  v_returned_qty   integer := 0;
  v_clean_reason   text := nullif(trim(coalesce(p_reason, '')), '');
  v_note           text;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then
    raise exception 'الفاتورة غير موجودة';
  end if;
  if v_inv.status = 'cancelled' then
    raise exception 'الفاتورة ملغاة مسبقاً';
  end if;

  if not v_is_admin then
    if v_inv.distributor_id <> v_uid then
      raise exception 'غير مصرح: هذه الفاتورة لا تخصك';
    end if;
    if v_inv.status <> 'draft' and not v_can_cancel_app then
      raise exception 'لا يمكن إلغاء فاتورة معتمدة — راجع الإدارة';
    end if;
  end if;

  -- إرجاع الكميات للفواتير المعتمدة (عدا فواتير الجوالات لأنها منفصلة عن مخزون الإكسسوارات)
  if v_inv.status <> 'draft' and coalesce(v_inv.invoice_type, 'accessories') <> 'phones' then
    v_note := 'إلغاء فاتورة (مرتجع) #' || coalesce(v_inv.invoice_number::text, '-')
              || case when v_clean_reason is not null then ' — ' || v_clean_reason else '' end;

    for v_item in
      select ii.product_id, ii.product_name, ii.quantity
        from public.invoice_items ii
       where ii.invoice_id = p_invoice_id and ii.product_id is not null
    loop
      if v_inv.vehicle_id is null then
        insert into public.central_stock (product_id, quantity)
        values (v_item.product_id, v_item.quantity)
        on conflict (product_id)
        do update set quantity = public.central_stock.quantity + excluded.quantity,
                      updated_at = now()
        returning quantity into v_new_stock;

        insert into public.stock_movements
          (movement_type, product_id, product_name, quantity,
           invoice_id, central_stock_after, note, created_by)
        values
          ('return', v_item.product_id, v_item.product_name, v_item.quantity,
           v_inv.id, v_new_stock, v_note, v_uid);
      else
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
           v_inv.route_id, v_inv.id, v_new_stock, v_note, v_uid);
      end if;

      v_returned_items := v_returned_items + 1;
      v_returned_qty   := v_returned_qty + v_item.quantity;
    end loop;
  end if;

  update public.invoices
     set status              = 'cancelled',
         tracking_stage      = 'cancelled',
         tracking_updated_at = now(),
         cancelled_at        = now(),
         cancelled_by        = v_uid,
         cancel_reason       = v_clean_reason,
         updated_at          = now()
   where id = p_invoice_id;

  insert into public.notifications (target_role, recipient_id, type, title, body, data)
  values (
    case when v_is_admin then 'distributor' else 'admin' end,
    case when v_is_admin then v_inv.distributor_id else null end,
    'invoice_cancelled',
    case when v_inv.status <> 'draft' then 'تم إلغاء فاتورة (مرتجع)' else 'تم إلغاء مسودة فاتورة' end,
    'أُلغيت الفاتورة رقم ' || coalesce(v_inv.invoice_number::text, '-')
      || case when v_clean_reason is not null then ' (' || v_clean_reason || ')' else '' end,
    jsonb_build_object(
      'invoice_id', v_inv.id,
      'reason', v_clean_reason,
      'returned_items', v_returned_items,
      'returned_qty', v_returned_qty,
      'cancelled_debt', v_inv.remaining_amount
    )
  );

  return jsonb_build_object(
    'ok', true,
    'status', 'cancelled',
    'returned_items', v_returned_items,
    'returned_qty', v_returned_qty,
    'cancelled_total', v_inv.total,
    'cancelled_debt', v_inv.remaining_amount
  );
end;
$$;

revoke all on function public.cancel_invoice(uuid, text) from public, anon;
grant execute on function public.cancel_invoice(uuid, text) to authenticated;

-- 6.6) منع إسناد طلبات الجوالات لمندوبين عبر admin_assign_invoice_request
create or replace function public.admin_assign_invoice_request(
  p_request_id     uuid,
  p_distributor_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req        public.invoice_requests;
  v_dist       public.profiles;
  v_vehicle_id uuid;
  v_shop_name  text;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;

  select * into v_req from public.invoice_requests where id = p_request_id for update;
  if v_req.id is null then
    raise exception 'الطلب غير موجود';
  end if;
  if v_req.status <> 'pending' then
    raise exception 'لا يمكن إسناد طلب تمت معالجته مسبقاً';
  end if;
  if coalesce(v_req.invoice_type, 'accessories') = 'phones' then
    raise exception 'طلبات الجوالات تُعتمد مباشرة من الإدارة ولا تُسند لسيارة توزيع';
  end if;

  select * into v_dist
    from public.profiles
   where id = p_distributor_id;

  if v_dist.id is null or v_dist.role <> 'distributor' or not v_dist.is_active then
    raise exception 'المندوب غير موجود أو غير نشط';
  end if;

  select a.vehicle_id into v_vehicle_id
    from public.vehicle_assignments a
   where a.distributor_id = p_distributor_id
     and a.status = 'active'
   order by a.assigned_at desc
   limit 1;

  update public.invoice_requests
     set distributor_id = p_distributor_id,
         vehicle_id     = v_vehicle_id,
         updated_at     = now()
   where id = p_request_id;

  select name into v_shop_name
    from public.shops
   where id = v_req.shop_id;

  insert into public.notifications (
    target_role,
    recipient_id,
    type,
    title,
    body,
    data
  ) values (
    'distributor',
    p_distributor_id,
    'invoice_request',
    'تم إسناد طلب فاتورة لك' || coalesce(' من ' || v_shop_name, ''),
    'أسندت الإدارة طلب فاتورة عميل إليك لاعتماده من مخزونك.',
    jsonb_build_object(
      'request_id', v_req.id,
      'shop_id', v_req.shop_id,
      'shop_name', coalesce(v_shop_name, '')
    )
  );
end;
$$;

revoke all on function public.admin_assign_invoice_request(uuid, uuid) from public, anon;
grant execute on function public.admin_assign_invoice_request(uuid, uuid) to authenticated;

create index if not exists idx_profiles_role_active
  on public.profiles (role, is_active);

-- ============================================================
--  نهاية الملف 46
-- ============================================================
