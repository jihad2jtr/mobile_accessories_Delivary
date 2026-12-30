-- ============================================================
--  مسار (Masar) — الملف 42 :
--    1) نظام تتبع الفواتير والطلبات للعميل مع إشعار فوري بكل تغيير
--    2) نظام شات احترافي مع كل عميل (إرسال، رد، توجيه، تحديد فاتورة)
--    3) تفعيل التحديث اللحظي (Realtime) لجداول التتبع والشات
--  يُنفَّذ في Supabase → SQL Editor بعد الملف 41
-- ============================================================

-- ============================================================
--  1) نظام تتبع حالة الفواتير والطلبات
-- ============================================================
alter table public.invoice_requests
  add column if not exists tracking_stage text not null default 'received',
  add column if not exists tracking_updated_at timestamptz not null default now();

alter table public.invoice_requests
  drop constraint if exists invoice_requests_tracking_stage_check;
alter table public.invoice_requests
  add constraint invoice_requests_tracking_stage_check
  check (tracking_stage in ('received', 'confirmed', 'preparing', 'out_for_delivery', 'delivered', 'cancelled'));

alter table public.invoices
  add column if not exists tracking_stage text not null default 'confirmed',
  add column if not exists tracking_updated_at timestamptz not null default now();

alter table public.invoices
  drop constraint if exists invoices_tracking_stage_check;
alter table public.invoices
  add constraint invoices_tracking_stage_check
  check (tracking_stage in ('received', 'confirmed', 'preparing', 'out_for_delivery', 'delivered', 'cancelled'));

create table if not exists public.invoice_tracking_events (
  id              uuid primary key default gen_random_uuid(),
  request_id      uuid references public.invoice_requests(id) on delete cascade,
  invoice_id      uuid references public.invoices(id) on delete cascade,
  shop_id         uuid not null references public.shops(id) on delete cascade,
  stage           text not null
                  check (stage in ('received', 'confirmed', 'preparing', 'out_for_delivery', 'delivered', 'cancelled')),
  note            text,
  updated_by      uuid references public.profiles(id) on delete set null,
  updated_by_name text,
  created_at      timestamptz not null default now()
);

create index if not exists idx_tracking_events_request
  on public.invoice_tracking_events (request_id, created_at desc);
create index if not exists idx_tracking_events_invoice
  on public.invoice_tracking_events (invoice_id, created_at desc);
create index if not exists idx_tracking_events_shop
  on public.invoice_tracking_events (shop_id, created_at desc);

alter table public.invoice_tracking_events enable row level security;

drop policy if exists p_tracking_events_select on public.invoice_tracking_events;
create policy p_tracking_events_select on public.invoice_tracking_events
for select to authenticated
using (
  public.is_admin()
  or public.current_profile_role() = 'distributor'
  or exists (
    select 1 from public.profiles p
     where p.id = (select auth.uid())
       and p.shop_id = invoice_tracking_events.shop_id
  )
);

drop policy if exists p_tracking_events_insert on public.invoice_tracking_events;
create policy p_tracking_events_insert on public.invoice_tracking_events
for insert to authenticated
with check (
  public.is_admin()
  or public.current_profile_role() = 'distributor'
);

grant select, insert on public.invoice_tracking_events to authenticated;

-- دالة مساعدة لاسم المرحلة بالعربية
create or replace function public.tracking_stage_label(p_stage text)
returns text
language sql
immutable
set search_path = public
as $$
  select case p_stage
    when 'received'         then 'تم استلام الطلب'
    when 'confirmed'        then 'تم التأكيد'
    when 'preparing'        then 'قيد التجهيز'
    when 'out_for_delivery' then 'في الطريق للتوصيل'
    when 'delivered'        then 'تم التسليم'
    when 'cancelled'        then 'ملغاة / مرفوضة'
    else p_stage
  end;
$$;

-- دالة تحديث مرحلة التتبع مع تسجيل الحدث وإرسال إشعار فوري لجميع عملاء المحل
create or replace function public.update_order_tracking_stage(
  p_stage      text,
  p_request_id uuid default null,
  p_invoice_id uuid default null,
  p_note       text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid           uuid := auth.uid();
  v_actor         public.profiles;
  v_req           public.invoice_requests;
  v_inv           public.invoices;
  v_shop_id       uuid;
  v_req_id        uuid := p_request_id;
  v_inv_id        uuid := p_invoice_id;
  v_stage         text := lower(trim(coalesce(p_stage, '')));
  v_note          text := nullif(trim(coalesce(p_note, '')), '');
  v_stage_label   text;
  v_label_ref     text;
  v_event_id      uuid;
  v_customer_ids  uuid[] := array[]::uuid[];
  v_cust_id       uuid;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  if v_stage not in ('received', 'confirmed', 'preparing', 'out_for_delivery', 'delivered', 'cancelled') then
    raise exception 'مرحلة التتبع غير صالحة';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  if v_actor.id is null or v_actor.role not in ('admin', 'distributor') then
    raise exception 'غير مصرح: تحديث حالة التتبع للإدارة والمندوبين فقط';
  end if;

  if v_req_id is not null then
    select * into v_req from public.invoice_requests where id = v_req_id;
    if v_req.id is null then
      raise exception 'الطلب غير موجود';
    end if;
    if v_actor.role = 'distributor' and v_req.distributor_id is distinct from v_uid then
      raise exception 'هذا الطلب غير مسند إليك';
    end if;
    v_shop_id := v_req.shop_id;
    if v_inv_id is null then
      v_inv_id := v_req.invoice_id;
    end if;
  end if;

  if v_inv_id is not null then
    select * into v_inv from public.invoices where id = v_inv_id;
    if v_inv.id is null then
      raise exception 'الفاتورة غير موجودة';
    end if;
    if v_actor.role = 'distributor' and v_inv.distributor_id <> v_uid then
      raise exception 'هذه الفاتورة لا تخصك';
    end if;
    v_shop_id := coalesce(v_shop_id, v_inv.shop_id);
    if v_req_id is null then
      select id into v_req_id
        from public.invoice_requests
       where invoice_id = v_inv_id
       limit 1;
    end if;
  end if;

  if v_shop_id is null then
    raise exception 'يجب تحديد الطلب أو الفاتورة';
  end if;

  if v_req_id is not null then
    update public.invoice_requests
       set tracking_stage      = v_stage,
           tracking_updated_at = now(),
           updated_at          = now()
     where id = v_req_id;
  end if;

  if v_inv_id is not null then
    update public.invoices
       set tracking_stage      = v_stage,
           tracking_updated_at = now(),
           updated_at          = now()
     where id = v_inv_id;
  end if;

  insert into public.invoice_tracking_events (
    request_id,
    invoice_id,
    shop_id,
    stage,
    note,
    updated_by,
    updated_by_name
  ) values (
    v_req_id,
    v_inv_id,
    v_shop_id,
    v_stage,
    v_note,
    v_uid,
    coalesce(nullif(trim(v_actor.full_name), ''), 'الإدارة')
  )
  returning id into v_event_id;

  v_stage_label := public.tracking_stage_label(v_stage);
  v_label_ref := case
    when v_inv.invoice_number is not null then 'فاتورة #' || v_inv.invoice_number::text
    when v_req_id is not null then 'طلب #' || upper(left(replace(v_req_id::text, '-', ''), 6))
    else 'فاتورتك'
  end;

  -- إشعار كل العملاء المرتبطين بهذا المحل (إضافة لصاحب الطلب إن وجد)
  for v_cust_id in
    select distinct uid from (
      select p.id as uid
        from public.profiles p
       where p.shop_id = v_shop_id
         and p.role = 'customer'
         and p.is_active = true
      union all
      select v_req.customer_id as uid where v_req.customer_id is not null
    ) t
    where uid is not null
  loop
    v_customer_ids := array_append(v_customer_ids, v_cust_id);
    insert into public.notifications (
      target_role,
      recipient_id,
      type,
      title,
      body,
      data
    ) values (
      'customer',
      v_cust_id,
      'invoice_tracking',
      'تحديث ' || v_label_ref || ' — ' || v_stage_label,
      coalesce(v_note, 'تغيرت حالة فاتورتك إلى «' || v_stage_label || '»'),
      jsonb_build_object(
        'stage', v_stage,
        'stage_label', v_stage_label,
        'request_id', v_req_id,
        'invoice_id', v_inv_id,
        'shop_id', v_shop_id
      )
    );
  end loop;

  return jsonb_build_object(
    'event_id', v_event_id,
    'stage', v_stage,
    'stage_label', v_stage_label,
    'request_id', v_req_id,
    'invoice_id', v_inv_id,
    'customer_ids', to_jsonb(v_customer_ids)
  );
end;
$$;

revoke all on function public.update_order_tracking_stage(text, uuid, uuid, text) from public;
grant execute on function public.update_order_tracking_stage(text, uuid, uuid, text) to authenticated;

-- تريغر تلقائي لتسجيل أول حدث تتبع عند إنشاء طلب فاتورة جديد
create or replace function public.trg_log_initial_request_tracking()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.invoice_tracking_events (
    request_id, shop_id, stage, note, updated_by, updated_by_name
  ) values (
    new.id,
    new.shop_id,
    coalesce(new.tracking_stage, 'received'),
    'تم استلام الطلب بنجاح وجارٍ المراجعة',
    new.customer_id,
    'النظام'
  );
  return new;
end;
$$;

drop trigger if exists trg_invoice_requests_initial_tracking on public.invoice_requests;
create trigger trg_invoice_requests_initial_tracking
after insert on public.invoice_requests
for each row execute function public.trg_log_initial_request_tracking();


-- ============================================================
--  2) نظام الشات الاحترافي مع كل عميل
-- ============================================================
create table if not exists public.chat_conversations (
  id                      uuid primary key default gen_random_uuid(),
  customer_id             uuid not null unique references public.profiles(id) on delete cascade,
  shop_id                 uuid references public.shops(id) on delete set null,
  assigned_distributor_id uuid references public.profiles(id) on delete set null,
  last_message_text       text,
  last_message_type       text not null default 'text',
  last_message_at         timestamptz not null default now(),
  admin_unread_count      integer not null default 0 check (admin_unread_count >= 0),
  customer_unread_count   integer not null default 0 check (customer_unread_count >= 0),
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now()
);

drop trigger if exists trg_chat_conversations_updated_at on public.chat_conversations;
create trigger trg_chat_conversations_updated_at
before update on public.chat_conversations
for each row execute function public.set_updated_at();

create index if not exists idx_chat_conversations_last_msg
  on public.chat_conversations (last_message_at desc);
create index if not exists idx_chat_conversations_distributor
  on public.chat_conversations (assigned_distributor_id);

create table if not exists public.chat_messages (
  id                  uuid primary key default gen_random_uuid(),
  conversation_id     uuid not null references public.chat_conversations(id) on delete cascade,
  sender_id           uuid not null references public.profiles(id) on delete cascade,
  sender_role         text not null check (sender_role in ('admin', 'distributor', 'customer')),
  sender_name         text not null,
  message_type        text not null default 'text'
                      check (message_type in ('text', 'image', 'invoice', 'invoice_request', 'system')),
  body                text,
  image_url           text,
  invoice_id          uuid references public.invoices(id) on delete set null,
  invoice_request_id  uuid references public.invoice_requests(id) on delete set null,
  invoice_snapshot    jsonb,
  reply_to_message_id uuid references public.chat_messages(id) on delete set null,
  forwarded_from_id   uuid references public.chat_messages(id) on delete set null,
  is_read             boolean not null default false,
  read_at             timestamptz,
  created_at          timestamptz not null default now()
);

create index if not exists idx_chat_messages_conv_created
  on public.chat_messages (conversation_id, created_at desc);
create index if not exists idx_chat_messages_invoice
  on public.chat_messages (invoice_id) where invoice_id is not null;

alter table public.chat_conversations enable row level security;
alter table public.chat_messages      enable row level security;

drop policy if exists p_chat_conversations_select on public.chat_conversations;
create policy p_chat_conversations_select on public.chat_conversations
for select to authenticated
using (
  public.is_admin()
  or customer_id = (select auth.uid())
  or assigned_distributor_id = (select auth.uid())
);

drop policy if exists p_chat_conversations_admin_all on public.chat_conversations;
create policy p_chat_conversations_admin_all on public.chat_conversations
for all to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists p_chat_messages_select on public.chat_messages;
create policy p_chat_messages_select on public.chat_messages
for select to authenticated
using (
  exists (
    select 1 from public.chat_conversations c
     where c.id = chat_messages.conversation_id
       and (
         public.is_admin()
         or c.customer_id = (select auth.uid())
         or c.assigned_distributor_id = (select auth.uid())
       )
  )
);

grant select, insert, update, delete on public.chat_conversations to authenticated;
grant select, insert, update, delete on public.chat_messages to authenticated;

-- دالة فتح أو إنشاء محادثة لعميل محدد (أو للعميل الحالي)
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
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  if v_actor.role = 'customer' then
    v_target := v_uid;
  elsif v_actor.role = 'admin' then
    v_target := p_customer_id;
  elsif v_actor.role = 'distributor' then
    v_target := p_customer_id;
  else
    raise exception 'غير مصرح';
  end if;

  if v_target is null then
    raise exception 'يرجى تحديد العميل';
  end if;

  select * into v_cust from public.profiles where id = v_target;
  if v_cust.id is null then
    raise exception 'العميل غير موجود';
  end if;

  select * into v_conv
    from public.chat_conversations
   where customer_id = v_target;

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

  -- تحقق صلاحية المندوب
  if v_actor.role = 'distributor' and v_conv.assigned_distributor_id is distinct from v_uid then
    raise exception 'غير مصرح لك بفتح هذه المحادثة — يجب توجيهها إليك من الإدارة أولاً';
  end if;

  return v_conv;
end;
$$;

revoke all on function public.get_or_create_customer_conversation(uuid) from public;
grant execute on function public.get_or_create_customer_conversation(uuid) to authenticated;

-- دالة إرسال رسالة داخل الشات (نص، صورة، فاتورة، طلب فاتورة، رد)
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
  v_uid        uuid := auth.uid();
  v_actor      public.profiles;
  v_conv       public.chat_conversations;
  v_type       text := lower(coalesce(nullif(trim(p_message_type), ''), 'text'));
  v_body       text := nullif(trim(coalesce(p_body, '')), '');
  v_img        text := nullif(trim(coalesce(p_image_url, '')), '');
  v_snapshot   jsonb := null;
  v_inv        record;
  v_req        record;
  v_items_cnt  integer := 0;
  v_msg        public.chat_messages;
  v_preview    text;
  v_notify_role text;
  v_notify_uid  uuid;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  select * into v_conv from public.chat_conversations where id = p_conversation_id for update;
  if v_conv.id is null then
    raise exception 'المحادثة غير موجودة';
  end if;

  if not (
    v_actor.role = 'admin'
    or v_conv.customer_id = v_uid
    or v_conv.assigned_distributor_id = v_uid
  ) then
    raise exception 'غير مصرح لك بالإرسال في هذه المحادثة';
  end if;

  if v_type not in ('text', 'image', 'invoice', 'invoice_request', 'system') then
    raise exception 'نوع الرسالة غير صالح';
  end if;

  -- بناء لقطة الفاتورة إن تم تحديد فاتورة
  if p_invoice_id is not null then
    select i.*, s.name as shop_name
      into v_inv
      from public.invoices i
      left join public.shops s on s.id = i.shop_id
     where i.id = p_invoice_id;
    if v_inv.id is null then
      raise exception 'الفاتورة غير موجودة';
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
    when 'image'           then coalesce(v_body, '📷 صورة')
    when 'invoice'         then '🧾 فاتورة #' || coalesce((v_snapshot->>'invoice_number'), '') || coalesce(' — ' || v_body, '')
    when 'invoice_request' then '🧾 طلب فاتورة' || coalesce(' — ' || v_body, '')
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

revoke all on function public.send_chat_message(uuid, text, text, text, uuid, uuid, uuid) from public;
grant execute on function public.send_chat_message(uuid, text, text, text, uuid, uuid, uuid) to authenticated;

-- دالة تعليم رسائل المحادثة كمقروءة
create or replace function public.mark_conversation_read(p_conversation_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  v_actor public.profiles;
  v_conv  public.chat_conversations;
begin
  if v_uid is null then
    return;
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  select * into v_conv from public.chat_conversations where id = p_conversation_id;
  if v_conv.id is null then
    return;
  end if;

  if not (
    v_actor.role = 'admin'
    or v_conv.customer_id = v_uid
    or v_conv.assigned_distributor_id = v_uid
  ) then
    return;
  end if;

  update public.chat_messages
     set is_read = true,
         read_at = now()
   where conversation_id = p_conversation_id
     and sender_id <> v_uid
     and is_read = false;

  if v_actor.role = 'customer' then
    update public.chat_conversations
       set customer_unread_count = 0
     where id = p_conversation_id;
  else
    update public.chat_conversations
       set admin_unread_count = 0
     where id = p_conversation_id;
  end if;
end;
$$;

revoke all on function public.mark_conversation_read(uuid) from public;
grant execute on function public.mark_conversation_read(uuid) to authenticated;

-- دالة توجيه رسالة أو فاتورة من محادثة إلى عميل/عملاء آخرين (للإدارة والمندوب)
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
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  if v_actor.role not in ('admin', 'distributor') then
    raise exception 'غير مصرح: توجيه الرسائل للإدارة والمندوبين فقط';
  end if;

  select * into v_src from public.chat_messages where id = p_message_id;
  if v_src.id is null then
    raise exception 'الرسالة غير موجودة';
  end if;

  v_body := coalesce(nullif(trim(coalesce(p_extra_note, '')), ''), v_src.body);

  foreach v_cust_id in array coalesce(p_target_customer_ids, array[]::uuid[]) loop
    select * into v_conv from public.get_or_create_customer_conversation(v_cust_id);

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
      forwarded_from_id
    ) values (
      v_conv.id,
      v_uid,
      v_actor.role,
      coalesce(nullif(trim(v_actor.full_name), ''), 'الإدارة'),
      v_src.message_type,
      v_body,
      v_src.image_url,
      v_src.invoice_id,
      v_src.invoice_request_id,
      v_src.invoice_snapshot,
      v_src.id
    )
    returning * into v_new_msg;

    v_preview := '↪ موجّهة: ' || case v_src.message_type
      when 'image'           then coalesce(v_body, '📷 صورة')
      when 'invoice'         then '🧾 فاتورة #' || coalesce((v_src.invoice_snapshot->>'invoice_number'), '')
      when 'invoice_request' then '🧾 طلب فاتورة'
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
      'customer',
      v_cust_id,
      'chat',
      'رسالة جديدة من ' || v_new_msg.sender_name,
      v_preview,
      v_src.image_url,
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

revoke all on function public.forward_chat_message(uuid, uuid[], text) from public;
grant execute on function public.forward_chat_message(uuid, uuid[], text) to authenticated;

-- دالة توجيه/إسناد محادثة العميل لمندوب محدد (للإدارة)
create or replace function public.admin_assign_chat_distributor(
  p_conversation_id uuid,
  p_distributor_id  uuid default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_actor public.profiles;
  v_dist  public.profiles;
  v_conv  public.chat_conversations;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;

  select * into v_conv from public.chat_conversations where id = p_conversation_id;
  if v_conv.id is null then
    raise exception 'المحادثة غير موجودة';
  end if;

  select * into v_actor from public.profiles where id = auth.uid();

  if p_distributor_id is not null then
    select * into v_dist from public.profiles where id = p_distributor_id and role = 'distributor';
    if v_dist.id is null then
      raise exception 'المندوب غير موجود';
    end if;
  end if;

  update public.chat_conversations
     set assigned_distributor_id = p_distributor_id,
         updated_at = now()
   where id = p_conversation_id;

  insert into public.chat_messages (
    conversation_id, sender_id, sender_role, sender_name, message_type, body
  ) values (
    p_conversation_id,
    auth.uid(),
    'admin',
    coalesce(nullif(trim(v_actor.full_name), ''), 'الإدارة'),
    'system',
    case
      when p_distributor_id is not null then 'تم توجيه المحادثة للمندوب: ' || v_dist.full_name
      else 'تم إلغاء توجيه المندوب عن المحادثة'
    end
  );

  if p_distributor_id is not null then
    insert into public.notifications (
      target_role, recipient_id, type, title, body, data
    ) values (
      'distributor',
      p_distributor_id,
      'chat',
      'تم توجيه محادثة عميل إليك',
      'وجّهت الإدارة محادثة عميل لمتابعتها معك.',
      jsonb_build_object('conversation_id', p_conversation_id)
    );
  end if;
end;
$$;

revoke all on function public.admin_assign_chat_distributor(uuid, uuid) from public;
grant execute on function public.admin_assign_chat_distributor(uuid, uuid) to authenticated;


-- ============================================================
--  3) تفعيل التحديث اللحظي (Realtime) للجداول الجديدة
-- ============================================================
alter table public.chat_conversations      replica identity full;
alter table public.chat_messages           replica identity full;
alter table public.invoice_tracking_events replica identity full;
alter table public.invoice_requests        replica identity full;

do $$
declare
  t text;
  v_tables text[] := array[
    'chat_conversations',
    'chat_messages',
    'invoice_tracking_events',
    'invoice_requests'
  ];
begin
  foreach t in array v_tables loop
    if not exists (
      select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end;
$$;
